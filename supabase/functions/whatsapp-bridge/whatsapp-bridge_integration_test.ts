// D1 — Integration test for `whatsapp-bridge` over a REAL HTTP socket.
//
// Why this file exists on top of `whatsapp-bridge_test.ts`: the unit suite calls
// `handleRequest` in-process, so it never proves the function behaves correctly
// when something is actually listening — header parsing, method routing and the
// webhook signature all depend on a real request object arriving over the wire.
// This one binds the bridge itself with `Deno.serve` on an ephemeral port and
// drives it with real `fetch` calls.
//
// Isolation contract (this is a local test, never a homologation):
//   * the store is an IN-MEMORY fake — no Supabase client is ever constructed;
//   * `ISOLATED_ENV` deliberately carries NO `SUPABASE_URL` and NO
//     `SUPABASE_SERVICE_ROLE_KEY`, so the production store is unreachable; a
//     dedicated test asserts `createSupabaseStore` refuses that env;
//   * every credential is a fake `*-isolated` value — none of them is real, and
//     none of them matches a deployed secret;
//   * outbound sends are redirected to a LOCAL mock that records what it got.
//     `fetchImpl` asserts the bridge targeted the real Graph API host before
//     rewriting it, so the mock can never be confused with a real call to Meta,
//     and no message can leave the machine.
//
//   deno test --allow-env --allow-net supabase/functions/whatsapp-bridge/whatsapp-bridge_integration_test.ts

import { assert, assertEquals } from "jsr:@std/assert";
import {
  createSupabaseStore,
  handleRequest,
  hmacSha256Hex,
  type WhatsappBridgeEnv,
  type WhatsappContactSync,
  type WhatsappMessageRecord,
  type WhatsappStore,
} from "./index.ts";

// --------------------------------------------------------------- test fixtures

/**
 * Credentials used ONLY here. The absence of `SUPABASE_*` is the point: the
 * bridge falls back to whatever store is injected, and the production store
 * cannot even be constructed from this env (asserted below).
 */
const ISOLATED_ENV: WhatsappBridgeEnv = {
  WHATSAPP_VERIFY_TOKEN: "isolated-verify-token",
  WHATSAPP_APP_SECRET: "isolated-app-secret",
  WHATSAPP_ACCESS_TOKEN: "isolated-access-token",
  WHATSAPP_PHONE_NUMBER_ID: "999000111",
  BRIDGE_API_KEY: "isolated-bridge-key",
};

const VERIFY_TOKEN = ISOLATED_ENV.WHATSAPP_VERIFY_TOKEN!;
const APP_SECRET = ISOLATED_ENV.WHATSAPP_APP_SECRET!;
const BRIDGE_KEY = ISOLATED_ENV.BRIDGE_API_KEY!;

/** In-memory store. Every write lands here and nowhere else. */
class InMemoryStore implements WhatsappStore {
  readonly inbound: WhatsappMessageRecord[] = [];
  readonly outbound: WhatsappMessageRecord[] = [];
  readonly conversations = new Map<string, string>();
  readonly contacts = new Map<string, string | null>();
  writes = 0;

  findMessageByWamid(wamid: string): Promise<WhatsappMessageRecord | null> {
    return Promise.resolve(
      this.inbound.find((m) => m.wamid === wamid) ??
        this.outbound.find((m) => m.wamid === wamid) ??
        null,
    );
  }

  createConversationIfMissing(contact: string): Promise<string> {
    const existing = this.conversations.get(contact);
    if (existing) return Promise.resolve(existing);
    const id = `conv-${this.conversations.size + 1}`;
    this.conversations.set(contact, id);
    return Promise.resolve(id);
  }

  insertMessage(record: WhatsappMessageRecord): Promise<void> {
    this.writes++;
    this.inbound.push(record);
    return Promise.resolve();
  }

  listPendingMessages(limit: number): Promise<WhatsappMessageRecord[]> {
    return Promise.resolve(
      this.inbound
        .filter((m) => m.direction === "inbound" && m.status === "pending")
        .slice(0, limit),
    );
  }

