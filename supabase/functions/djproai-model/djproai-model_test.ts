// D0 — Security tests for the `djproai-model` Edge Function.
//
// Run with Deno (available in the Supabase deploy/CI environment):
//   deno test supabase/functions/djproai-model/djproai-model_test.ts
//
// Cover the D0 hardening contract:
//   * missing bearer -> rejected
//   * invalid bearer -> rejected
//   * valid bearer -> allowed and the existing flow keeps working
//   * CORS follows the configured allowlist
//   * fail-closed when the server secret is unset
//   * no secret is exposed in responses

import { assertEquals } from "jsr:@std/assert";
import { handleRequest } from "./index.ts";

function makeEnv(
  overrides: Partial<Record<"DEEPSEEK_API_KEY" | "DJPROAI_SECRET" | "DJPROAI_CORS_ORIGINS", string | undefined>> = {},
): Record<string, string | undefined> {
  return {
    DEEPSEEK_API_KEY: "sk-server-test",
    DJPROAI_SECRET: "secret-test",
    DJPROAI_CORS_ORIGINS: "https://app.eventpro.com.br",
    ...overrides,
  };
}

function upstreamOk(): typeof fetch {
  return async () =>
    new Response(
      JSON.stringify({
        id: "chatcmpl-1",
        model: "deepseek-chat",
        choices: [
          { message: { content: "Olá!" }, finish_reason: "stop" },
        ],
        usage: { prompt_tokens: 1, completion_tokens: 1, total_tokens: 2 },
      }),
      { status: 200, headers: { "Content-Type": "application/json" } },
    );
}

const validPost = () =>
  new Request("https://example.supabase.co/functions/v1/djproai-model", {
    method: "POST",
    headers: {
      "Authorization": "Bearer secret-test",
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      messages: [{ role: "user", content: "oi" }],
    }),
  });

Deno.test("bearer ausente → 401 unauthorized, sem chamar upstream", async () => {
  let upstreamCalled = false;
  const res = await handleRequest(
    new Request("https://x/fn", {
      method: "POST",
      body: JSON.stringify({ messages: [{ role: "user", content: "oi" }] }),
    }),
    makeEnv(),
    {
      fetchImpl: async () => {
        upstreamCalled = true;
        return upstreamOk()();
      },
    },
  );
  assertEquals(res.status, 401);
  assertEquals(upstreamCalled, false);
});

Deno.test("bearer inválido → 401 unauthorized", async () => {
  const res = await handleRequest(
    new Request("https://x/fn", {
      method: "POST",
      headers: { authorization: "Bearer wrong-secret" },
      body: JSON.stringify({ messages: [{ role: "user", content: "oi" }] }),
    }),
    makeEnv(),
    { fetchImpl: upstreamOk() },
  );
  assertEquals(res.status, 401);
});

Deno.test("header Authorization sem prefixo Bearer → 401", async () => {
  const res = await handleRequest(
    new Request("https://x/fn", {
      method: "POST",
      headers: { authorization: "secret-test" },
      body: JSON.stringify({ messages: [{ role: "user", content: "oi" }] }),
    }),
    makeEnv(),
    { fetchImpl: upstreamOk() },
  );
  assertEquals(res.status, 401);
});

Deno.test("Bearer vazio → 401", async () => {
  const res = await handleRequest(
    new Request("https://x/fn", {
      method: "POST",
      headers: { authorization: "Bearer " },
      body: JSON.stringify({ messages: [{ role: "user", content: "oi" }] }),
    }),
    makeEnv(),
    { fetchImpl: upstreamOk() },
  );
  assertEquals(res.status, 401);
});

Deno.test("secret do servidor ausente → 503 fail-closed", async () => {
  const res = await handleRequest(
    validPost(),
    makeEnv({ DJPROAI_SECRET: undefined }),
    { fetchImpl: upstreamOk() },
  );
  assertEquals(res.status, 503);
  const body = await res.json();
  assertEquals(body.error.code, "server_missing_credential");
});

Deno.test("bearer válido → 200 e fluxo válido continua (content normalizado)", async () => {
  let upstreamCalled = false;
  const res = await handleRequest(
    validPost(),
    makeEnv(),
    {
      fetchImpl: async (url, init) => {
        upstreamCalled = true;
        const headers = new Headers(init?.headers);
        assertEquals(headers.get("authorization"), "Bearer sk-server-test");
        const sentBody = JSON.parse(String(init?.body));
        assertEquals(sentBody.model, "deepseek-chat");
        return upstreamOk()(url, init);
      },
    },
  );
  assertEquals(res.status, 200);
  assertEquals(upstreamCalled, true);
  const body = await res.json();
  assertEquals(body.content, "Olá!");
  assertEquals(body.usage.totalTokens, 2);
});

