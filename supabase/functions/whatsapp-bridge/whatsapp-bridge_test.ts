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
  createSupabaseStore,
  extractConfirmedWamid,
  handleRequest,
  hmacSha256Hex,
  parseWebhook,
  type WhatsappBridgeEnv,
  type WhatsappContactSync,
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

// Read through `globalThis` on purpose: this file is dual-runtime, and a bare
// `process` reference makes `deno check` fail with TS2580, which would hide real
// type errors behind a known one.
const nodeProcess = (globalThis as {
  process?: { argv?: string[]; exitCode?: number };
}).process;

const isMain =
  typeof (import.meta as { main?: boolean }).main === "boolean"
    ? (import.meta as { main?: boolean }).main
    : nodeProcess?.argv?.[1]?.endsWith("whatsapp-bridge_test.ts") ?? false;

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
  /** Coexistence address-book mirror, keyed by normalized phone number. */
  contacts = new Map<string, { fullName: string | null; firstName: string | null }>();
  /** Set to make `syncContact` reject, to prove the webhook survives it. */
  failContactSync = false;

  // Searches BOTH sides of the relay, like the real store does: a single
  // `whatsapp_messages` table with `direction` as a column, so an echo can
  // never be re-inserted just because it lives in the outbound list here.
  async findMessageByWamid(wamid: string) {
    return this.messages.find((m) => m.wamid === wamid) ??
      this.outbound.find((m) => m.wamid === wamid) ??
      null;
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

  async syncContact(change: WhatsappContactSync) {
    if (this.failContactSync) {
      throw new Error("contacts table unavailable");
    }
    if (change.action === "remove") {
      this.contacts.delete(change.phoneNumber);
      return;
    }
    this.contacts.set(change.phoneNumber, {
      fullName: change.fullName,
      firstName: change.firstName,
    });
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

// ------------------------------------------------- Coexistence payload fixtures
//
// Shapes transcribed from Meta's official reference for "onboarding business
// app users": history (approved / declined), smb_app_state_sync and
// smb_message_echoes. The business number below is the OPPER PRO number, and it
// appears as `from` in the echo/history payloads — which is exactly why those
// payloads must NOT be classified as inbound customer messages.

const businessNumber = "556792572033";

function historyBody(options: { shared: boolean }): string {
  return JSON.stringify({
    object: "whatsapp_business_account",
    entry: [
      {
        id: "waba-1",
        changes: [
          {
            field: "history",
            value: {
              messaging_product: "whatsapp",
              metadata: {
                display_phone_number: businessNumber,
                phone_number_id: "123456789",
              },
              history: options.shared
                ? [
                  {
                    metadata: { phase: 0, chunk_order: 1, progress: 100 },
                    threads: [
                      {
                        id: "5511999998888",
                        messages: [
                          {
                            from: "5511999998888",
                            id: "wamid.HIST.IN",
                            timestamp: "1724700000",
                            type: "text",
                            text: { body: "Oi, tudo bem?" },
                            history_context: { status: "DELIVERED" },
                          },
                          {
                            from: businessNumber,
                            to: "5511999998888",
                            id: "wamid.HIST.OUT",
                            timestamp: "1724700060",
                            type: "text",
                            text: { body: "Tudo sim!" },
                            history_context: { status: "READ" },
                          },
                          {
                            // No `to`: Meta's own distinction between "we sent
                            // it" (business number as `from`) and "they sent it".
                            from: businessNumber,
                            id: "wamid.HIST.OUT.NOTO",
                            timestamp: "1724700120",
                            type: "text",
                            text: { body: "Sem destinatario explicito" },
                          },
                        ],
                      },
                    ],
                  },
                ]
                : [],
            },
          },
        ],
      },
    ],
  });
}

function echoBody(wamid = "wamid.ECHO.1"): string {
  return JSON.stringify({
    object: "whatsapp_business_account",
    entry: [
      {
        id: "waba-1",
        changes: [
          {
            field: "smb_message_echoes",
            value: {
              messaging_product: "whatsapp",
              metadata: {
                display_phone_number: businessNumber,
                phone_number_id: "123456789",
              },
              message_echoes: [
                {
                  from: businessNumber,
                  to: "5511999998888",
                  id: wamid,
                  timestamp: "1724800000",
                  type: "text",
                  text: { body: "Respondi pelo celular" },
                },
              ],
            },
          },
        ],
      },
    ],
  });
}

function contactsBody(action: "add" | "remove"): string {
  return JSON.stringify({
    object: "whatsapp_business_account",
    entry: [
      {
        id: "waba-1",
        changes: [
          {
            field: "smb_app_state_sync",
            value: {
              messaging_product: "whatsapp",
              metadata: {
                display_phone_number: businessNumber,
                phone_number_id: "123456789",
              },
              state_sync: [
                {
                  type: "contact",
                  contact: action === "add"
                    ? {
                      full_name: "Pablo Morales",
                      first_name: "Pablo",
                      phone_number: "5511988887777",
                    }
                    : { phone_number: "5511988887777" },
                  action,
                  metadata: { timestamp: "1738346006" },
                },
              ],
            },
          },
        ],
      },
    ],
  });
}

function accountUpdateBody(event = "PARTNER_REMOVED"): string {
  return JSON.stringify({
    object: "whatsapp_business_account",
    entry: [
      {
        id: "waba-1",
        time: 1739212624,
        changes: [
          {
            field: "account_update",
            value: { phone_number: businessNumber, event },
          },
        ],
      },
    ],
  });
}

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

function inboxRequest(
  apiKey: string | null | undefined = env.BRIDGE_API_KEY,
): Request {
  return new Request("https://x.supabase.co/functions/v1/whatsapp-bridge/inbox", {
    method: "GET",
    headers: apiKey == null ? {} : { authorization: `Bearer ${apiKey}` },
  });
}

/** A well-formed authenticated `/reply` call; tests vary only the Meta answer. */
function replyRequest(
  body: Record<string, unknown> = { to: "5511999998888", text: "Olá!" },
): Request {
  return new Request("https://x.supabase.co/functions/v1/whatsapp-bridge/reply", {
    method: "POST",
    headers: { authorization: `Bearer ${env.BRIDGE_API_KEY}` },
    body: JSON.stringify(body),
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
  const body = await res.json();
  assertEquals(body.sent, true);
  assertEquals(body.wamid, "wamid.out");
  assertEquals(store.outbound.length, 1);
  assertEquals(store.outbound[0].direction, "outbound");
  assertEquals(store.outbound[0].status, "sent");
  // The REAL Meta id is stored, not a local placeholder: it is what lets a
  // status webhook match this row later.
  assertEquals(store.outbound[0].wamid, "wamid.out");
  assertEquals(store.outbound[0].content, "Olá! Como posso ajudar?");
});

// A 2xx from Meta is not proof of sending. These pin the honest failure: the
// message is never recorded as `sent` and the caller is never told `sent: true`
// unless Meta returned a usable `wamid`.

test("reply: Meta responde 200 sem wamid → NÃO marca como enviado", async () => {
  const store = new FakeStore();
  const res = await handleRequest(
    replyRequest(),
    env,
    {
      store,
      fetchImpl: async () =>
        new Response(
          JSON.stringify({
            messaging_product: "whatsapp",
            contacts: [{ input: "5511999998888", wa_id: "5511999998888" }],
          }),
          { status: 200 },
        ),
    },
  );
  assertEquals(res.status, 200);
  const body = await res.json();
  assertEquals(body.sent, false);
  assertEquals(body.ok, false);
  assertEquals(body.error.code, "unconfirmed");

  // Recorded as a FAILED attempt, with a local reference (never a fake wamid).
  assertEquals(store.outbound.length, 1);
  assertEquals(store.outbound[0].status, "failed");
  assertEquals(store.outbound[0].wamid.startsWith("wamid."), false);
});

test("reply: corpo não-JSON da Meta → unconfirmed, não enviado", async () => {
  const store = new FakeStore();
  const res = await handleRequest(
    replyRequest(),
    env,
    {
      store,
      fetchImpl: async () =>
        new Response("<html>gateway</html>", { status: 200 }),
    },
  );
  assertEquals((await res.json()).error.code, "unconfirmed");
  assertEquals(store.outbound[0].status, "failed");
});

test("reply: respostas inutilizáveis da Meta → unconfirmed", async () => {
  const unusable = [
    "{}",
    JSON.stringify({ messages: [] }),
    JSON.stringify({ messages: [{}] }),
    JSON.stringify({ messages: [{ id: "" }] }),
    JSON.stringify({ messages: [{ id: "   " }] }),
    JSON.stringify({ messages: [{ id: 123 }] }),
    JSON.stringify({ messages: [{ id: "out-123" }] }),
    JSON.stringify({ messages: "wamid.x" }),
    JSON.stringify({ messages: [{ id: "wamid." + "a".repeat(600) }] }),
  ];

  for (const payload of unusable) {
    const store = new FakeStore();
    const res = await handleRequest(
      replyRequest(),
      env,
      {
        store,
        fetchImpl: async () => new Response(payload, { status: 200 }),
      },
    );
    const body = await res.json();
    assertEquals(body.sent, false);
    assertEquals(body.error.code, "unconfirmed");
    assertEquals(store.outbound[0].status, "failed");
  }
});

test("reply: erro HTTP da Meta nunca registra envio como enviado", async () => {
  for (const status of [400, 401, 429, 500, 503]) {
    const store = new FakeStore();
    const res = await handleRequest(
      replyRequest(),
      env,
      {
        store,
        // O corpo é lido pela ponte; o status decide a resposta.
        fetchImpl: async () =>
          new Response(JSON.stringify({ error: { code: 190 } }), { status }),
      },
    );
    assertEquals(res.status, 502);
    assertEquals((await res.json()).sent, undefined);
    // A tentativa É registrada (um envio rejeitado deixa rastro auditável),
    // mas nunca como `sent`: `failed` é o único valor honesto aqui.
    assertEquals(store.outbound.length, 1);
    assertEquals(store.outbound[0].status, "failed");
  }
});

test("extractConfirmedWamid: contrato exato", () => {
  // Confirmado.
  assertEquals(
    extractConfirmedWamid(JSON.stringify({ messages: [{ id: "wamid.ABC123" }] })),
    "wamid.ABC123",
  );
  assertEquals(
    extractConfirmedWamid(JSON.stringify({ messages: [{ id: " wamid.A " }] })),
    "wamid.A",
  );
  // Não confirmado — cada forma degenerada.
  for (const raw of [
    "",
    "not json",
    "null",
    "[]",
    JSON.stringify({}),
    JSON.stringify({ messages: null }),
    JSON.stringify({ messages: [] }),
    JSON.stringify({ messages: [null] }),
    JSON.stringify({ messages: [{}] }),
    JSON.stringify({ messages: [{ id: null }] }),
    JSON.stringify({ messages: [{ id: "" }] }),
    JSON.stringify({ messages: [{ id: "wamid.A B" }] }),
    JSON.stringify({ messages: [{ id: "ABC123" }] }),
  ]) {
    assertEquals(extractConfirmedWamid(raw), null);
  }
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
  // The attempt is recorded even when the connection never completed, so an
  // unreachable upstream still leaves a trail the app can inspect.
  assertEquals(store.outbound.length, 1);
  assertEquals(store.outbound[0].status, "failed");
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

// A relay inbox lives in Supabase: without the store the function is deployed
// but inert. These tests pin the deterministic 503 the app maps to
// `notConfigured` — the previous behaviour was an untyped TypeError surfacing as
// an opaque 500, and nothing covered this case.

test("webhook POST sem store → 503 not_configured", async () => {
  const res = await handleRequest(
    signedPost(textMessageBody, new FakeStore()),
    env,
    {},
  );
  assertEquals(res.status, 503);
  assertEquals((await res.json()).error.code, "not_configured");
});

test("inbox sem store → 503 not_configured", async () => {
  const res = await handleRequest(inboxRequest(), env, {});
  assertEquals(res.status, 503);
  assertEquals((await res.json()).error.code, "not_configured");
});

test("reply sem store → 503 not_configured", async () => {
  const res = await handleRequest(
    new Request("https://x.supabase.co/functions/v1/whatsapp-bridge/reply", {
      method: "POST",
      headers: { authorization: `Bearer ${env.BRIDGE_API_KEY}` },
      body: JSON.stringify({ to: "5511999999999", text: "oi" }),
    }),
    env,
    {},
  );
  assertEquals(res.status, 503);
  assertEquals((await res.json()).error.code, "not_configured");
});

test("processed sem store → 503 not_configured", async () => {
  const res = await handleRequest(
    new Request("https://x.supabase.co/functions/v1/whatsapp-bridge/processed", {
      method: "POST",
      headers: { authorization: `Bearer ${env.BRIDGE_API_KEY}` },
      body: JSON.stringify({ messageIds: ["x"] }),
    }),
    env,
    {},
  );
  assertEquals(res.status, 503);
  assertEquals((await res.json()).error.code, "not_configured");
});

test("verificação do webhook não exige store → 200", async () => {
  // Meta's verification handshake touches no persistence, so it must keep
  // working on a backend deployed without Supabase credentials.
  const res = await handleRequest(
    new Request(
      "https://x.supabase.co/functions/v1/whatsapp-bridge?hub.mode=subscribe&hub.verify_token=verify-token-test&hub.challenge=CHALLENGE_OK",
    ),
    env,
    {},
  );
  assertEquals(res.status, 200);
  assertEquals(await res.text(), "CHALLENGE_OK");
});

// ------------------------------------------------------------ coexistence
//
// These pin the single safety invariant that makes Coexistence safe to turn on:
// ONLY the `messages` field may produce a reply-eligible (`pending`) row. Echo
// and history payloads carry the BUSINESS number as `from`, so a naive parser
// would make the app answer its own owner — and, once a number is live, send
// real messages to real customers in a loop.

test("smb_message_echoes → outbound, nunca pendente, idempotente", async () => {
  const store = new FakeStore();
  const first = await handleRequest(signedPost(echoBody(), store), env, {
    store,
  });
  assertEquals(first.status, 200);
  assertEquals((await first.json()).echoes, 1);

  // Recorded as an OUTBOUND send, addressed to the customer in `to` — never to
  // the business number in `from`.
  assertEquals(store.outbound.length, 1);
  assertEquals(store.outbound[0].direction, "outbound");
  assertEquals(store.outbound[0].status, "sent");
  assertEquals(store.outbound[0].wamid, "wamid.ECHO.1");
  assertEquals(store.outbound[0].content, "Respondi pelo celular");
  assertEquals(store.conversations.has("5511999998888"), true);
  assertEquals(store.conversations.has(businessNumber), false);

  // The inbox is untouched: nothing here may be answered automatically.
  const inbox = await handleRequest(inboxRequest(), env, { store });
  assertEquals((await inbox.json()).count, 0);

  // Redelivery must not duplicate the echo.
  const second = await handleRequest(signedPost(echoBody(), store), env, {
    store,
  });
  assertEquals((await second.json()).echoes, 0);
  assertEquals(store.outbound.length, 1);
});

test("history compartilhado → terminal, nunca pendente (não é respondido)", async () => {
  const store = new FakeStore();
  const res = await handleRequest(
    signedPost(historyBody({ shared: true }), store),
    env,
    { store },
  );
  assertEquals(res.status, 200);
  assertEquals((await res.json()).history, 3);

  const inboundHistory = store.messages[0];
  assertEquals(inboundHistory.wamid, "wamid.HIST.IN");
  assertEquals(inboundHistory.direction, "inbound");
  assertEquals(inboundHistory.status, "processed");
  assertEquals(inboundHistory.content, "Oi, tudo bem?");

  // Both outbound flavours land in the outbound trail: the one with `to` and the
  // one signalled only by the business number in `from`.
  const outboundWamids = store.outbound.map((m) => m.wamid).sort();
  assertEquals(outboundWamids, ["wamid.HIST.OUT", "wamid.HIST.OUT.NOTO"]);
  assertEquals(store.outbound[0].status, "sent");
  assertEquals(store.outbound[0].from, null);

  // The whole point: 180-day-old history is not a reply backlog.
  const inbox = await handleRequest(inboxRequest(), env, { store });
  assertEquals((await inbox.json()).count, 0);
});

test("history compartilhado: redelivery do chunk inteiro não duplica", async () => {
  const store = new FakeStore();
  const body = historyBody({ shared: true });
  await handleRequest(signedPost(body, store), env, { store });
  const again = await handleRequest(signedPost(body, store), env, { store });
  assertEquals((await again.json()).history, 0);
  assertEquals(store.messages.length, 1);
  assertEquals(store.outbound.length, 2);
});

test("history declinado → 200 e nada é persistido", async () => {
  const store = new FakeStore();
  const res = await handleRequest(
    signedPost(historyBody({ shared: false }), store),
    env,
    { store },
  );
  assertEquals(res.status, 200);
  assertEquals((await res.json()).history, 0);
  assertEquals(store.inserts, 0);
  assertEquals(store.outbound.length, 0);
});

test("smb_app_state_sync: add cria o contato e remove apaga", async () => {
  const store = new FakeStore();

  const added = await handleRequest(
    signedPost(contactsBody("add"), store),
    env,
    { store },
  );
  assertEquals(added.status, 200);
  assertEquals((await added.json()).contacts, 1);
  assertEquals(store.contacts.get("5511988887777"), {
    fullName: "Pablo Morales",
    firstName: "Pablo",
  });

  const removed = await handleRequest(
    signedPost(contactsBody("remove"), store),
    env,
    { store },
  );
  assertEquals((await removed.json()).contacts, 1);
  assertEquals(store.contacts.has("5511988887777"), false);
});

test("falha na sincronização de contatos NÃO derruba o webhook", async () => {
  // A contact may arrive before the `whatsapp_contacts` migration is applied in
  // a fresh environment. Losing a customer message because of that would be an
  // unacceptable coupling, so the contact leg is deliberately non-fatal.
  const store = new FakeStore();
  store.failContactSync = true;

  const res = await handleRequest(signedPost(contactsBody("add"), store), env, {
    store,
  });
  assertEquals(res.status, 200);
  assertEquals((await res.json()).contacts, 0);
});

test("account_update (PARTNER_REMOVED) → 200, sem persistir mensagem", async () => {
  const store = new FakeStore();
  const res = await handleRequest(
    signedPost(accountUpdateBody(), store),
    env,
    { store },
  );
  assertEquals(res.status, 200);
  const body = await res.json();
  assertEquals(body.accountEvents, 1);
  assertEquals(body.accepted, 0);
  assertEquals(store.inserts, 0);
  assertEquals(store.outbound.length, 0);
});

test("payload misto → só o campo messages fica pendente", async () => {
  const store = new FakeStore();
  const mixed = JSON.stringify({
    object: "whatsapp_business_account",
    entry: [
      {
        id: "waba-1",
        changes: [
          JSON.parse(echoBody()).entry[0].changes[0],
          JSON.parse(historyBody({ shared: true })).entry[0].changes[0],
          JSON.parse(contactsBody("add")).entry[0].changes[0],
          JSON.parse(accountUpdateBody()).entry[0].changes[0],
          JSON.parse(textMessageBody).entry[0].changes[0],
        ],
      },
    ],
  });

  const res = await handleRequest(signedPost(mixed, store), env, { store });
  assertEquals(res.status, 200);
  const body = await res.json();
  assertEquals(body.accepted, 1);
  assertEquals(body.echoes, 1);
  assertEquals(body.history, 3);
  assertEquals(body.contacts, 1);
  assertEquals(body.accountEvents, 1);

  // Exactly one reply-eligible row, and it is the genuine new customer message.
  const inbox = await handleRequest(inboxRequest(), env, { store });
  const page = await inbox.json();
  assertEquals(page.count, 1);
  assertEquals(page.messages[0].wamid, "wamid.HBgTEST");
});

test("parseWebhook classifica por forma do value, sem depender de change.field", () => {
  // Rótulos de `field` são descartados de propósito: a classificação usa as
  // chaves de `value`, então um rename do rótulo pela Meta não quebra o parser.
  const parsed = parseWebhook({
    object: "whatsapp_business_account",
    entry: [
      {
        id: "waba-1",
        changes: [
          { value: JSON.parse(echoBody()).entry[0].changes[0].value },
          { value: JSON.parse(contactsBody("add")).entry[0].changes[0].value },
          { field: "account_update", value: { phone_number: "5567", event: "X" } },
        ],
      },
    ],
  });
  assertEquals(parsed.echoes.length, 1);
  assertEquals(parsed.contacts.length, 1);
  assertEquals(parsed.accountEvents.length, 1);
  assertEquals(parsed.messages.length, 0);
  assertEquals(parsed.history.length, 0);
});

test("parseWebhook: objeto estranho ou não-WABA não inventa eventos", () => {
  assertEquals(parseWebhook(null).messages.length, 0);
  assertEquals(parseWebhook("texto").echoes.length, 0);
  assertEquals(parseWebhook({ object: "page", entry: [{}] }).contacts.length, 0);
  assertEquals(
    parseWebhook({ object: "whatsapp_business_account", entry: "x" })
      .accountEvents.length,
    0,
  );
});

// ------------------------------------------------- Supabase store (L3 adapter)
// The idempotency fix lives in `createSupabaseStore`, which the fake-store tests
// above never exercise. These pin the adapter contract directly, using an
// injected `fetch` that speaks PostgREST.

const STORE_ENV: WhatsappBridgeEnv = {
  SUPABASE_URL: "https://x.supabase.co",
  SUPABASE_SERVICE_ROLE_KEY: "service-role-key",
};

function storeMessageRecord(wamid: string): WhatsappMessageRecord {
  return {
    id: `id-${wamid}`,
    conversationId: "c1",
    wamid,
    direction: "inbound",
    messageType: "text",
    content: "oi",
    from: "5511999998888",
    timestamp: 1,
    status: "pending",
    processedAt: null,
    createdAt: 1,
  };
}

test("store: INSERT de mensagem pede resolution=ignore-duplicates", async () => {
  const prefers: Array<string | null> = [];
  const store = createSupabaseStore(STORE_ENV, (_input, init) => {
    prefers.push(new Headers(init?.headers).get("prefer"));
    // PostgREST answers 201 with an EMPTY array when the conflict is ignored.
    return Promise.resolve(new Response("[]", { status: 201 }));
  });

  // Both message inserts must carry it: inbound (webhook) and outbound (reply).
  await store.insertMessage(storeMessageRecord("wamid.STORE.IN"));
  await store.insertOutbound(storeMessageRecord("wamid.STORE.OUT"));

  assertEquals(prefers.length, 2);
  assertEquals(
    prefers[0],
    "return=representation,resolution=ignore-duplicates",
  );
  assertEquals(
    prefers[1],
    "return=representation,resolution=ignore-duplicates",
  );
});

test("store: INSERT ignorado por conflito NÃO lança (evita 500)", async () => {
  // Before the fix this was a 409, `request` threw, and the webhook answered
  // 500 — making Meta retry a delivery that was already persisted.
  const store = createSupabaseStore(STORE_ENV, () =>
    Promise.resolve(new Response("[]", { status: 201 })));

  let threw = false;
  try {
    await store.insertMessage(storeMessageRecord("wamid.STORE.IGNORED"));
  } catch {
    threw = true;
  }
  assertEquals(threw, false);
});

test("store: corrida na criação de conversa devolve o id do vencedor", async () => {
  let lookups = 0;
  const store = createSupabaseStore(STORE_ENV, (_input, init) => {
    const method = (init?.method ?? "GET").toUpperCase();
    if (method === "GET") {
      lookups++;
      // 1ª leitura: a conversa não existe. 2ª (re-leitura após o conflito): a
      // linha que o vencedor da corrida gravou.
      const rows = lookups === 1 ? [] : [{ id: "winner-id" }];
      return Promise.resolve(Response.json(rows));
    }
    return Promise.resolve(new Response("[]", { status: 201 }));
  });

  assertEquals(
    await store.createConversationIfMissing("5511999998888"),
    "winner-id",
  );
  assertEquals(lookups, 2);
});

test("store: falha real de escrita continua lançando (Meta deve reenviar)", async () => {
  // The guard on the design decision: only UNIQUE conflicts are absorbed. A
  // genuine failure must still throw so the caller answers 5xx and the inbound
  // customer message is retried rather than silently dropped.
  const store = createSupabaseStore(STORE_ENV, () =>
    Promise.resolve(new Response("upstream down", { status: 503 })));

  let threw = false;
  try {
    await store.insertMessage(storeMessageRecord("wamid.STORE.FAIL"));
  } catch {
    threw = true;
  }
  assertEquals(threw, true);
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
    if (nodeProcess) nodeProcess.exitCode = 1;
  }
}