  markProcessed(messageIds: string[]): Promise<void> {
    for (const id of messageIds) {
      const message = this.inbound.find((m) => m.id === id);
      if (message) message.status = "processed";
    }
    return Promise.resolve();
  }

  insertOutbound(record: WhatsappMessageRecord): Promise<void> {
    this.writes++;
    this.outbound.push(record);
    return Promise.resolve();
  }

  syncContact(change: WhatsappContactSync): Promise<void> {
    this.writes++;
    if (change.action === "remove") {
      this.contacts.delete(change.phoneNumber);
      return Promise.resolve();
    }
    this.contacts.set(change.phoneNumber, change.fullName);
    return Promise.resolve();
  }
}

/**
 * Models the two halves of the concurrency contract the relay depends on, so a
 * race can be driven deterministically instead of hoping the scheduler
 * cooperates:
 *
 *  * `forceMisses` makes the first two `findMessageByWamid` lookups report
 *    "unknown", which is exactly what happens when two deliveries both pass the
 *    fast path before either INSERT lands;
 *  * `insertMessage` treats a repeated `wamid` as a no-op, which is what the
 *    real PostgREST adapter now does via `resolution=ignore-duplicates`.
 *
 * Together they pin the failure this guards against: before the fix the losing
 * INSERT raised (409 → HTTP 500), so Meta retried a delivery already stored.
 */
class RacingWamidStore extends InMemoryStore {
  /** How many INSERTs were absorbed as duplicates instead of raising. */
  duplicateInsertsAbsorbed = 0;
  private forceMisses = 2;

  override findMessageByWamid(
    wamid: string,
  ): Promise<WhatsappMessageRecord | null> {
    if (this.forceMisses > 0) {
      this.forceMisses--;
      return Promise.resolve(null);
    }
    return super.findMessageByWamid(wamid);
  }

  override insertMessage(record: WhatsappMessageRecord): Promise<void> {
    if (this.inbound.some((m) => m.wamid === record.wamid)) {
      this.duplicateInsertsAbsorbed++;
      return Promise.resolve();
    }
    return super.insertMessage(record);
  }
}

interface CapturedCall {
  url: string;
  authorization: string | null;
  body: Record<string, unknown>;
}

interface Harness {
  baseUrl: string;
  store: InMemoryStore;
  /** URLs the bridge INTENDED to call (always the real Graph API host). */
  intendedUrls: string[];
  /** What the local mock actually received. */
  metaCalls: CapturedCall[];
  stop: () => Promise<void>;
}

/**
 * Starts the local Meta mock plus the bridge itself, both on ephemeral ports.
 * The bridge's `fetchImpl` proves the target host before redirecting, so a test
 * can assert "the bridge aimed at Meta" while nothing leaves the machine.
 *
 * [metaRespond] lets a test make the mock reject, which is how the bridge's
 * error mapping and its "no secret in the error body" promise get exercised on
 * the real outbound path rather than on a mocked `fetchImpl`.
 */
async function startHarness(
  metaRespond?: (body: Record<string, unknown>) => Response,
  store: InMemoryStore = new InMemoryStore(),
): Promise<Harness> {
  const metaCalls: CapturedCall[] = [];
  const meta = Deno.serve(
    { hostname: "127.0.0.1", port: 0, onListen: () => {} },
    async (req) => {
      const body = (await req.json().catch(() => ({}))) as Record<
        string,
        unknown
      >;
      metaCalls.push({
        url: req.url,
        authorization: req.headers.get("authorization"),
        body,
      });
      if (metaRespond) return metaRespond(body);
      return Response.json({
        messaging_product: "whatsapp",
        contacts: [{ input: body["to"], wa_id: body["to"] }],
        messages: [{ id: "wamid.LOCAL_MOCK_OUTBOUND" }],
      });
    },
  );
  const metaPort = (meta.addr as { port: number }).port;

  const intendedUrls: string[] = [];

  const fetchImpl: typeof fetch = (input, init) => {
    const intended = String(input);
    intendedUrls.push(intended);
    // Hard guard: the bridge must always target the real Graph API. If this
    // ever changed, the redirect below would silently send elsewhere and the
    // "no real send" guarantee would become a lie.
    assert(
      intended.startsWith("https://graph.facebook.com/"),
      `bridge targeted an unexpected host: ${intended}`,
    );
    const redirected = intended.replace(
      /^https:\/\/graph\.facebook\.com\/[^/]+/,
      `http://127.0.0.1:${metaPort}`,
    );
    return fetch(redirected, init);
  };

  const bridge = Deno.serve(
    { hostname: "127.0.0.1", port: 0, onListen: () => {} },
    (req) => handleRequest(req, ISOLATED_ENV, { store, fetchImpl }),
  );
  const bridgePort = (bridge.addr as { port: number }).port;

  return {
    baseUrl: `http://127.0.0.1:${bridgePort}`,
    store,
    intendedUrls,
    metaCalls,
    stop: async () => {
      await bridge.shutdown();
      await meta.shutdown();
    },
  };
}

