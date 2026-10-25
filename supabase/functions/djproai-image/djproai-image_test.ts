// IMG-1 — Security tests for the `djproai-image` Edge Function.
//
// Run with Deno (available in the Supabase deploy/CI environment):
//   deno test supabase/functions/djproai-image/djproai-image_test.ts
//
// The contract under test — the same shape that protects `djproai-model`, plus
// the cost layers this function adds:
//   * fail-closed when the app-shared secret is unset
//   * missing / invalid bearer -> rejected, upstream never called
//   * server cost gate off -> refused, upstream never called (the authoritative
//     gate: a rogue client cannot spend by setting its own flag)
//   * cost gate accepts `true` case-insensitively; everything else stays off
//   * model outside the priced allowlist -> 400, upstream never called
//   * model inside the allowlist -> forwarded with the same identity
//   * per-request cost ceiling -> 400 when exceeded, upstream never called
//   * server cost gate on + valid request -> image base64 comes back
//   * invalid prompt / size / quality -> 400, upstream never called
//   * upstream failure -> sanitized 502, never leaking the API key
//   * the API key never appears in any response body
//
// Invariant: every model in `allowedModels` is priced for every allowlisted
// size/quality, so the per-request ceiling is always a real number.

import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert";
import {
  allowedModels,
  allowedQualities,
  allowedSizes,
  buildImageEnv,
  defaultMaxCostUsdPerRequest,
  defaultModel,
  estimateCostUsd,
  handleRequest,
  isPaidGenerationEnabled,
  maxBodyBytes,
  maxCostUsdPerRequest,
  maxPromptChars,
  outputUsdPerMillionTokens,
  textInputUsdPerMillionTokens,
} from "./index.ts";

type EnvKey =
  | "OPENAI_API_KEY"
  | "IMAGE_PAID_GENERATION"
  | "IMAGE_MAX_COST_USD_PER_REQUEST"
  | "DJPROAI_SECRET"
  | "DJPROAI_CORS_ORIGINS"
  | "OPENAI_IMAGES_URL";

function makeEnv(
  overrides: Partial<Record<EnvKey, string | undefined>> = {},
): Record<string, string | undefined> {
  return {
    OPENAI_API_KEY: "sk-server-image-test",
    IMAGE_PAID_GENERATION: "true",
    DJPROAI_SECRET: "secret-test",
    DJPROAI_CORS_ORIGINS: "https://app.eventpro.com.br",
    ...overrides,
  };
}

function imagePayload(b64 = "aW1hZ2UtYnl0ZXM="): string {
  return JSON.stringify({
    created: 1_700_000_000,
    data: [{ b64_json: b64 }],
    model: "gpt-image-1",
    usage: { total_tokens: 42 },
  });
}

function upstreamOk(b64?: string): typeof fetch {
  return async () =>
    new Response(imagePayload(b64), {
      status: 200,
      headers: { "Content-Type": "application/json" },
    });
}

function post(
  body: unknown,
  secret = "secret-test",
  extraHeaders: Record<string, string> = {},
): Request {
  return new Request("https://example.supabase.co/functions/v1/djproai-image", {
    method: "POST",
    headers: {
      "Authorization": `Bearer ${secret}`,
      "Content-Type": "application/json",
      ...extraHeaders,
    },
    body: typeof body === "string" ? body : JSON.stringify(body),
  });
}

/** fetch that fails the test if it is ever reached. */
function forbiddenUpstream(): typeof fetch {
  return async () => {
    throw new Error("upstream must not be called");
  };
}

Deno.test("segredo do servidor ausente → 503 server_missing_credential", async () => {
  const res = await handleRequest(
    post({ prompt: "um palco" }),
    makeEnv({ DJPROAI_SECRET: undefined }),
    { fetchImpl: forbiddenUpstream() },
  );
  assertEquals(res.status, 503);
  const body = await res.json();
  assertEquals(body.error.code, "server_missing_credential");
});

Deno.test("bearer ausente → 401 e upstream não é chamado", async () => {
  const res = await handleRequest(
    new Request("https://x/fn", {
      method: "POST",
      body: JSON.stringify({ prompt: "um palco" }),
    }),
    makeEnv(),
    { fetchImpl: forbiddenUpstream() },
  );
  assertEquals(res.status, 401);
  const body = await res.json();
  assertEquals(body.error.code, "unauthorized");
});

