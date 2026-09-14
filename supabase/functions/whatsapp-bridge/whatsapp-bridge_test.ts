// D1 — Tests for the `whatsapp-bridge` Edge Function.
//
// Run under Deno (Supabase environment) or Node (type-stripped, local):
//   deno test supabase/functions/whatsapp-bridge/whatsapp-bridge_test.ts
//   node   supabase/functions/whatsapp-bridge/whatsapp-bridge_test.ts
//
// Covers the D1 contract:
//   * webhook verification (valid/invalid)
//   * webhook delivery signature (valid/invalid/malformed)
//   * payload validation and unsupported types
//   * idempotency by `wamid` (no double persist, no double reply)
//   * app routes auth (inbox/reply/processed) — no anonymous calls
//   * reply: success, Meta error, invalid token, upstream timeout
//   * no secret leakage in errors

import {
  handleRequest,
  hmacSha256Hex,
  type WhatsappBridgeEnv,
  type WhatsappMessageRecord,
  type WhatsappStore,
} from "./index.ts";

// ------------------------------------------------------------- test harness

interface RegisteredTest {
  name: string;
  fn: () => void | Promise<void>;
}

const registeredTests: RegisteredTest[] = [];

export function test(name: string, fn: () => void | Promise<void>): void {
  registeredTests.push({ name, fn });
  const denoGlobal = (globalThis as { Deno?: { test: typeof test } }).Deno;
  if (denoGlobal?.test) {
    denoGlobal.test(name, fn);
  }
}

export function assertEquals(actual: unknown, expected: unknown): void {
  const a = JSON.stringify(actual);
  const e = JSON.stringify(expected);
  if (a !== e) {
    throw new Error(
      `assertion failed\n  actual:   ${a}\n  expected: ${e}`,
    );
  }
}

const isMain =
  typeof (import.meta as { main?: boolean }).main === "boolean"
    ? (import.meta as { main?: boolean }).main
    : process.argv[1]?.endsWith("whatsapp-bridge_test.ts") ?? false;

// ------------------------------------------------------------------ fixtures

const env: WhatsappBridgeEnv = {
  WHATSAPP_VERIFY_TOKEN: "verify-token-test",
  WHATSAPP_APP_SECRET: "app-secret-test",
  WHATSAPP_ACCESS_TOKEN: "EAATestToken",
  WHATSAPP_PHONE_NUMBER_ID: "123456789",
  BRIDGE_API_KEY: "bridge-key-test",
};

class FakeStore implements WhatsappStore {
  messages: WhatsappMessageRecord[] = [];
  outbound: WhatsappMessageRecord[] = [];
  conversations = new Map<string, string>();
  inserts = 0;

  async findMessageByWamid(wamid: string) {
    return this.messages.find((m) => m.wamid === wamid) ?? null;
  }

  async createConversationIfMissing(contact: string) {
    const existing = this.conversations.get(contact);
    if (existing) return existing;
    const id = `conv-${this.conversations.size + 1}`;
    this.conversations.set(contact, id);
    return id;
  }

  async insertMessage(record: WhatsappMessageRecord) {
    this.inserts++;
    this.messages.push(record);
  }

  async listPendingMessages(limit: number) {
    return this.messages
      .filter((m) => m.direction === "inbound" && m.status === "pending")
      .slice(0, limit);
  }

  async markProcessed(messageIds: string[]) {
    for (const id of messageIds) {
      const message = this.messages.find((m) => m.id === id);
      if (message) message.status = "processed";
    }
  }

  async insertOutbound(record: WhatsappMessageRecord) {
    this.outbound.push(record);
  }
}

const textMessageBody = JSON.stringify({
  object: "whatsapp_business_account",
  entry: [
    {
      id: "acc-1",
      changes: [
        {
          value: {
            messaging_product: "whatsapp",
            metadata: { phone_number_id: "123456789" },
            contacts: [{ profile: { name: "Maria" }, wa_id: "5511999998888" }],
            messages: [
              {
                from: "5511999998888",
                id: "wamid.HBgTEST",
                timestamp: "1724800000",
                type: "text",
                text: { body: "Olá, tudo bem?" },
              },
            ],
          },
        },
      ],
    },
  ],
});