/** Runs `fn` against a fresh harness and always tears the servers down. */
async function withHarness(
  fn: (h: Harness) => Promise<void>,
  metaRespond?: (body: Record<string, unknown>) => Response,
  store?: InMemoryStore,
): Promise<void> {
  const harness = await startHarness(metaRespond, store);
  try {
    await fn(harness);
  } finally {
    await harness.stop();
  }
}

function inboundBody(options: {
  wamid: string;
  from: string;
  text: string;
}): string {
  return JSON.stringify({
    object: "whatsapp_business_account",
    entry: [
      {
        id: "waba-isolated",
        changes: [
          {
            field: "messages",
            value: {
              messaging_product: "whatsapp",
              metadata: {
                phone_number_id: ISOLATED_ENV.WHATSAPP_PHONE_NUMBER_ID,
              },
              contacts: [{ profile: { name: "Cliente Teste" }, wa_id: options.from }],
              messages: [
                {
                  from: options.from,
                  id: options.wamid,
                  timestamp: "1724800000",
                  type: "text",
                  text: { body: options.text },
                },
              ],
            },
          },
        ],
      },
    ],
  });
}

/**
 * A Coexistence echo: the business (our own number) wrote to a customer from the
 * WhatsApp Business app. Note `from` is the BUSINESS number — the reason this
 * must never be routed as an inbound customer message.
 */
function echoBody(options: { wamid: string; businessNumber: string; to: string }): string {
  return JSON.stringify({
    object: "whatsapp_business_account",
    entry: [
      {
        id: "waba-isolated",
        changes: [
          {
            field: "smb_message_echoes",
            value: {
              messaging_product: "whatsapp",
              metadata: {
                display_phone_number: options.businessNumber,
                phone_number_id: ISOLATED_ENV.WHATSAPP_PHONE_NUMBER_ID,
              },
              message_echoes: [
                {
                  from: options.businessNumber,
                  to: options.to,
                  id: options.wamid,
                  timestamp: "1724800000",
                  type: "text",
                  text: { body: "respondi pelo celular" },
                },
              ],
            },
          },
        ],
      },
    ],
  });
}

/** A webhook POST signed exactly the way Meta signs it: HMAC over the raw body. */function signedWebhook(
  body: string,
  secret: string = APP_SECRET,
): { method: string; headers: Record<string, string>; body: string } {
  return {
    method: "POST",
    headers: {
      "content-type": "application/json",
      "x-hub-signature-256": `sha256=${hmacSha256Hex(secret, body)}`,
    },
    body,
  };
}

function authHeaders(): Record<string, string> {
  return {
    "authorization": `Bearer ${BRIDGE_KEY}`,
    "content-type": "application/json",
  };
}

/**
 * Releases a response body for tests that only assert on the status code.
 * Deno's resource sanitizer fails a test whose `fetch` body is never consumed,
 * and the failure message ("Leaks detected") points at the sanitizer rather
 * than at the assertion — which makes a real regression look like a false alarm.
 */
async function discard(res: Response): Promise<void> {
  await res.body?.cancel();
}

// ------------------------------------------------------------ isolation proof