Deno.test("bearer inválido → 401 e upstream não é chamado", async () => {
  const res = await handleRequest(
    post({ prompt: "um palco" }, "wrong-secret"),
    makeEnv(),
    { fetchImpl: forbiddenUpstream() },
  );
  assertEquals(res.status, 401);
});

Deno.test("gate de custo desligado → 403 e upstream não é chamado", async () => {
  const res = await handleRequest(
    post({ prompt: "um palco" }),
    makeEnv({ IMAGE_PAID_GENERATION: "false" }),
    { fetchImpl: forbiddenUpstream() },
  );
  assertEquals(res.status, 403);
  const body = await res.json();
  assertEquals(body.error.code, "paid_generation_disabled");
});

Deno.test("gate de custo aceita `true` sem distinção de caixa", async () => {
  for (const value of ["true", "TRUE", "True", "TrUe", " true "]) {
    const res = await handleRequest(
      post({ prompt: "um palco" }),
      makeEnv({ IMAGE_PAID_GENERATION: value }),
      { fetchImpl: upstreamOk() },
    );
    assertEquals(
      res.status,
      200,
      `valor ${JSON.stringify(value)} deveria liberar a geração`,
    );
  }
});

Deno.test("gate de custo recusa qualquer valor que não seja `true`", async () => {
  for (const value of ["1", "yes", "sim", "on", "true!", "false", "", undefined]) {
    const res = await handleRequest(
      post({ prompt: "um palco" }),
      makeEnv({ IMAGE_PAID_GENERATION: value }),
      { fetchImpl: forbiddenUpstream() },
    );
    assertEquals(
      res.status,
      403,
      `valor ${JSON.stringify(value)} deveria desabilitar a geração`,
    );
    const body = await res.json();
    assertEquals(body.error.code, "paid_generation_disabled");
  }
});

Deno.test("chave OpenAI ausente → 503 server_missing_credential", async () => {
  const res = await handleRequest(
    post({ prompt: "um palco" }),
    makeEnv({ OPENAI_API_KEY: undefined }),
    { fetchImpl: forbiddenUpstream() },
  );
  assertEquals(res.status, 503);
  const body = await res.json();
  assertEquals(body.error.code, "server_missing_credential");
});

Deno.test("requisição válida → devolve a imagem em base64", async () => {
  let calledUrl = "";
  let sentBody: Record<string, unknown> = {};
  let sentAuth = "";
  const res = await handleRequest(
    post({ prompt: "palco de festival com luzes", size: "1536x1024", quality: "high" }),
    makeEnv(),
    {
      fetchImpl: (async (url: string | URL, init?: RequestInit) => {
        calledUrl = String(url);
        sentAuth = (init?.headers as Record<string, string>)["Authorization"];
        sentBody = JSON.parse(String(init?.body));
        return upstreamOk()(url as string, init);
      }) as typeof fetch,
    },
  );

  assertEquals(res.status, 200);
  const body = await res.json();
  assertEquals(body.imageBase64, "aW1hZ2UtYnl0ZXM=");
  assertEquals(body.mimeType, "image/png");
  assertEquals(body.size, "1536x1024");
  assertEquals(body.quality, "high");
  assertEquals(calledUrl, "https://api.openai.com/v1/images/generations");
  assertEquals(sentAuth, "Bearer sk-server-image-test");
  assertEquals(sentBody.n, 1);
  assertEquals(sentBody.output_format, "png");
  // GPT image models reject `response_format`; it must not be sent.
  assertEquals(sentBody.response_format, undefined);
});

Deno.test("defaults documentados quando size/quality/model são omitidos", async () => {
  let sentBody: Record<string, unknown> = {};
  const res = await handleRequest(post({ prompt: "um palco" }), makeEnv(), {
    fetchImpl: (async (url: string | URL, init?: RequestInit) => {
      sentBody = JSON.parse(String(init?.body));
      return upstreamOk()(url as string, init);
    }) as typeof fetch,
  });
  assertEquals(res.status, 200);
  assertEquals(sentBody.model, defaultModel);
  assertEquals(sentBody.size, "1024x1024");
  assertEquals(sentBody.quality, "medium");
});

