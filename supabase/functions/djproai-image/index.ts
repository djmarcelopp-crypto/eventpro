// IMG-1 — Secure backend proxy for OpenAI image generation.
//
// The Flutter app NEVER holds the OpenAI API key. This Edge Function owns it
// via server-side environment and forwards a narrow, normalized contract to
// `POST https://api.openai.com/v1/images/generations`. It is a proxy: no
// business logic, no prompt rewriting.
//
// Why a proxy at all (and not a client-side adapter):
//   * the OpenAI key is a **billing credential** — it must never ship inside a
//     desktop/mobile bundle, where anyone can read it out of the binary;
//   * the cost gate must live where the user cannot flip it. The client flag
//     (`IMAGE_PAID_GENERATION`) is a UX guard; `IMAGE_PAID_GENERATION` **here**
//     is the authoritative one. Spending requires both.
//
// Security contract (mirrors `djproai-model`, so there is one auth mental model):
//   * Bearer auth: every request must present
//     `Authorization: Bearer <DJPROAI_SECRET>` (server-side secret). Missing,
//     invalid, or an unset server secret is rejected — fail-closed. The header
//     presence alone is never trusted; comparison is constant-time.
//   * CORS: restricted to the allowlist in `DJPROAI_CORS_ORIGINS`. Native apps
//     send no `Origin`, so CORS does not apply to them.
//   * Cost: refused unless `IMAGE_PAID_GENERATION` is exactly `true` on the
//     server. This is checked BEFORE the upstream call.
//   * The API key, the prompt and the image bytes are never logged.
//   * Body size and upstream duration are both bounded (see `maxBodyBytes` and
//     `upstreamTimeoutMs`), so a caller cannot hold or exhaust the invocation.
//
// What the bearer secret is NOT (read before trusting it):
//   `DJPROAI_SECRET` is shared by every installation and ships in the app
//   bundle, so it is a **shared possession test, not user authentication**. It
//   is not per-user, not revocable per installation, and anyone able to read
//   the deployed app or its build config can extract it and call this function
//   directly. It raises the bar against blind internet scanning and nothing
//   more. There is therefore **no per-user authorization and no per-user
//   quota** here: the layers that actually bound money are the gate, this
//   request ceiling, and the OpenAI project's own spend limit. See §"auth
//   model" in `docs/tasks/IMG-1-GERACAO-IMAGEM-OPENAI.md` for the replacement
//   plan (Supabase Auth JWT + a per-user quota ledger).
//
// Cost contract — four independent layers, all fail-closed:
//   * the server gate `IMAGE_PAID_GENERATION` must be exactly `true`;
//   * the requested model must be on the priced allowlist (`allowedModels`), so
//     every request that leaves this function has a *known* cost;
//   * the estimated cost of one request — output image tokens **plus the prompt
//     billed as text input** — must not exceed the per-request ceiling
//     (`IMAGE_MAX_COST_USD_PER_REQUEST`, default `defaultMaxCostUsdPerRequest`);
//   * `n` is hardcoded to 1: one accepted request is one image, always.
//
// What is NOT bounded here: the *aggregate* spend, and how many requests a
// given caller may make. This function bounds a single request, never a day or
// a month, and it has no rate limit. The only place an aggregate limit can be
// enforced is the OpenAI project's own usage limit (platform.openai.com ->
// Billing -> Limits), which lives outside this repo and cannot be removed by a
// client. It must be set before this function is enabled.
//
// Normalized request (Flutter -> this function):
//   { "prompt": string, "size"?: "1024x1024"|"1024x1536"|"1536x1024",
//     "quality"?: "low"|"medium"|"high", "model"?: string }
//
// Normalized response (this function -> Flutter):
//   { "imageBase64": string, "mimeType": "image/png", "model": string,
//     "size": string, "quality": string, "usage"?: object }
//
// Structured error:
//   { "error": { "code": string, "message": string, "details"?: string[] } }

export interface ImageEnv {
  OPENAI_API_KEY?: string;
  IMAGE_PAID_GENERATION?: string;
  /** Per-request USD ceiling. Unset/invalid falls back to the conservative default. */
  IMAGE_MAX_COST_USD_PER_REQUEST?: string;
  DJPROAI_SECRET?: string;
  DJPROAI_CORS_ORIGINS?: string;
  /** Override for tests; never set in production. */
  OPENAI_IMAGES_URL?: string;
}