Deno.test("isolamento: o env de teste não pode alcançar o banco de produção", () => {
  // The whole file depends on this. If a SUPABASE_* leaked in, the in-memory
  // store injection could be bypassed and a test could touch a real project.
  const keys = Object.keys(ISOLATED_ENV);
  assertEquals(keys.includes("SUPABASE_URL"), false);
  assertEquals(keys.includes("SUPABASE_SERVICE_ROLE_KEY"), false);

  // And the production store refuses to be built from this env — there is no
  // fallback path that silently reaches Supabase.
  let threw = false;
  try {
    createSupabaseStore(ISOLATED_ENV);
  } catch {
    threw = true;
  }
  assert(threw, "createSupabaseStore deveria recusar um env sem SUPABASE_*");
});

// ------------------------------------------------------------- the full relay

Deno.test("relé completo: verificação → webhook assinado → inbox → reply → processed", async () => {
  await withHarness(async (h) => {
    // 1. Meta's verification handshake, over the wire.
    const verify = await fetch(
      `${h.baseUrl}/?hub.mode=subscribe&hub.verify_token=${VERIFY_TOKEN}&hub.challenge=CHALLENGE_ISOLATED`,
    );
    assertEquals(verify.status, 200);
    assertEquals(await verify.text(), "CHALLENGE_ISOLATED");

    // 2. A genuine OPPER PRO customer would be greeted by name, so use a
    // greeting to exercise the reply builder, not just the plumbing.
    const body = inboundBody({
      wamid: "wamid.ISOLATED.1",
      from: "5511999998888",
      text: "Olá, bom dia!",
    });

    const webhook = await fetch(h.baseUrl, signedWebhook(body));
    assertEquals(webhook.status, 200);
    const webhookJson = await webhook.json();
    assertEquals(webhookJson.accepted, 1);

    // The signature was validated and the message landed in the INJECTED store.
    assertEquals(h.store.inbound.length, 1);
    const stored = h.store.inbound[0];
    assertEquals(stored.wamid, "wamid.ISOLATED.1");
    assertEquals(stored.direction, "inbound");
    assertEquals(stored.status, "pending");
    assertEquals(stored.content, "Olá, bom dia!");

    // 3. The app reads the pending inbox with its bearer.
    const inbox = await fetch(`${h.baseUrl}/inbox?limit=20`, {
      headers: authHeaders(),
    });
    assertEquals(inbox.status, 200);
    const inboxJson = await inbox.json();
    assertEquals(inboxJson.count, 1);
    assertEquals(inboxJson.messages[0].wamid, "wamid.ISOLATED.1");
    assertEquals(inboxJson.messages[0].messageType, "text");

    // 4. The app replies. The bridge aims at the real Graph API; the mock
    // receives the redirect and records it.
    const reply = await fetch(`${h.baseUrl}/reply`, {
      method: "POST",
      headers: authHeaders(),
      body: JSON.stringify({ to: "5511999998888", text: "Olá! Tudo bem?" }),
    });
    assertEquals(reply.status, 200);
    assertEquals((await reply.json()).sent, true);

    assertEquals(h.metaCalls.length, 1);
    const sent = h.metaCalls[0];
    assertEquals(
      h.intendedUrls[0],
      `https://graph.facebook.com/v26.0/${ISOLATED_ENV.WHATSAPP_PHONE_NUMBER_ID}/messages`,
    );
    assertEquals(sent.authorization, `Bearer ${ISOLATED_ENV.WHATSAPP_ACCESS_TOKEN}`);
    assertEquals(sent.body["messaging_product"], "whatsapp");
    assertEquals(sent.body["to"], "5511999998888");
    assertEquals(sent.body["type"], "text");
    assertEquals((sent.body["text"] as Record<string, unknown>)["body"], "Olá! Tudo bem?");

    // The outbound leg was persisted too (the app's trail).
    assertEquals(h.store.outbound.length, 1);
    assertEquals(h.store.outbound[0].direction, "outbound");
    assertEquals(h.store.outbound[0].status, "sent");

    // 5. The app marks it processed; the inbox drains.
    const processed = await fetch(`${h.baseUrl}/processed`, {
      method: "POST",
      headers: authHeaders(),
      body: JSON.stringify({ messageIds: [stored.id] }),
    });
    assertEquals(processed.status, 200);
    await discard(processed);

    const drained = await fetch(`${h.baseUrl}/inbox`, {
      headers: authHeaders(),
    });
    assertEquals((await drained.json()).count, 0);
    assertEquals(h.store.inbound[0].status, "processed");
  });
});