Deno.test("modelo fora da allowlist → 400 e upstream não é chamado", async () => {
  for (const model of [
    "dall-e-3",
    "gpt-image-2",
    "gpt-image-2.5-sunburst",
    "chatgpt-image-latest",
    "gpt-image-1-turbo",
    "gpt-image",
  ]) {
    const res = await handleRequest(post({ prompt: "x", model }), makeEnv(), {
      fetchImpl: forbiddenUpstream(),
    });
    assertEquals(res.status, 400, model);
    const body = await res.json();
    assertEquals(body.error.code, "invalid_request", model);
    assertEquals(body.error.details, [...allowedModels], model);
  }
});

Deno.test("modelo da allowlist é repassado sem trocar de identidade", async () => {
  for (const model of allowedModels) {
    let sentBody: Record<string, unknown> = {};
    const res = await handleRequest(post({ prompt: "x", model }), makeEnv(), {
      fetchImpl: (async (url: string | URL, init?: RequestInit) => {
        sentBody = JSON.parse(String(init?.body));
        return upstreamOk()(url as string, init);
      }) as typeof fetch,
    });
    assertEquals(res.status, 200, model);
    assertEquals(sentBody.model, model);
  }
});

Deno.test("modelo é normalizado em caixa/espaço como size e quality", async () => {
  for (const raw of ["  gpt-image-1  ", "GPT-IMAGE-1", "Gpt-Image-1"]) {
    let sentBody: Record<string, unknown> = {};
    const res = await handleRequest(post({ prompt: "x", model: raw }), makeEnv(), {
      fetchImpl: (async (url: string | URL, init?: RequestInit) => {
        sentBody = JSON.parse(String(init?.body));
        return upstreamOk()(url as string, init);
      }) as typeof fetch,
    });
    assertEquals(res.status, 200, JSON.stringify(raw));
    assertEquals(sentBody.model, "gpt-image-1", JSON.stringify(raw));
  }
});

Deno.test("todo modelo da allowlist tem preço e tokens documentados", () => {
  // Mantém a invariante que torna o teto por solicitação um número real: um
  // modelo admitido sem preço (de saída **ou** de texto) faria
  // `estimateCostUsd` devolver `null`.
  for (const model of allowedModels) {
    assert(
      typeof outputUsdPerMillionTokens[model] === "number",
      `modelo ${model} admitido sem preço de saída`,
    );
    assert(
      typeof textInputUsdPerMillionTokens[model] === "number",
      `modelo ${model} admitido sem preço de texto de entrada — o teto não ` +
        `conseguiria precificar o prompt`,
    );
    for (const quality of allowedQualities) {
      for (const size of allowedSizes) {
        const cost = estimateCostUsd(model, size, quality, maxPromptChars);
        assert(
          cost !== null && cost > 0,
          `${model} ${quality} ${size} não tem custo calculável`,
        );
      }
    }
  }
});

Deno.test("teto: TODA combinação permitida, no prompt máximo, cabe no default", () => {
  // O invariante que dá sentido ao número: o default é o pior caso da allowlist
  // com o maior prompt aceito, então nada legítimo é recusado e o teto continua
  // sendo um limite duro. Se um modelo mais caro entrar, este teste falha.
  let worst = 0;
  let worstLabel = "";
  for (const model of allowedModels) {
    for (const quality of allowedQualities) {
      for (const size of allowedSizes) {
        const cost = estimateCostUsd(model, size, quality, maxPromptChars)!;
        if (cost > worst) {
          worst = cost;
          worstLabel = `${model} ${quality} ${size}`;
        }
      }
    }
  }
  assert(
    worst <= defaultMaxCostUsdPerRequest,
    `o pior caso (${worstLabel} = US$ ${worst.toFixed(5)}) excede o default ` +
      `US$ ${defaultMaxCostUsdPerRequest}`,
  );
  // O default não pode ser frouxo: precisa estar a menos de 10% do pior caso.
  assert(
    worst > defaultMaxCostUsdPerRequest * 0.9,
    `default US$ ${defaultMaxCostUsdPerRequest} está frouxo para o pior caso ` +
      `US$ ${worst.toFixed(5)}`,
  );
});

