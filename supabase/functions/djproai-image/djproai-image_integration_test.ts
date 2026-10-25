// IMG-1 — Integration test for `djproai-image` over a REAL HTTP socket.
//
// Why this file exists on top of `djproai-image_test.ts`: the unit suite calls
// `handleRequest` and mocks `fetchImpl`, so it never proves that the function
// behaves correctly when something is actually listening. This one binds a
// local upstream with `Deno.serve` on an ephemeral port, hands `handleRequest`
// the real `fetch`, and drives the whole thing over the wire.
//
// The upstream is ALWAYS a local mock. `OPENAI_IMAGES_URL` is passed as
// dependency injection through the `env` argument — never through the process
// environment — and `buildImageEnv` is asserted to ignore that variable, so this
// test cannot accidentally reach `api.openai.com`. No API key is used, no
// generation is billed, and the mock records every request it receives so the
// "upstream was not called" assertions are real observations.
//
//   deno test --allow-env --allow-net supabase/functions/djproai-image/djproai-image_integration_test.ts

import { assertEquals } from "jsr:@std/assert";
import {
  buildImageEnv,
  handleRequest,
  type ImageEnv,
  maxBodyBytes,
  maxPromptChars,
} from "./index.ts";

const SECRET = "integration-shared-secret";
const FAKE_KEY = "sk-integration-fake-not-a-real-key";
const PNG_B64 = "aW50ZWdyYXRpb24tZmFrZS1wbmc=";

interface MockUpstream {
  url: string;
  received: Array<Record<string, unknown>>;
  stop: () => Promise<void>;
}

/** Upstream falso, em porta efêmera, que registra o que recebe. */
function startMockUpstream(): MockUpstream {
  const received: Array<Record<string, unknown>> = [];
  const server = Deno.serve(
    { hostname: "127.0.0.1", port: 0, onListen: () => {} },
    async (req) => {
      const body = await req.json().catch(() => ({}));
      received.push({
        body,
        authorization: req.headers.get("authorization"),
      });
      const model = (body as { model?: string }).model ?? "gpt-image-1";
      return Response.json({
        created: 1_700_000_000,
        data: [{ b64_json: PNG_B64 }],
        model,
        usage: { total_tokens: 42 },
      });
    },
  );
  const { hostname, port } = server.addr as { hostname: string; port: number };
  return {
    url: `http://${hostname}:${port}/v1/images/generations`,
    received,
    stop: () => server.shutdown(),
  };
}

function envWith(
  upstreamUrl: string,
  overrides: Partial<ImageEnv> = {},
): ImageEnv {
  return {
    OPENAI_API_KEY: FAKE_KEY,
    IMAGE_PAID_GENERATION: "true",
    DJPROAI_SECRET: SECRET,
    ...overrides,
    // Injeção explícita: sempre o mock local.
    OPENAI_IMAGES_URL: upstreamUrl,
  };
}

function post(
  body: unknown,
  secret = SECRET,
  extra: Record<string, string> = {},
): Request {
  return new Request("http://127.0.0.1/functions/v1/djproai-image", {
    method: "POST",
    headers: {
      "Authorization": `Bearer ${secret}`,
      "Content-Type": "application/json",
      ...extra,
    },
    body: typeof body === "string" ? body : JSON.stringify(body),
  });
}

const mock = startMockUpstream();

Deno.test("integração: pedido válido atravessa o socket e volta PNG", async () => {
  const before = mock.received.length;
  const res = await handleRequest(
    post({ prompt: "palco de festival", quality: "low" }),
    envWith(mock.url),
    { fetchImpl: fetch },
  );

  assertEquals(res.status, 200);
  const body = await res.json();
  assertEquals(body.imageBase64, PNG_B64);
  assertEquals(body.mimeType, "image/png");
  assertEquals(body.model, "gpt-image-1");
  assertEquals(body.size, "1024x1024");
  assertEquals(body.quality, "low");

  // O mock realmente recebeu a requisição, com a chave no header.
  assertEquals(mock.received.length, before + 1);
  const last = mock.received.at(-1)!;
  assertEquals(last.authorization, `Bearer ${FAKE_KEY}`);
  const sent = last.body as Record<string, unknown>;
  assertEquals(sent.n, 1);
  assertEquals(sent.output_format, "png");
  // `response_format` não é aceito pelos modelos GPT Image.
  assertEquals(sent.response_format, undefined);
});

Deno.test("integração: modelo fora da allowlist não toca o upstream", async () => {
  const before = mock.received.length;
  const res = await handleRequest(
    post({ prompt: "x", model: "dall-e-3" }),
    envWith(mock.url),
    { fetchImpl: fetch },
  );
  assertEquals(res.status, 400);
  assertEquals((await res.json()).error.code, "invalid_request");
  assertEquals(mock.received.length, before, "upstream não pode ser chamado");
});