// ----------------------------------------------------------------- rejections

Deno.test("assinatura HMAC inválida → 401 e nada é persistido", async () => {
  await withHarness(async (h) => {
    const body = inboundBody({
      wamid: "wamid.ISOLATED.BAD",
      from: "5511999998888",
      text: "tentativa forjada",
    });

    // Right shape, wrong secret — a forged sender must not get through.
    const res = await fetch(h.baseUrl, signedWebhook(body, "wrong-secret"));
    assertEquals(res.status, 401);
    assertEquals((await res.json()).error.code, "invalid_signature");

    // The critical assertion: a rejected webhook writes NOTHING. A signature
    // check that rejects but still persists would be a silent data leak.
    assertEquals(h.store.inbound.length, 0);
    assertEquals(h.store.writes, 0);
    assertEquals(h.store.conversations.size, 0);
  });
});

Deno.test("corpo adulterado com assinatura válida do original → 401", async () => {
  await withHarness(async (h) => {
    const original = inboundBody({
      wamid: "wamid.ISOLATED.2",
      from: "5511999998888",
      text: "texto original",
    });
    const tampered = inboundBody({
      wamid: "wamid.ISOLATED.2",
      from: "5511999998888",
      text: "texto adulterado",
    });

    // Sign one body, deliver another: HMAC must catch it.
    const res = await fetch(h.baseUrl, {
      method: "POST",
      headers: {
        "content-type": "application/json",
        "x-hub-signature-256": `sha256=${hmacSha256Hex(APP_SECRET, original)}`,
      },
      body: tampered,
    });
    assertEquals(res.status, 401);
    await discard(res);
    assertEquals(h.store.inbound.length, 0);
  });
});

Deno.test("bearer inválido nas rotas do app → 401", async () => {
  await withHarness(async (h) => {
    const inbox = await fetch(`${h.baseUrl}/inbox`, {
      headers: { authorization: "Bearer chave-errada" },
    });
    assertEquals(inbox.status, 401);
    await discard(inbox);

    const reply = await fetch(`${h.baseUrl}/reply`, {
      method: "POST",
      headers: { authorization: "Bearer chave-errada" },
      body: JSON.stringify({ to: "5511999998888", text: "oi" }),
    });
    assertEquals(reply.status, 401);
    await discard(reply);

    // No anonymous call reached the relay.
    assertEquals(h.metaCalls.length, 0);
    assertEquals(h.store.writes, 0);
  });
});

Deno.test("redelivery da Meta (mesmo wamid) → não duplica", async () => {
  await withHarness(async (h) => {
    const body = inboundBody({
      wamid: "wamid.ISOLATED.DUP",
      from: "5511999998888",
      text: "mensagem repetida",
    });

    const first = await fetch(h.baseUrl, signedWebhook(body));
    assertEquals((await first.json()).accepted, 1);

    // Meta redelivers the same event: idempotency must hold.
    const second = await fetch(h.baseUrl, signedWebhook(body));
    assertEquals(second.status, 200);
    assertEquals((await second.json()).accepted, 0);

    assertEquals(h.store.inbound.length, 1);
  });
});