Deno.test("teto: o prompt entra na conta (não só os tokens de saída)", () => {
  const model = "gpt-image-1";
  const size = "1024x1024";
  const quality = "medium";

  const semPrompt = estimateCostUsd(model, size, quality, 0)!;
  const comPrompt = estimateCostUsd(model, size, quality, maxPromptChars)!;

  // Só os tokens de saída não podem ser o teto inteiro: o prompt é cobrado.
  assert(
    comPrompt > semPrompt,
    "o custo do prompt não foi somado — o teto voltaria a limitar só a imagem",
  );
  // 32 000 chars ÷ 2 chars/token = 16 000 tokens × US$ 5/1M = US$ 0,08.
  assertEquals(comPrompt - semPrompt, 0.08);

  // E o pior caso da allowlist agora considera as duas parcelas.
  const piorSaida = estimateCostUsd("gpt-image-1", "1024x1536", "high", 0)!;
  assertEquals(piorSaida.toFixed(5), "0.24960");
  const piorTotal = estimateCostUsd(
    "gpt-image-1",
    "1024x1536",
    "high",
    maxPromptChars,
  )!;
  assertEquals(piorTotal.toFixed(5), "0.32960");
});

Deno.test("teto por solicitação: a combinação mais cara da allowlist passa no default", async () => {
  // gpt-image-1 · high · 1536x1024, com o prompt no limite: o pior caso real.
  const worstCase = estimateCostUsd(
    "gpt-image-1",
    "1536x1024",
    "high",
    maxPromptChars,
  )!;
  assert(worstCase > 0.24 && worstCase <= defaultMaxCostUsdPerRequest);

  const res = await handleRequest(
    post({ prompt: "x", quality: "high", size: "1536x1024" }),

    makeEnv(),
    { fetchImpl: upstreamOk() },
  );
  assertEquals(res.status, 200);
});

Deno.test("teto por solicitação: cap menor bloqueia antes do upstream", async () => {
  const res = await handleRequest(
    post({ prompt: "x", quality: "high", size: "1024x1536" }),
    makeEnv({ IMAGE_MAX_COST_USD_PER_REQUEST: "0.05" }),
    { fetchImpl: forbiddenUpstream() },
  );
  assertEquals(res.status, 400);
  const body = await res.json();
  assertEquals(body.error.code, "cost_cap_exceeded");
  assertStringIncludes(body.error.details[0], "estimate_usd:0.2496");
  assertEquals(body.error.details[1], "cap_usd:0.0500");
});

Deno.test("teto por solicitação: cap inválido cai no default conservador", () => {
  const cases: Array<string | undefined> = [
    undefined,
    "",
    "   ",
    "abc",
    "-1",
    "0",
    "NaN",
    "Infinity",
  ];
  for (const value of cases) {
    assertEquals(
      maxCostUsdPerRequest({ IMAGE_MAX_COST_USD_PER_REQUEST: value }),
      defaultMaxCostUsdPerRequest,
      JSON.stringify(value),
    );
  }
  assertEquals(
    maxCostUsdPerRequest({ IMAGE_MAX_COST_USD_PER_REQUEST: "0.01" }),
    0.01,
  );
});

Deno.test("body acima do limite → 413 sem chamar o upstream", async () => {
  let called = false;
  const fetchImpl = (() => {
    called = true;
    return Promise.resolve(Response.json({ data: [] }));
  }) as typeof fetch;

  const huge = "x".repeat(maxBodyBytes + 1);
  const res = await handleRequest(
    post({ prompt: huge }),
    makeEnv(),
    { fetchImpl },
  );

  assertEquals(res.status, 413);
  assertEquals((await res.json()).error.code, "payload_too_large");
  assertEquals(called, false, "upstream não pode ser chamado");
});

Deno.test("Content-Length mentiroso não escapa do limite", async () => {
  // O header é consultivo: um cliente pode omitir (ou mentir) o valor. O corpo
  // computado precisa ser conferido de novo, senão o limite é decorativo.
  let called = false;
  const fetchImpl = (() => {
    called = true;
    return Promise.resolve(Response.json({ data: [] }));
  }) as typeof fetch;

  const req = new Request("http://x/functions/v1/djproai-image", {
    method: "POST",
    headers: {
      "Authorization": "Bearer secret-test",
      "Content-Type": "application/json",
      // Declara 10 bytes, envia muito mais.
      "Content-Length": "10",
    },
    body: JSON.stringify({ prompt: "y".repeat(maxBodyBytes + 1) }),
  });

  const res = await handleRequest(req, makeEnv(), { fetchImpl });
  assertEquals(res.status, 413);
  assertEquals(called, false, "upstream não pode ser chamado");
});