Deno.test("integração: gate desligado não toca o upstream", async () => {
  const before = mock.received.length;
  const res = await handleRequest(
    post({ prompt: "x" }),
    envWith(mock.url, { IMAGE_PAID_GENERATION: "false" }),
    { fetchImpl: fetch },
  );
  assertEquals(res.status, 403);
  assertEquals((await res.json()).error.code, "paid_generation_disabled");
  assertEquals(mock.received.length, before, "upstream não pode ser chamado");
});

Deno.test("integração: teto por solicitação não toca o upstream", async () => {
  const before = mock.received.length;
  const res = await handleRequest(
    post({ prompt: "x", quality: "high" }),
    envWith(mock.url, { IMAGE_MAX_COST_USD_PER_REQUEST: "0.01" }),
    { fetchImpl: fetch },
  );
  assertEquals(res.status, 400);
  assertEquals((await res.json()).error.code, "cost_cap_exceeded");
  assertEquals(mock.received.length, before, "upstream não pode ser chamado");
});

Deno.test("integração: bearer errado não toca o upstream", async () => {
  const before = mock.received.length;
  const res = await handleRequest(post({ prompt: "x" }, "errado"), envWith(mock.url), {
    fetchImpl: fetch,
  });
  assertEquals(res.status, 401);
  assertEquals(mock.received.length, before, "upstream não pode ser chamado");
});

Deno.test("integração: corpo gigante é recusado antes de tocar o upstream", async () => {
  const before = mock.received.length;
  const res = await handleRequest(
    post({ prompt: "x".repeat(maxBodyBytes + 1) }),
    envWith(mock.url),
    { fetchImpl: fetch },
  );
  assertEquals(res.status, 413);
  assertEquals((await res.json()).error.code, "payload_too_large");
  assertEquals(mock.received.length, before, "upstream não pode ser chamado");
});

Deno.test("integração: o prompt conta para o teto e bloqueia antes do upstream", async () => {
  // Cap apertado: passa sem prompt, estoura com o prompt no limite. Prova, pela
  // rede, que o custo do prompt é somado — se não fosse, este pedido seria
  // aceito e gastaria acima do teto.
  const before = mock.received.length;
  // gpt-image-1 · low · 1024x1024: saída = 272 × $40/1M = $0.01088.
  // Prompt no limite: 32 000 ÷ 2 = 16 000 tokens × $5/1M = $0.08.
  // Cap 0.05: passa com prompt curto, estoura com prompt longo.
  const cap = 0.05;

  const semPrompt = await handleRequest(
    post({ prompt: "x", model: "gpt-image-1", quality: "low" }),
    envWith(mock.url, { IMAGE_MAX_COST_USD_PER_REQUEST: String(cap) }),
    { fetchImpl: fetch },
  );
  assertEquals(
    semPrompt.status,
    200,
    `prompt curto deveria passar: ${await semPrompt.text()}`,
  );
  assertEquals(mock.received.length, before + 1);

  const comPromptLongo = await handleRequest(
    post({
      prompt: "p".repeat(maxPromptChars),
      model: "gpt-image-1",
      quality: "low",
    }),
    envWith(mock.url, { IMAGE_MAX_COST_USD_PER_REQUEST: String(cap) }),
    { fetchImpl: fetch },
  );
  assertEquals(
    comPromptLongo.status,
    400,
    "o prompt tem de contar para o teto, não só a imagem",
  );
  assertEquals((await comPromptLongo.json()).error.code, "cost_cap_exceeded");
  assertEquals(
    mock.received.length,
    before + 1,
    "o pedido acima do teto não pode tocar o upstream",
  );
});

Deno.test("integração: o documento de erro nunca devolve o segredo", async () => {
  const res = await handleRequest(
    post({ prompt: "x" }, "errado"),
    envWith(mock.url),
    { fetchImpl: fetch },
  );
  const text = await res.text();
  assertEquals(text.includes(SECRET), false);
  assertEquals(text.includes(FAKE_KEY), false);
});

Deno.test("integração: o ambiente de produção nunca aponta para o mock", () => {
  // Trava a garantia de que este arquivo não prova nada sobre um backend
  // configurado para desviar a chave: em produção a variável é ignorada.
  const prod = buildImageEnv((name) =>
    name === "OPENAI_IMAGES_URL" ? mock.url : undefined
  );
  assertEquals(prod.OPENAI_IMAGES_URL, undefined);
});

Deno.test("integração: encerra o mock", async () => {
  await mock.stop();
});