Deno.test("redelivery CONCORRENTE do mesmo wamid → 200 nas duas e uma só linha", async () => {
  // The pre-fix failure mode: two deliveries both miss the `findMessageByWamid`
  // fast path, the losing INSERT collides with the UNIQUE `wamid` index, the
  // 409 propagates as an unhandled 500, and Meta retries a delivery that was
  // already stored. `RacingWamidStore` forces that interleaving and absorbs the
  // duplicate exactly as the real adapter now does via `ignore-duplicates`.
  const store = new RacingWamidStore();
  await withHarness(
    async (h) => {
      const body = inboundBody({
        wamid: "wamid.ISOLATED.RACE",
        from: "5511999998888",
        text: "chegou duas vezes ao mesmo tempo",
      });

      const [a, b] = await Promise.all([
        fetch(h.baseUrl, signedWebhook(body)),
        fetch(h.baseUrl, signedWebhook(body)),
      ]);

      // The contract that matters: a legitimate duplicate is never a 5xx.
      assertEquals(a.status, 200);
      assertEquals(b.status, 200);
      assertEquals(h.store.inbound.length, 1);
      assertEquals(h.store.inbound[0].status, "pending");
      // Both reached the INSERT; the second was absorbed, not raised.
      assertEquals(store.duplicateInsertsAbsorbed, 1);
    },
    undefined,
    store,
  );
});

Deno.test("evento que não é mensagem (status) → 200 sem persistir", async () => {
  await withHarness(async (h) => {
    const statusBody = JSON.stringify({
      object: "whatsapp_business_account",
      entry: [
        {
          id: "waba-isolated",
          changes: [
            {
              field: "messages",
              value: {
                messaging_product: "whatsapp",
                metadata: {
                  phone_number_id: ISOLATED_ENV.WHATSAPP_PHONE_NUMBER_ID,
                },
                statuses: [{ id: "wamid.OUT", status: "delivered" }],
              },
            },
          ],
        },
      ],
    });

    const res = await fetch(h.baseUrl, signedWebhook(statusBody));
    assertEquals(res.status, 200);
    assertEquals((await res.json()).accepted, 0);
    assertEquals(h.store.writes, 0);
  });
});

Deno.test("coexistence: eco do celular nunca vira mensagem pendente (ponta a ponta)", async () => {
  await withHarness(async (h) => {
    const body = echoBody({
      wamid: "wamid.ISOLATED.ECHO",
      businessNumber: "556792572033",
      to: "5511999998888",
    });

    const webhook = await fetch(h.baseUrl, signedWebhook(body));
    assertEquals(webhook.status, 200);
    const json = await webhook.json();
    assertEquals(json.accepted, 0);
    assertEquals(json.echoes, 1);

    // The echo is recorded as OUR OWN outbound send...
    assertEquals(h.store.outbound.length, 1);
    assertEquals(h.store.outbound[0].direction, "outbound");
    assertEquals(h.store.outbound[0].status, "sent");
    assertEquals(h.store.outbound[0].wamid, "wamid.ISOLATED.ECHO");

    // ...and the reply-eligible inbox stays empty. This is the whole point:
    // over the wire, an echo can never make the app answer its own owner.
    const inbox = await fetch(`${h.baseUrl}/inbox`, { headers: authHeaders() });
    assertEquals(inbox.status, 200);
    assertEquals((await inbox.json()).count, 0);

    // An echo is a record, not a send: Meta was never called.
    assertEquals(h.metaCalls.length, 0);
    assertEquals(h.intendedUrls.length, 0);
  });
});

Deno.test("verificação com verify_token errado → 403 e sem persistência", async () => {
  await withHarness(async (h) => {
    const res = await fetch(
      `${h.baseUrl}/?hub.mode=subscribe&hub.verify_token=errado&hub.challenge=X`,
    );
    assertEquals(res.status, 403);
    await discard(res);
    assertEquals(h.store.writes, 0);
  });
});

Deno.test("segredos não vazam nas respostas de erro", async () => {
  await withHarness(async (h) => {
    const body = inboundBody({
      wamid: "wamid.ISOLATED.3",
      from: "5511999998888",
      text: "segredo",
    });
    const res = await fetch(h.baseUrl, signedWebhook(body, "forca-bruta"));
    const text = await res.text();

    // None of the isolated secrets may appear in a rejection body.
    for (const secret of [APP_SECRET, VERIFY_TOKEN, BRIDGE_KEY, ISOLATED_ENV.WHATSAPP_ACCESS_TOKEN!]) {
      assertEquals(text.includes(secret), false);
    }
  });
});