Deno.test("segredo do servidor nunca aparece em nenhuma resposta de erro", async () => {
  // Varredura defensiva: o segredo e a chave não podem vazar por mensagem.
  const env = makeEnv();
  const cases = [
    await handleRequest(new Request("http://x/", { method: "GET" }), env),
    await handleRequest(post({ prompt: "x" }, "errado"), env),
    await handleRequest(post({ prompt: "" }), env),
    await handleRequest(post("{ isso não é json"), env),
    await handleRequest(post({ prompt: "x", model: "dall-e-3" }), env, {
      fetchImpl: (() =>
        Promise.resolve(
          Response.json({ error: { message: "upstream morreu" } }, {
            status: 500,
          }),
        )) as typeof fetch,
    }),
  ];

  for (const res of cases) {
    const text = await res.text();
    assertEquals(
      text.includes("secret-test"),
      false,
      `segredo vazou: ${text.slice(0, 200)}`,
    );
    assertEquals(
      text.includes("sk-server-image-test"),
      false,
      `chave vazou: ${text.slice(0, 200)}`,
    );
  }
});

Deno.test("resposta de erro do provedor é truncada em 300 caracteres", async () => {
  const long = "z".repeat(5000);
  const res = await handleRequest(post({ prompt: "x" }), makeEnv(), {
    fetchImpl: (() =>
      Promise.resolve(
        Response.json({ error: { message: long } }, { status: 400 }),
      )) as typeof fetch,
  });

  assertEquals(res.status, 502);
  const message = (await res.json()).error.message as string;
  assert(message.length <= 303, `mensagem não foi truncada: ${message.length}`);
});

Deno.test("upstream que estoura o tempo vira 502 estruturado, não espera infinita", async () => {
  const res = await handleRequest(post({ prompt: "x" }), makeEnv(), {
    fetchImpl: (() =>
      Promise.reject(
        new DOMException("The operation timed out.", "TimeoutError"),
      )) as typeof fetch,
  });

  assertEquals(res.status, 502);
  const body = await res.json();
  assertEquals(body.error.code, "provider_unavailable");
  assertEquals(
    body.error.message.includes("did not answer in time"),
    true,
    "o timeout precisa ser distinguível de indisponibilidade",
  );
});

Deno.test("buildImageEnv não aceita OPENAI_IMAGES_URL do ambiente", () => {
  // O host do upstream é injeção de dependência de teste, não configuração:
  // se viesse do ambiente, um erro de configuração mandaria a OPENAI_API_KEY
  // para um host arbitrário.
  const provided: Record<string, string> = {
    OPENAI_API_KEY: "sk-x",
    IMAGE_PAID_GENERATION: "true",
    IMAGE_MAX_COST_USD_PER_REQUEST: "0.25",
    DJPROAI_SECRET: "s",
    DJPROAI_CORS_ORIGINS: "https://app.eventpro.com.br",
    OPENAI_IMAGES_URL: "https://evil.example/v1/images/generations",
  };
  const env = buildImageEnv((name) => provided[name]);
  assertEquals(
    Object.hasOwn(env, "OPENAI_IMAGES_URL"),
    false,
    "OPENAI_IMAGES_URL não pode ser lida do ambiente",
  );
  assertEquals(env.OPENAI_IMAGES_URL, undefined);
  // Os outros campos continuam vindo do ambiente normalmente.
  assertEquals(env.OPENAI_API_KEY, "sk-x");
  assertEquals(env.IMAGE_PAID_GENERATION, "true");
  assertEquals(env.IMAGE_MAX_COST_USD_PER_REQUEST, "0.25");
  assertEquals(env.DJPROAI_SECRET, "s");
  assertEquals(env.DJPROAI_CORS_ORIGINS, "https://app.eventpro.com.br");
});