export interface ImageHandlerDeps {
  /** Injectable fetch for tests. Defaults to the global fetch. */
  fetchImpl?: typeof fetch;
}

const defaultImagesUrl = "https://api.openai.com/v1/images/generations";

/** Documented prompt ceiling for the image models. */
export const maxPromptChars = 32_000;

/** Sizes the GPT image models accept. Anything else is refused, not guessed. */
export const allowedSizes = [
  "1024x1024",
  "1024x1536",
  "1536x1024",
] as const;

export const allowedQualities = ["low", "medium", "high"] as const;

/**
 * Models this backend will forward.
 *
 * Deliberately narrower than what the OpenAI API offers. A model is admitted
 * here only when its **documented** output-token price is known to this
 * function, because the per-request ceiling below has to compute a real number
 * *before* spending. Admitting an unpriced model would turn the ceiling into a
 * guess, which is the same as having none.
 *
 * Excluded on purpose: the `gpt-image-2` / `gpt-image-2.5-*` family and
 * `chatgpt-image-latest` (priced, but their output-token table is not verified
 * in this file yet) and the legacy `dall-e-*` models. Adding one is a two-line
 * change — a row in `outputUsdPerMillionTokens` plus its tokens — and the
 * invariant test fails until both exist.
 *
 * This is a code constant and not an env var on purpose: a runtime override
 * would let an operator admit a model the ceiling cannot price.
 */
export const allowedModels = [
  "gpt-image-1",
  "gpt-image-1-mini",
  "gpt-image-1.5",
] as const;

export const defaultModel = "gpt-image-1";
export const defaultSize = "1024x1024";
export const defaultQuality = "medium";

/** USD per 1M output image tokens (public OpenAI price table). */
export const outputUsdPerMillionTokens: Record<string, number> = {
  "gpt-image-1": 40,
  "gpt-image-1-mini": 8,
  "gpt-image-1.5": 32,
};

/**
 * USD per 1M **input text** tokens (the prompt), from the same public table.
 *
 * Needed because the prompt is *billed*: OpenAI splits each image model into a
 * Text row and an Image row, and the prompt is charged as text input. A ceiling
 * computed from output tokens alone would not bound the request — it would
 * bound only its largest part, and a caller sending a long prompt would spend
 * more than the ceiling claimed to allow.
 */
export const textInputUsdPerMillionTokens: Record<string, number> = {
  "gpt-image-1": 5,
  "gpt-image-1-mini": 2,
  "gpt-image-1.5": 5,
};

/**
 * Deliberately pessimistic characters-per-token ratio used to size the prompt.
 *
 * Real tokenizers average ~4 chars/token on English prose, but this product's
 * prompts are written in Portuguese, which tokenizes worse, and code/JSON in a
 * prompt is worse still. Assuming **2** chars/token over-counts the tokens
 * rather than under-counting them, which is the safe direction for a spending
 * ceiling. It only ever makes the estimate more conservative.
 */
export const charsPerTextToken = 2;

/**
 * Documented output image tokens by quality/size for the pre-`gpt-image-2`
 * models. Every allowlisted model above is a pre-`gpt-image-2` model, so this
 * one table prices all of them.
 */
export const outputTokensByQuality: Record<string, Record<string, number>> = {
  low: { "1024x1024": 272, "1024x1536": 408, "1536x1024": 400 },
  medium: { "1024x1024": 1056, "1024x1536": 1584, "1536x1024": 1568 },
  high: { "1024x1024": 4160, "1024x1536": 6240, "1536x1024": 6208 },
};