Deno.test("Meta rejeita (401) → 502 invalid_token, sem token no corpo", async () => {
  // Real outbound path: the mock plays the role of Meta refusing the token, so
  // the bridge's own error mapping is what is under test — not a stubbed fetch.
  await withHarness(
    async (h) => {
      const res = await fetch(`${h.baseUrl}/reply`, {
        method: "POST",
        headers: authHeaders(),
        body: JSON.stringify({ to: "5511999998888", text: "oi" }),
      });

      assertEquals(res.status, 502);
      const text = await res.text();
      assertEquals(JSON.parse(text).error.code, "invalid_token");

      // The bridge was actually rejected by the mock.
      assertEquals(h.metaCalls.length, 1);
      // ... and it must not echo the access token back to the caller.
      assertEquals(text.includes(ISOLATED_ENV.WHATSAPP_ACCESS_TOKEN!), false);
    },
    () =>
      Response.json(
        { error: { message: "Invalid OAuth access token", code: 190 } },
        { status: 401 },
      ),
  );
});

Deno.test("Meta com 429 → 502 rate_limited", async () => {
  await withHarness(
    async (h) => {
      const res = await fetch(`${h.baseUrl}/reply`, {
        method: "POST",
        headers: authHeaders(),
        body: JSON.stringify({ to: "5511999998888", text: "oi" }),
      });
      assertEquals(res.status, 502);
      assertEquals((await res.json()).error.code, "rate_limited");
    },
    () => Response.json({ error: { code: 130429 } }, { status: 429 }),
  );
});

Deno.test("Meta responde 500 → 502 provider_error, com envio gravado como failed", async () => {
  // Note: a truly unreachable upstream (fetch throwing) is covered by the unit
  // suite ("upstream timeout → 502 provider_unavailable"). Here the mock can
  // only answer with a status, so this pins the 5xx branch over the wire.
  await withHarness(
    async (h) => {
      const res = await fetch(`${h.baseUrl}/reply`, {
        method: "POST",
        headers: authHeaders(),
        body: JSON.stringify({ to: "5511999998888", text: "oi" }),
      });
      assertEquals(res.status, 502);
      assertEquals((await res.json()).error.code, "provider_error");
      // A failed send must not be recorded as a SUCCESSFUL outbound: the row
      // exists as `failed` so the attempt stays auditable and never reads as
      // delivered — in the store or in `GET /inbox` (which filters `pending`).
      assertEquals(h.store.outbound.length, 1);
      assertEquals(h.store.outbound[0].status, "failed");
      assertEquals(h.store.outbound[0].direction, "outbound");
    },
    () => Response.json({ error: { message: "internal" } }, { status: 500 }),
  );
});

Deno.test("Meta responde 200 sem wamid → unconfirmed, nada é marcado como enviado", async () => {
  // The dangerous case: Meta answers 2xx but confirms nothing. The relay must
  // not claim a delivery it cannot prove.
  await withHarness(
    async (h) => {
      const res = await fetch(`${h.baseUrl}/reply`, {
        method: "POST",
        headers: authHeaders(),
        body: JSON.stringify({ to: "5511999998888", text: "oi" }),
      });
      assertEquals(res.status, 200);
      const body = await res.json();
      assertEquals(body.sent, false);
      assertEquals(body.error.code, "unconfirmed");

      assertEquals(h.store.outbound.length, 1);
      assertEquals(h.store.outbound[0].status, "failed");
    },
    () => Response.json({ messaging_product: "whatsapp" }),
  );
});

Deno.test("destinatário inválido → 400 sem tocar a Meta", async () => {
  await withHarness(async (h) => {
    const res = await fetch(`${h.baseUrl}/reply`, {
      method: "POST",
      headers: authHeaders(),
      body: JSON.stringify({ to: "abc", text: "oi" }),
    });
    assertEquals(res.status, 400);
    assertEquals((await res.json()).error.code, "invalid_recipient");
    // Validation happens BEFORE the upstream call, so nothing was sent.
    assertEquals(h.metaCalls.length, 0);
    assertEquals(h.intendedUrls.length, 0);
  });
});