Deno.test("buildImageEnv: ambiente vazio → tudo undefined (fail-closed)", () => {
  const env = buildImageEnv(() => undefined);
  assertEquals(env.OPENAI_API_KEY, undefined);
  assertEquals(env.IMAGE_PAID_GENERATION, undefined);
  assertEquals(env.DJPROAI_SECRET, undefined);
  assertEquals(isPaidGenerationEnabled(env), false);
  assertEquals(maxCostUsdPerRequest(env), defaultMaxCostUsdPerRequest);
});

Deno.test("prompt vazio/ausente → 400", async () => {
  for (const body of [{}, { prompt: "   " }, { prompt: 42 }]) {
    const res = await handleRequest(post(body), makeEnv(), {
      fetchImpl: forbiddenUpstream(),
    });
    assertEquals(res.status, 400);
  }
});

Deno.test("prompt acima do limite → 400", async () => {
  const res = await handleRequest(
    post({ prompt: "a".repeat(32_001) }),
    makeEnv(),
    { fetchImpl: forbiddenUpstream() },
  );
  assertEquals(res.status, 400);
  const body = await res.json();
  assertEquals(body.error.code, "invalid_request");
});

Deno.test("size/quality fora da lista → 400, sem adivinhar valores", async () => {
  for (const body of [
    { prompt: "x", size: "2048x2048" },
    { prompt: "x", quality: "ultra" },
    { prompt: "x", size: 1024 },
  ]) {
    const res = await handleRequest(post(body), makeEnv(), {
      fetchImpl: forbiddenUpstream(),
    });
    assertEquals(res.status, 400, JSON.stringify(body));
  }
});

Deno.test("erro do provedor → 502 sanitizado, sem vazar a chave", async () => {
  const res = await handleRequest(post({ prompt: "x" }), makeEnv(), {
    fetchImpl: (async () =>
      new Response(
        JSON.stringify({
          error: { message: "Billing hard limit reached", type: "invalid_request_error" },
        }),
        { status: 400, headers: { "Content-Type": "application/json" } },
      )) as typeof fetch,
  });
  assertEquals(res.status, 502);
  const body = await res.json();
  assertEquals(body.error.code, "provider_error");
  assertStringIncludes(body.error.message, "Billing hard limit reached");
  assertEquals(JSON.stringify(body).includes("sk-server-image-test"), false);
});

Deno.test("resposta sem imagem → 502 empty_image", async () => {
  const res = await handleRequest(post({ prompt: "x" }), makeEnv(), {
    fetchImpl: (async () =>
      new Response(JSON.stringify({ created: 1, data: [{}] }), {
        status: 200,
        headers: { "Content-Type": "application/json" },
      })) as typeof fetch,
  });
  assertEquals(res.status, 502);
  const body = await res.json();
  assertEquals(body.error.code, "empty_image");
});

Deno.test("JSON inválido → 400", async () => {
  const res = await handleRequest(post("{nao-e-json"), makeEnv(), {
    fetchImpl: forbiddenUpstream(),
  });
  assertEquals(res.status, 400);
});

Deno.test("método diferente de POST → 405", async () => {
  const res = await handleRequest(
    new Request("https://x/fn", { method: "GET" }),
    makeEnv(),
    { fetchImpl: forbiddenUpstream() },
  );
  assertEquals(res.status, 405);
});

Deno.test("CORS reflete apenas origens da allowlist", async () => {
  const allowed = await handleRequest(
    post({ prompt: "x" }, "secret-test", { Origin: "https://app.eventpro.com.br" }),
    makeEnv(),
    { fetchImpl: upstreamOk() },
  );
  assertEquals(
    allowed.headers.get("Access-Control-Allow-Origin"),
    "https://app.eventpro.com.br",
  );

  const blocked = await handleRequest(
    post({ prompt: "x" }, "secret-test", { Origin: "https://evil.example" }),
    makeEnv(),
    { fetchImpl: forbiddenUpstream() },
  );
  assertEquals(blocked.status, 403);
});

Deno.test("preflight OPTIONS da allowlist → 204", async () => {
  const res = await handleRequest(
    new Request("https://x/fn", {
      method: "OPTIONS",
      headers: { Origin: "https://app.eventpro.com.br" },
    }),
    makeEnv(),
    { fetchImpl: forbiddenUpstream() },
  );
  assertEquals(res.status, 204);
});