function signedPost(
  body: string,
  store: WhatsappStore,
  overrides: Record<string, string> = {},
): Request {
  const headers: Record<string, string> = {
    "X-Hub-Signature-256": `sha256=${hmacSha256Hex(
      env.WHATSAPP_APP_SECRET ?? "",
      body,
    )}`,
    ...overrides,
  };
  return new Request("https://x.supabase.co/functions/v1/whatsapp-bridge", {
    method: "POST",
    headers,
    body,
  });
}

function inboxRequest(apiKey: string | null = env.BRIDGE_API_KEY): Request {
  return new Request("https://x.supabase.co/functions/v1/whatsapp-bridge/inbox", {
    method: "GET",
    headers: apiKey == null ? {} : { authorization: `Bearer ${apiKey}` },
  });
}

// -------------------------------------------------------------------- tests

test("verification válida → 200 com hub.challenge", async () => {
  const store = new FakeStore();
  const res = await handleRequest(
    new Request(
      "https://x.supabase.co/functions/v1/whatsapp-bridge?hub.mode=subscribe&hub.verify_token=verify-token-test&hub.challenge=CHALLENGE_123",
    ),
    env,
    { store },
  );
  assertEquals(res.status, 200);
  assertEquals(await res.text(), "CHALLENGE_123");
});

test("verification inválida → 403", async () => {
  const store = new FakeStore();
  const res = await handleRequest(
    new Request(
      "https://x.supabase.co/functions/v1/whatsapp-bridge?hub.mode=subscribe&hub.verify_token=wrong&hub.challenge=X",
    ),
    env,
    { store },
  );
  assertEquals(res.status, 403);
});

test("barra final na URL do webhook → 200 com hub.challenge (Meta aceita a URL colada)", async () => {
  const store = new FakeStore();
  const res = await handleRequest(
    new Request(
      "https://x.supabase.co/functions/v1/whatsapp-bridge/?hub.mode=subscribe&hub.verify_token=verify-token-test&hub.challenge=CHALLENGE_123",
    ),
    env,
    { store },
  );
  assertEquals(res.status, 200);
  assertEquals(await res.text(), "CHALLENGE_123");
});

test("barra final na URL do webhook (POST) → 200 e persiste", async () => {
  const store = new FakeStore();
  const res = await handleRequest(
    new Request("https://x.supabase.co/functions/v1/whatsapp-bridge/", {
      method: "POST",
      headers: {
        "X-Hub-Signature-256": `sha256=${hmacSha256Hex(
          env.WHATSAPP_APP_SECRET ?? "",
          textMessageBody,
        )}`,
      },
      body: textMessageBody,
    }),
    env,
    { store },
  );
  assertEquals(res.status, 200);
  assertEquals(store.inserts, 1);
});

test("barra final em /inbox → mesma rota autenticada", async () => {
  const store = new FakeStore();
  const res = await handleRequest(
    new Request(
      "https://x.supabase.co/functions/v1/whatsapp-bridge/inbox/?limit=5",
      { headers: { authorization: "Bearer bridge-key-test" } },
    ),
    env,
    { store },
  );
  assertEquals(res.status, 200);
  const body = await res.json();
  assertEquals(body.count, 0);
});

test("barra final em /reply → mesma rota autenticada (401 sem bearer)", async () => {
  const store = new FakeStore();
  const res = await handleRequest(
    new Request("https://x.supabase.co/functions/v1/whatsapp-bridge/reply/", {
      method: "POST",
    }),
    env,
    { store },
  );
  assertEquals(res.status, 401);
});