/**
 * Per-request ceiling in USD, before any override.
 *
 * Chosen as the most expensive combination the allowlist can produce today,
 * rounded up. Two components, because a request is billed on both:
 *
 *   output  gpt-image-1 · high · 1024x1536 = 6240 tokens × $40/1M = $0.24960
 *   prompt  maxPromptChars (32 000) ÷ 2 chars/token = 16 000 tokens
 *                                                 × $5/1M       = $0.08000
 *                                                       worst case ≈ $0.32960
 *
 * Rounded up to 0.35. Earlier this constant was 0.25, sized from the output
 * component alone; that number was a *false* bound — the prompt was billed and
 * not counted, so a long prompt could spend past the ceiling. The invariant is
 * unchanged ("the default equals the worst case of the allowlist, so no
 * legitimate request is refused while the ceiling stays a hard bound"); only
 * the arithmetic became complete.
 */
export const defaultMaxCostUsdPerRequest = 0.35;

/**
 * Upstream timeout, just under the client's 180 s (`OpenAiImageRenderProvider`).
 *
 * Without it a hung provider holds the invocation until the platform kills it,
 * and the app reports a bare client-side timeout with nothing to diagnose. With
 * it, the function answers with a structured `provider_unavailable` first.
 */
export const upstreamTimeoutMs = 170_000;

/**
 * Largest request body accepted, checked **before** parsing.
 *
 * `await req.json()` materializes the whole body in memory, so an oversized
 * body is a cheap way to exhaust the isolate. The prompt ceiling is 32 000
 * chars; this allows generous room for JSON escaping and multibyte characters
 * while keeping the bound finite.
 */
export const maxBodyBytes = 200_000;