Deno.test("nenhum secret vaza em respostas de erro", async () => {
  const res = await handleRequest(
    new Request("https://x/fn", {
      method: "POST",
      headers: { authorization: "Bearer wrong" },
      body: JSON.stringify({ messages: [{ role: "user", content: "oi" }] }),
    }),
    makeEnv(),
    { fetchImpl: upstreamOk() },
  );
  const text = await res.text();
  assertEquals(text.includes("secret-test"), false);
  assertEquals(text.includes("sk-server-test"), false);
});

Deno.test("OPTIONS sem origin (app nativo) → 204 sem ACAO", async () => {
  const res = await handleRequest(
    new Request("https://x/fn", { method: "OPTIONS" }),
    makeEnv(),
  );
  assertEquals(res.status, 204);
  assertEquals(res.headers.get("Access-Control-Allow-Origin"), null);
});

Deno.test("CORS: origin na allowlist → ACAO reflete a origem", async () => {
  const res = await handleRequest(
    new Request("https://x/fn", {
      method: "OPTIONS",
      headers: { origin: "https://app.eventpro.com.br" },
    }),
    makeEnv(),
  );
  assertEquals(res.status, 204);
  assertEquals(
    res.headers.get("Access-Control-Allow-Origin"),
    "https://app.eventpro.com.br",
  );
});

Deno.test("CORS: origin fora da allowlist → 403 mesmo com bearer válido", async () => {
  let upstreamCalled = false;
  const res = await handleRequest(
    new Request("https://x/fn", {
      method: "POST",
      headers: {
        origin: "https://evil.example.com",
        authorization: "Bearer secret-test",
      },
      body: JSON.stringify({ messages: [{ role: "user", content: "oi" }] }),
    }),
    makeEnv(),
    {
      fetchImpl: async () => {
        upstreamCalled = true;
        return upstreamOk()();
      },
    },
  );
  assertEquals(res.status, 403);
  assertEquals(upstreamCalled, false);
});

Deno.test("método GET → 405", async () => {
  const res = await handleRequest(
    new Request("https://x/fn", { method: "GET" }),
    makeEnv(),
  );
  assertEquals(res.status, 405);
});

// FASE 1 (Agent Core) — native tool calling is additive.
Deno.test("tools: repassa tools/tool_choice e devolve toolCalls", async () => {
  const toolRequest = new Request("https://x/fn", {
    method: "POST",
    headers: {
      "Authorization": "Bearer secret-test",
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      messages: [{ role: "user", content: "marca 11h" }],
      tools: [
        {
          type: "function",
          function: { name: "create_event", parameters: { type: "object" } },
        },
      ],
      toolChoice: "auto",
    }),
  });

  let seenTools: unknown;
  let seenToolChoice: unknown;
  const res = await handleRequest(toolRequest, makeEnv(), {
    fetchImpl: async (_url, init) => {
      const sentBody = JSON.parse(String(init?.body));
      seenTools = sentBody.tools;
      seenToolChoice = sentBody.tool_choice;
      return new Response(
        JSON.stringify({
          id: "chatcmpl-tool",
          model: "deepseek-chat",
          choices: [
            {
              message: {
                content: null,
                tool_calls: [
                  {
                    id: "call_1",
                    type: "function",
                    function: {
                      name: "create_event",
                      arguments: "{\"title\":\"Buscar Isabella\"}",
                    },
                  },
                ],
              },
              finish_reason: "tool_calls",
            },
          ],
          usage: { prompt_tokens: 1, completion_tokens: 1, total_tokens: 2 },
        }),
        { status: 200, headers: { "Content-Type": "application/json" } },
      );
    },
  });

  assertEquals(res.status, 200);
  assertEquals(Array.isArray(seenTools), true);
  assertEquals(seenToolChoice, "auto");
  const body = await res.json();
  assertEquals(body.toolCalls.length, 1);
  assertEquals(body.toolCalls[0].function.name, "create_event");
  assertEquals(body.finishReason, "tool_calls");
});

Deno.test("sem tools: payload preserva o contrato anterior", async () => {
  let sentBody: Record<string, unknown> = {};
  const res = await handleRequest(validPost(), makeEnv(), {
    fetchImpl: async (_url, init) => {
      sentBody = JSON.parse(String(init?.body));
      return upstreamOk()();
    },
  });
  assertEquals(res.status, 200);
  assertEquals("tools" in sentBody, false);
  assertEquals("tool_choice" in sentBody, false);
  const body = await res.json();
  assertEquals(body.toolCalls.length, 0);
});