test("webhook com assinatura válida → 200, mensagem persistida e pendente", async () => {
  const store = new FakeStore();
  const res = await handleRequest(signedPost(textMessageBody, store), env, {
    store,
  });
  assertEquals(res.status, 200);
  const body = await res.json();
  assertEquals(body.accepted, 1);
  assertEquals(store.inserts, 1);
  assertEquals(store.messages[0].wamid, "wamid.HBgTEST");
  assertEquals(store.messages[0].direction, "inbound");
  assertEquals(store.messages[0].status, "pending");
  assertEquals(store.messages[0].content, "Olá, tudo bem?");
  assertEquals(store.messages[0].from, "5511999998888");
});

test("webhook com assinatura inválida → 401 sem persistir", async () => {
  const store = new FakeStore();
  const res = await handleRequest(
    new Request("https://x.supabase.co/functions/v1/whatsapp-bridge", {
      method: "POST",
      headers: { "X-Hub-Signature-256": "sha256=" + "0".repeat(64) },
      body: textMessageBody,
    }),
    env,
    { store },
  );
  assertEquals(res.status, 401);
  assertEquals(store.inserts, 0);
});

test("webhook sem header de assinatura → 401", async () => {
  const store = new FakeStore();
  const res = await handleRequest(
    new Request("https://x.supabase.co/functions/v1/whatsapp-bridge", {
      method: "POST",
      body: textMessageBody,
    }),
    env,
    { store },
  );
  assertEquals(res.status, 401);
});

test("payload malformado (JSON inválido) → 400", async () => {
  const store = new FakeStore();
  const res = await handleRequest(
    signedPost("{invalid json", store),
    env,
    { store },
  );
  assertEquals(res.status, 400);
});

test("tipo não suportado (sem messages) → 200 sem persistir", async () => {
  const store = new FakeStore();
  const statusBody = JSON.stringify({
    object: "whatsapp_business_account",
    entry: [
      {
        id: "acc-1",
        changes: [
          {
            value: {
              messaging_product: "whatsapp",
              statuses: [{ id: "wamid.status", status: "delivered" }],
            },
          },
        ],
      },
    ],
  });
  const res = await handleRequest(signedPost(statusBody, store), env, {
    store,
  });
  assertEquals(res.status, 200);
  assertEquals(store.inserts, 0);
});

test("idempotência: mesmo wamid entregue 2× → uma só mensagem persistida", async () => {
  const store = new FakeStore();
  await handleRequest(signedPost(textMessageBody, store), env, { store });
  await handleRequest(signedPost(textMessageBody, store), env, { store });

  assertEquals(store.inserts, 1);
  assertEquals(
    store.messages.filter((m) => m.wamid === "wamid.HBgTEST").length,
    1,
  );
});

test("inbox sem bearer → 401", async () => {
  const store = new FakeStore();
  const res = await handleRequest(inboxRequest(null), env, { store });
  assertEquals(res.status, 401);
});

test("inbox com bearer inválido → 401", async () => {
  const store = new FakeStore();
  const res = await handleRequest(inboxRequest("wrong"), env, { store });
  assertEquals(res.status, 401);
});

test("inbox com bearer válido → mensagens pendentes com telefone completo", async () => {
  const store = new FakeStore();
  await handleRequest(signedPost(textMessageBody, store), env, { store });

  const res = await handleRequest(inboxRequest(), env, { store });
  assertEquals(res.status, 200);
  const body = await res.json();
  assertEquals(body.count, 1);
  assertEquals(body.messages[0].wamid, "wamid.HBgTEST");
  // Endpoint autenticado: o app precisa do telefone real para o resolvedor.
  assertEquals(body.messages[0].from, "5511999998888");
});

test("reply sem bearer → 401", async () => {
  const store = new FakeStore();
  const res = await handleRequest(
    new Request("https://x.supabase.co/functions/v1/whatsapp-bridge/reply", {
      method: "POST",
      body: JSON.stringify({ to: "5511999998888", text: "Olá!" }),
    }),
    env,
    { store },
  );
  assertEquals(res.status, 401);
});