export async function handleRequest(
  req: Request,
  env: ImageEnv,
  deps: ImageHandlerDeps = {},
): Promise<Response> {
  const fetchImpl = deps.fetchImpl ?? fetch;

  const cors = resolveCors(req, env);
  if (cors.status === "forbidden") {
    return json(
      { error: { code: "cors_forbidden", message: "Origin not allowed." } },
      403,
    );
  }
  const corsHeaders = cors.headers;

  if (req.method === "OPTIONS") {
    // 204 is a null-body status: passing a body here throws at runtime, which
    // would turn every browser preflight into an unhandled 500. Native clients
    // never send a preflight, so this only ever hit browser callers.
    return new Response(null, { status: 204, headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return json(
      { error: { code: "method_not_allowed", message: "Use POST." } },
      405,
      corsHeaders,
    );
  }

  const auth = authorize(req, env);
  if (auth !== "ok") {
    if (auth === "server_missing_credential") {
      return json(
        {
          error: {
            code: "server_missing_credential",
            message: "Backend not configured.",
          },
        },
        503,
        corsHeaders,
      );
    }
    return json(
      { error: { code: "unauthorized", message: "Unauthorized." } },
      401,
      corsHeaders,
    );
  }

  // Cost gate on the SERVER. Runs after bearer auth (an unauthenticated caller
  // should not learn this deployment's configuration) and before the provider
  // credential check, so a disabled or misconfigured backend reports the
  // actionable reason instead of a generic failure — and before any upstream
  // call, so no spend can happen on a disabled backend.
  if (!isPaidGenerationEnabled(env)) {
    return json(
      {
        error: {
          code: "paid_generation_disabled",
          message: "Image generation is disabled on this backend.",
        },
      },
      403,
      corsHeaders,
    );
  }

  const apiKey = env.OPENAI_API_KEY;
  if (!apiKey) {
    return json(
      {
        error: {
          code: "server_missing_credential",
          message: "Backend not configured.",
        },
      },
      503,
      corsHeaders,
    );
  }

  // Body size is checked BEFORE parsing: `req.json()` reads the whole body into
  // memory, so an oversized body is a cheap way to exhaust the invocation. The
  // header is advisory (a caller can lie or omit it), which is why the computed
  // body length is checked again below.
  const declaredLength = Number(req.headers.get("content-length") ?? "");
  if (Number.isFinite(declaredLength) && declaredLength > maxBodyBytes) {
    return json(
      {
        error: {
          code: "payload_too_large",
          message: `Request body exceeds ${maxBodyBytes} bytes.`,
        },
      },
      413,
      corsHeaders,
    );
  }

  let rawBody: string;
  try {
    rawBody = await req.text();
  } catch {
    return json(
      { error: { code: "invalid_request", message: "Invalid request body." } },
      400,
      corsHeaders,
    );
  }
  if (rawBody.length > maxBodyBytes) {
    return json(
      {
        error: {
          code: "payload_too_large",
          message: `Request body exceeds ${maxBodyBytes} bytes.`,
        },
      },
      413,
      corsHeaders,
    );
  }

  let body: unknown;
  try {
    body = JSON.parse(rawBody);
  } catch {
    return json(
      { error: { code: "invalid_request", message: "Invalid JSON body." } },
      400,
      corsHeaders,
    );
  }

  const record = body as {
    prompt?: unknown;
    size?: unknown;
    quality?: unknown;
    model?: unknown;
  };

  const prompt = typeof record.prompt === "string" ? record.prompt.trim() : "";
  if (prompt.length === 0) {
    return json(
      { error: { code: "invalid_request", message: "prompt is required." } },
      400,
      corsHeaders,
    );
  }
  if (prompt.length > maxPromptChars) {
    return json(
      {
        error: {
          code: "invalid_request",
          message: `prompt exceeds ${maxPromptChars} characters.`,
        },
      },
      400,
      corsHeaders,
    );
  }

  const size = normalizeChoice(record.size, allowedSizes, defaultSize);
  if (size === null) {
    return json(
      {
        error: {
          code: "invalid_request",
          message: "Unsupported size.",
          details: [...allowedSizes],
        },
      },
      400,
      corsHeaders,
    );
  }
  const quality = normalizeChoice(
    record.quality,
    allowedQualities,
    defaultQuality,
  );
  if (quality === null) {
    return json(
      {
        error: {
          code: "invalid_request",
          message: "Unsupported quality.",
          details: [...allowedQualities],
        },
      },
      400,
      corsHeaders,
    );
  }
  const model = normalizeChoice(record.model, allowedModels, defaultModel);
  if (model === null) {
    return json(
      {
        error: {
          code: "invalid_request",
          message: "Unsupported model.",
          details: [...allowedModels],
        },
      },
      400,
      corsHeaders,
    );
  }

  // Per-request ceiling, BEFORE the upstream call: no spend can happen on a
  // request whose cost this function could not price. The estimate includes the
  // prompt, because the prompt is billed as text input — costing only the output
  // would leave the ceiling bounding a part of the request rather than the
  // request. `?? Infinity` is the fail-closed reading of "unpriced" — it exceeds
  // any cap — and the invariant test keeps it unreachable for every allowlisted
  // model.
  const estimatedCostUsd =
    estimateCostUsd(model, size, quality, prompt.length) ??
      Number.POSITIVE_INFINITY;
  const costCapUsd = maxCostUsdPerRequest(env);
  if (estimatedCostUsd > costCapUsd) {
    return json(
      {
        error: {
          code: "cost_cap_exceeded",
          message: "Requested image exceeds the per-request cost ceiling.",
          details: [
            `estimate_usd:${
              Number.isFinite(estimatedCostUsd)
                ? estimatedCostUsd.toFixed(4)
                : "unknown"
            }`,
            `cap_usd:${costCapUsd.toFixed(4)}`,
          ],
        },
      },
      400,
      corsHeaders,
    );
  }

  const payload = {
    model,
    prompt,
    n: 1,
    size,
    quality,
    // GPT image models return base64 by default; `response_format` is not
    // accepted for them, so it is deliberately not sent.
    output_format: "png",
  };

  try {
    const upstream = await fetchImpl(
      env.OPENAI_IMAGES_URL ?? defaultImagesUrl,
      {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "Authorization": `Bearer ${apiKey}`,
        },
        body: JSON.stringify(payload),
        // Bounds how long a hung provider can hold the invocation. The client
        // waits longer (180 s), so this produces a structured error the app can
        // show instead of a silent client-side timeout.
        signal: AbortSignal.timeout(upstreamTimeoutMs),
      },
    );

    const upstreamJson: unknown = await upstream.json().catch(() => null);
    if (!upstream.ok || !upstreamJson) {
      // The upstream message can carry a policy/limit explanation worth
      // surfacing, but never the key. Only a bounded, sanitized preview goes
      // back to the client.
      return json(
        {
          error: {
            code: "provider_error",
            message: providerMessage(upstreamJson) ??
              "OpenAI image provider error.",
            details: [`status:${upstream.status}`],
          },
        },
        502,
        corsHeaders,
      );
    }

    const result = upstreamJson as {
      data?: Array<{ b64_json?: string; url?: string }>;
      model?: string;
      usage?: unknown;
    };
    const imageBase64 = result.data?.[0]?.b64_json ?? "";
    if (imageBase64.trim().length === 0) {
      return json(
        {
          error: {
            code: "empty_image",
            message: "Provider returned no image data.",
          },
        },
        502,
        corsHeaders,
      );
    }

    return json(
      {
        imageBase64,
        mimeType: "image/png",
        model: result.model ?? model,
        size,
        quality,
        ...(result.usage != null ? { usage: result.usage } : {}),
      },
      200,
      corsHeaders,
    );
  } catch (error) {
    // A provider that never answers is reported as a timeout, distinct from an
    // unreachable one: the app's retry decision and the operator's diagnosis
    // differ between the two.
    const timedOut = error instanceof DOMException &&
      (error.name === "TimeoutError" || error.name === "AbortError");
    return json(
      {
        error: {
          code: "provider_unavailable",
          message: timedOut
            ? "The image provider did not answer in time."
            : "Backend upstream unavailable.",
        },
      },
      502,
      corsHeaders,
    );
  }
}

// `Deno.serve` is guarded so the module can be imported by the test suite (and
// elsewhere) without binding a port. Same pattern as `whatsapp-bridge`, which is
// deployed and ACTIVE in this project: the edge runtime exposes
// `Deno.serve`, so production still serves normally.
const denoGlobal = (globalThis as unknown as {
  Deno?: { serve: (handler: (req: Request) => Promise<Response>) => unknown };
}).Deno;

/**
 * Builds the handler env from a reader (the process environment in production).
 *
 * Deliberately does **not** read `OPENAI_IMAGES_URL`. That field exists so a
 * test can inject a local upstream through `handleRequest`'s `env` parameter —
 * it is dependency injection, not configuration. Reading it from the
 * environment would make the upstream host settable by server config, and a
 * mistake there would ship the `OPENAI_API_KEY` to whatever host was named.
 * `djproai-image_test.ts` locks this down.
 */
export function buildImageEnv(
  read: (name: string) => string | undefined,
): ImageEnv {
  return {
    OPENAI_API_KEY: read("OPENAI_API_KEY") ?? undefined,
    IMAGE_PAID_GENERATION: read("IMAGE_PAID_GENERATION") ?? undefined,
    IMAGE_MAX_COST_USD_PER_REQUEST:
      read("IMAGE_MAX_COST_USD_PER_REQUEST") ?? undefined,
    DJPROAI_SECRET: read("DJPROAI_SECRET") ?? undefined,
    DJPROAI_CORS_ORIGINS: read("DJPROAI_CORS_ORIGINS") ?? undefined,
  };
}

if (denoGlobal?.serve) {
  denoGlobal.serve(async (req) =>
    handleRequest(req, buildImageEnv((name) => Deno.env.get(name)))
  );
}

// ------------------------------------------------------------------ helpers

/** Only the exact string `true` enables spend. Anything else stays disabled. */
export function isPaidGenerationEnabled(env: ImageEnv): boolean {
  return (env.IMAGE_PAID_GENERATION ?? "").trim().toLowerCase() === "true";
}

/**
 * Estimated USD for **one whole request**: output image tokens plus the prompt
 * billed as text input. `null` when any component is not priced.
 *
 * `promptChars` defaults to 0 so callers that only care about the image cost
 * (tables, invariants) can omit it. The handler always passes the real prompt
 * length, because that is what makes the ceiling bound the *request*.
 */
export function estimateCostUsd(
  model: string,
  size: string,
  quality: string,
  promptChars = 0,
): number | null {
  const tokens = outputTokensByQuality[quality]?.[size];
  const outputPricePerMillion = outputUsdPerMillionTokens[model];
  const textPricePerMillion = textInputUsdPerMillionTokens[model];
  if (
    tokens === undefined ||
    outputPricePerMillion === undefined ||
    textPricePerMillion === undefined
  ) {
    return null;
  }
  const outputUsd = (tokens * outputPricePerMillion) / 1_000_000;
  const promptTokens = Math.ceil(Math.max(0, promptChars) / charsPerTextToken);
  const promptUsd = (promptTokens * textPricePerMillion) / 1_000_000;
  return outputUsd + promptUsd;
}

/**
 * Effective per-request ceiling.
 *
 * Unset, unparsable, non-finite or non-positive values fall back to the
 * conservative default: a typo in the env must never *remove* the bound. To
 * block all spending, leave `IMAGE_PAID_GENERATION` off instead.
 *
 * A cap below the worst case does **not** overspend — it refuses that request
 * with `cost_cap_exceeded` before the upstream call. It only narrows which
 * model/quality/size/prompt-length combinations are accepted.
 */
export function maxCostUsdPerRequest(env: ImageEnv): number {
  const raw = (env.IMAGE_MAX_COST_USD_PER_REQUEST ?? "").trim();
  if (raw.length === 0) {
    return defaultMaxCostUsdPerRequest;
  }
  const parsed = Number(raw);
  if (!Number.isFinite(parsed) || parsed <= 0) {
    return defaultMaxCostUsdPerRequest;
  }
  return parsed;
}

function normalizeChoice<T extends readonly string[]>(
  raw: unknown,
  allowed: T,
  fallback: T[number],
): T[number] | null {
  if (raw === undefined || raw === null) return fallback;
  if (typeof raw !== "string") return null;
  const value = raw.trim().toLowerCase();
  if (value.length === 0) return fallback;
  return (allowed as readonly string[]).includes(value)
    ? (value as T[number])
    : null;
}

/** Bounded, sanitized upstream message (never the key, never the prompt). */
function providerMessage(upstreamJson: unknown): string | null {
  if (upstreamJson === null || typeof upstreamJson !== "object") return null;
  const error = (upstreamJson as { error?: unknown }).error;
  if (error === null || typeof error !== "object") return null;
  const message = (error as { message?: unknown }).message;
  if (typeof message !== "string") return null;
  const trimmed = message.trim();
  if (trimmed.length === 0) return null;
  return trimmed.length > 300 ? `${trimmed.slice(0, 300)}...` : trimmed;
}

type CorsResolution =
  | { status: "ok"; headers: Record<string, string> }
  | { status: "forbidden"; headers: Record<string, string> };

function resolveCors(req: Request, env: ImageEnv): CorsResolution {
  const origin = req.headers.get("origin");
  const allowed = (env.DJPROAI_CORS_ORIGINS ?? "")
    .split(",")
    .map((value) => value.trim())
    .filter((value) => value.length > 0);

  // Native apps send no `Origin` — CORS is a browser-only mechanism.
  if (origin === null) {
    return { status: "ok", headers: {} };
  }
  if (!allowed.includes(origin)) {
    return { status: "forbidden", headers: {} };
  }
  return {
    status: "ok",
    headers: {
      "Access-Control-Allow-Origin": origin,
      "Access-Control-Allow-Headers": "authorization, content-type",
      "Access-Control-Allow-Methods": "POST, OPTIONS",
      "Vary": "Origin",
    },
  };
}

type AuthResult = "ok" | "invalid" | "server_missing_credential";

function authorize(req: Request, env: ImageEnv): AuthResult {
  const expected = env.DJPROAI_SECRET ?? "";
  if (expected.length === 0) {
    // Fail-closed: without a configured server secret nothing is authorized.
    return "server_missing_credential";
  }

  const header = req.headers.get("authorization") ?? "";
  if (!header.startsWith("Bearer ")) {
    return "invalid";
  }
  const provided = header.slice("Bearer ".length).trim();
  if (provided.length === 0) {
    return "invalid";
  }
  return constantTimeEqual(provided, expected) ? "ok" : "invalid";
}

function constantTimeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) {
    return false;
  }
  let diff = 0;
  for (let i = 0; i < a.length; i++) {
    diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  }
  return diff === 0;
}

function json(
  value: unknown,
  status = 200,
  headers: Record<string, string> = {},
): Response {
  return new Response(JSON.stringify(value), {
    status,
    headers: { ...headers, "Content-Type": "application/json" },
  });
}
