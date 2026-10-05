// C5.1 + D0 — Secure backend proxy for DJ PRO AI model inference.
//
// The Flutter app NEVER holds the DeepSeek API key. This Edge Function owns it
// via server-side environment and forwards the normalized EventPRO contract to
// the OpenAI-compatible DeepSeek API. No business logic — proxy only.
//
// D0 security hardening:
//   * Bearer auth: every request must present
//     `Authorization: Bearer <DJPROAI_SECRET>` (server-side secret, set via
//     `supabase secrets set DJPROAI_SECRET=...`). Requests without a bearer,
//     with an invalid one, or when the server secret is unset are rejected
//     (fail-closed). The header presence alone is never trusted.
//   * CORS: restricted from `*` to the allowlist in `DJPROAI_CORS_ORIGINS`
//     (comma-separated). Native apps send no `Origin`, so CORS does not apply
//     to them; browser origins are only reflected when allowlisted.
//
// Normalized request (Flutter -> this function):
//   {
//     "messages": [{ "role": "system|user|assistant", "content": "..." }],
//     "model"?: string,
//     "temperature"?: number,
//     "maxTokens"?: number,
//     "jsonMode"?: boolean
//   }
//
// Normalized response (this function -> Flutter):
//   {
//     "id": string,
//     "model": string,
//     "content": string,
//     "finishReason": string,
//     "usage": { "promptTokens": number, "completionTokens": number, "totalTokens": number }
//   }
//
// Structured error:
//   { "error": { "code": string, "message": string, "details"?: string[] } }

export interface DjproaiEnv {
  DEEPSEEK_API_KEY?: string;
  DJPROAI_SECRET?: string;
  DJPROAI_CORS_ORIGINS?: string;
}

export interface DjproaiHandlerDeps {
  /** Injectable fetch for tests. Defaults to the global fetch. */
  fetchImpl?: typeof fetch;
}

const deepSeekUrl = "https://api.deepseek.com/chat/completions";

export async function handleRequest(
  req: Request,
  env: DjproaiEnv,
  deps: DjproaiHandlerDeps = {},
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
    return new Response("ok", { status: 204, headers: corsHeaders });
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

  const apiKey = env.DEEPSEEK_API_KEY;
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

  let body: unknown;
  try {
    body = await req.json();
  } catch {
    return json(
      { error: { code: "invalid_request", message: "Invalid JSON body." } },
      400,
      corsHeaders,
    );
  }

  const record = body as {
    messages?: Array<{ role?: string; content?: string }>;
    model?: string;
    temperature?: number;
    maxTokens?: number;
    jsonMode?: boolean;
    // FASE 1 (Agent Core) — optional tool calling. Absent fields keep the
    // request byte-identical to the previous text-only contract.
    tools?: unknown[];
    toolChoice?: unknown;
  };
  const messages = Array.isArray(record.messages) ? record.messages : [];
  if (messages.length === 0) {
    return json(
      { error: { code: "invalid_request", message: "messages is required." } },
      400,
      corsHeaders,
    );
  }

  const hasTools = Array.isArray(record.tools) && record.tools.length > 0;
  const payload = {
    model: record.model ?? "deepseek-chat",
    messages,
    stream: false,
    ...(record.temperature != null ? { temperature: record.temperature } : {}),
    ...(record.maxTokens != null ? { max_tokens: record.maxTokens } : {}),
    ...(record.jsonMode === true
      ? { response_format: { type: "json_object" } }
      : {}),
    // Additive: only present when the caller sent tools.
    ...(hasTools ? { tools: record.tools } : {}),
    ...(hasTools
      ? { tool_choice: record.toolChoice ?? "auto" }
      : {}),
  };

  try {
    const upstream = await fetchImpl(deepSeekUrl, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "Authorization": `Bearer ${apiKey}`,
      },
      body: JSON.stringify(payload),
    });

    const upstreamJson: unknown = await upstream.json().catch(() => null);
    if (!upstream.ok || !upstreamJson) {
      return json(
        {
          error: {
            code: "provider_error",
            message: "DeepSeek error.",
            details: [`status:${upstream.status}`],
          },
        },
        502,
        corsHeaders,
      );
    }

    const result = upstreamJson as {
      id?: string;
      model?: string;
      choices?: Array<{
        message?: {
          content?: string | null;
          tool_calls?: Array<{
            id?: string;
            type?: string;
            function?: { name?: string; arguments?: string };
          }>;
        };
        finish_reason?: string;
      }>;
      usage?: {
        prompt_tokens?: number;
        completion_tokens?: number;
        total_tokens?: number;
      };
    };
    const choice = result.choices?.[0];
    const usage = result.usage ?? {};

    // FASE 1 — forward native tool calls unchanged (arguments stay a JSON
    // string; the Dart decoder owns the parse). Empty when the model answered
    // with text only, preserving the previous response shape.
    const toolCalls = (choice?.message?.tool_calls ?? []).map((call) => ({
      id: call.id ?? crypto.randomUUID(),
      type: call.type ?? "function",
      function: {
        name: call.function?.name ?? "",
        arguments: call.function?.arguments ?? "{}",
      },
    }));

    return json({
      id: result.id ?? crypto.randomUUID(),
      model: result.model ?? record.model ?? "deepseek-chat",
      content: choice?.message?.content ?? "",
      finishReason: choice?.finish_reason ?? "stop",
      toolCalls,
      usage: {
        promptTokens: usage.prompt_tokens ?? 0,
        completionTokens: usage.completion_tokens ?? 0,
        totalTokens: usage.total_tokens ?? 0,
      },
    }, 200, corsHeaders);
  } catch {
    return json(
      {
        error: {
          code: "provider_unavailable",
          message: "Backend upstream unavailable.",
        },
      },
      502,
      corsHeaders,
    );
  }
}

Deno.serve(async (req) => {
  const env: DjproaiEnv = {
    DEEPSEEK_API_KEY: Deno.env.get("DEEPSEEK_API_KEY") ?? undefined,
    DJPROAI_SECRET: Deno.env.get("DJPROAI_SECRET") ?? undefined,
    DJPROAI_CORS_ORIGINS: Deno.env.get("DJPROAI_CORS_ORIGINS") ?? undefined,
  };
  return handleRequest(req, env);
});

// ------------------------------------------------------------------ helpers

type CorsResolution =
  | { status: "ok"; headers: Record<string, string> }
  | { status: "forbidden"; headers: Record<string, string> };

function resolveCors(req: Request, env: DjproaiEnv): CorsResolution {
  const origin = req.headers.get("origin");
  const allowed = (env.DJPROAI_CORS_ORIGINS ?? "")
    .split(",")
    .map((value) => value.trim())
    .filter((value) => value.length > 0);

  // Native apps send no `Origin` — CORS is a browser-only mechanism, so no
  // CORS headers are needed and the request is not cross-origin.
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

function authorize(req: Request, env: DjproaiEnv): AuthResult {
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