test("reply bem-sucedido → 200, chama Meta e registra outbound", async () => {
  const store = new FakeStore();
  let metaCalled = false;
  let metaAuth = "";
  let metaBody: string | null = null;
  const res = await handleRequest(
    new Request("https://x.supabase.co/functions/v1/whatsapp-bridge/reply", {
      method: "POST",
      headers: { authorization: `Bearer ${env.BRIDGE_API_KEY}` },
      body: JSON.stringify({ to: "5511999998888", text: "Olá! Como posso ajudar?" }),
    }),
    env,
    {
      store,
      fetchImpl: async (url, init) => {
        metaCalled = true;
        const headers = new Headers(init?.headers);
        metaAuth = headers.get("authorization") ?? "";
        metaBody = typeof init?.body === "string" ? init.body : null;
        assertEquals(String(url), "https://graph.facebook.com/v26.0/123456789/messages");
        return new Response(JSON.stringify({ messages: [{ id: "wamid.out" }] }), {
          status: 200,
        });
      },
    },
  );
  assertEquals(res.status, 200);
  assertEquals(metaCalled, true);
  assertEquals(metaAuth, "Bearer EAATestToken");
  assertEquals(metaBody, JSON.stringify({
    messaging_product: "whatsapp",
    recipient_type: "individual",
    to: "5511999998888",
    type: "text",
    text: { body: "Olá! Como posso ajudar?" },
  }));
  assertEquals(store.outbound.length, 1);
  assertEquals(store.outbound[0].direction, "outbound");
  assertEquals(store.outbound[0].status, "sent");
  assertEquals(store.outbound[0].content, "Olá! Como posso ajudar?");
});

test("reply com destinatário inválido → 400 sem chamar Meta", async () => {
  const store = new FakeStore();
  let metaCalled = false;
  const res = await handleRequest(
    new Request("https://x.supabase.co/functions/v1/whatsapp-bridge/reply", {
      method: "POST",
      headers: { authorization: `Bearer ${env.BRIDGE_API_KEY}` },
      body: JSON.stringify({ to: "abc", text: "Olá!" }),
    }),
    env,
    {
      store,
      fetchImpl: async () => {
        metaCalled = true;
        return new Response("", { status: 200 });
      },
    },
  );
  assertEquals(res.status, 400);
  assertEquals(metaCalled, false);
});

test("reply com erro da Meta (500) → 502", async () => {
  const store = new FakeStore();
  const res = await handleRequest(
    new Request("https://x.supabase.co/functions/v1/whatsapp-bridge/reply", {
      method: "POST",
      headers: { authorization: `Bearer ${env.BRIDGE_API_KEY}` },
      body: JSON.stringify({ to: "5511999998888", text: "Olá!" }),
    }),
    env,
    {
      store,
      fetchImpl: async () => new Response("boom", { status: 500 }),
    },
  );
  assertEquals(res.status, 502);
});

test("reply com rate limit da Meta (429) → 502 rate_limited", async () => {
  const store = new FakeStore();
  const res = await handleRequest(
    new Request("https://x.supabase.co/functions/v1/whatsapp-bridge/reply", {
      method: "POST",
      headers: { authorization: `Bearer ${env.BRIDGE_API_KEY}` },
      body: JSON.stringify({ to: "5511999998888", text: "Olá!" }),
    }),
    env,
    {
      store,
      fetchImpl: async () => new Response("too many", { status: 429 }),
    },
  );
  assertEquals(res.status, 502);
  const body = await res.json();
  assertEquals(body.error.code, "rate_limited");
});

test("reply com token inválido (401) → 502 invalid_token", async () => {
  const store = new FakeStore();
  const res = await handleRequest(
    new Request("https://x.supabase.co/functions/v1/whatsapp-bridge/reply", {
      method: "POST",
      headers: { authorization: `Bearer ${env.BRIDGE_API_KEY}` },
      body: JSON.stringify({ to: "5511999998888", text: "Olá!" }),
    }),
    env,
    {
      store,
      fetchImpl: async () => new Response("invalid token", { status: 401 }),
    },
  );
  assertEquals(res.status, 502);
  const body = await res.json();
  assertEquals(body.error.code, "invalid_token");
});

test("reply com upstream timeout → 502 provider_unavailable", async () => {
  const store = new FakeStore();
  const res = await handleRequest(
    new Request("https://x.supabase.co/functions/v1/whatsapp-bridge/reply", {
      method: "POST",
      headers: { authorization: `Bearer ${env.BRIDGE_API_KEY}` },
      body: JSON.stringify({ to: "5511999998888", text: "Olá!" }),
    }),
    env,
    {
      store,
      fetchImpl: async () => {
        throw new Error("network timeout");
      },
    },
  );
  assertEquals(res.status, 502);
});

test("processed válido → 200 e marca as mensagens", async () => {
  const store = new FakeStore();
  await handleRequest(signedPost(textMessageBody, store), env, { store });
  const messageId = store.messages[0].id;

  const res = await handleRequest(
    new Request("https://x.supabase.co/functions/v1/whatsapp-bridge/processed", {
      method: "POST",
      headers: { authorization: `Bearer ${env.BRIDGE_API_KEY}` },
      body: JSON.stringify({ messageIds: [messageId] }),
    }),
    env,
    { store },
  );
  assertEquals(res.status, 200);
  assertEquals(store.messages[0].status, "processed");
});

test("processed sem messageIds → 400", async () => {
  const store = new FakeStore();
  const res = await handleRequest(
    new Request("https://x.supabase.co/functions/v1/whatsapp-bridge/processed", {
      method: "POST",
      headers: { authorization: `Bearer ${env.BRIDGE_API_KEY}` },
      body: JSON.stringify({}),
    }),
    env,
    { store },
  );
  assertEquals(res.status, 400);
});

test("nenhum secret vaza em respostas de erro", async () => {
  const store = new FakeStore();
  const res = await handleRequest(
    new Request("https://x.supabase.co/functions/v1/whatsapp-bridge", {
      method: "POST",
      headers: { "X-Hub-Signature-256": "sha256=" + "0".repeat(64) },
      body: textMessageBody,
    }),
    env,
    { store },
  );
  const text = await res.text();
  assertEquals(text.includes("app-secret-test"), false);
  assertEquals(text.includes("EAATestToken"), false);
  assertEquals(text.includes("verify-token-test"), false);
  assertEquals(text.includes("bridge-key-test"), false);
});

test("CORS: origem fora da allowlist → 403", async () => {
  const store = new FakeStore();
  const res = await handleRequest(
    new Request("https://x.supabase.co/functions/v1/whatsapp-bridge", {
      method: "POST",
      headers: {
        origin: "https://evil.example.com",
        "X-Hub-Signature-256": `sha256=${hmacSha256Hex(env.WHATSAPP_APP_SECRET ?? "", textMessageBody)}`,
      },
      body: textMessageBody,
    }),
    { ...env, WHATSAPP_CORS_ORIGINS: "https://app.eventpro.com.br" },
    { store },
  );
  assertEquals(res.status, 403);
});

// ---------------------------------------------------------------- runner
// Runs only when this file is the entry point (Node or `deno run`). Under
// `deno test` the `Deno.test` registrations above drive the suite instead.

if (isMain) {
  let failed = 0;
  for (const t of registeredTests) {
    try {
      await t.fn();
      console.log(`ok - ${t.name}`);
    } catch (error) {
      failed++;
      console.error(`not ok - ${t.name}`);
      console.error(String(error));
    }
  }
  console.log(
    `${registeredTests.length - failed}/${registeredTests.length} passed`,
  );
  if (failed > 0) {
    console.error(`${failed} test(s) failed`);
    process.exitCode = 1;
  }
}
