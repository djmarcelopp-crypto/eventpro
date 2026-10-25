// D1 — WhatsApp Bridge: secure relay between Meta WhatsApp Cloud API and
// the EventPRO app.
//
// EventPRO remains local-first: this function only receives webhooks,
// persists the inbox in Supabase, and relays replies to Meta. No ERP business
// data ever lives here.
//
// Routes (path after `/functions/v1/whatsapp-bridge`):
//   GET  /                — Meta webhook verification (hub.mode/verify_token)
//   POST /                — Meta webhook delivery (X-Hub-Signature-256)
//   GET  /inbox           — pending inbound messages (app, bearer BRIDGE_API_KEY)
//   POST /reply           — send a reply via Meta Graph API (app, bearer)
//   POST /processed       — mark inbound messages as processed (app, bearer)
//
// Webhook fields the POST route digests (Coexistence / WhatsApp Business App):
//   messages               — a customer wrote to the business → PENDING inbound
//                            (the only field that can trigger an automatic reply)
//   smb_message_echoes     — the business replied from the phone app → outbound
//   history                — chat history shared at onboarding → terminal, never
//                            reply-eligible (messages can be up to 180 days old)
//   smb_app_state_sync     — the business phone address book → contact sync
//   account_update         — account level events (e.g. PARTNER_REMOVED) → logged
//
// The classification above is a SAFETY invariant, not a nicety: `from` in an
// echo/history payload is the BUSINESS number, so treating those payloads as
// inbound would make the app answer its own owner — a real message loop with
// real customers. Only `messages` produces `pending` rows.
//
// Security contract (D0-style hardening):
//   * webhook POST requires a valid `X-Hub-Signature-256` (HMAC-SHA256 over the
//     raw body with WHATSAPP_APP_SECRET); verification requires the exact
//     WHATSAPP_VERIFY_TOKEN;
//   * app routes require `Authorization: Bearer <BRIDGE_API_KEY>` (constant-time
//     comparison, never trusted by presence alone);
//   * secrets live only in env; never logged, never returned, never committed;
//   * logs never contain full messages or full phone numbers (masked).
//
// The persistence layer is injected through [WhatsappStore] so tests run with an
// in-memory fake (no Supabase network needed).

export interface WhatsappBridgeEnv {
  WHATSAPP_VERIFY_TOKEN?: string;
  WHATSAPP_APP_SECRET?: string;
  WHATSAPP_ACCESS_TOKEN?: string;
  WHATSAPP_PHONE_NUMBER_ID?: string;
  BRIDGE_API_KEY?: string;
  SUPABASE_URL?: string;
  SUPABASE_SERVICE_ROLE_KEY?: string;
  WHATSAPP_CORS_ORIGINS?: string;
}

export type WhatsappDirection = "inbound" | "outbound";

export interface WhatsappMessageRecord {
  id: string;
  conversationId: string;
  wamid: string;
  direction: WhatsappDirection;
  messageType: string;
  content: string | null;
  from: string | null;
  timestamp: number | null;
  status: string;
  processedAt: number | null;
  createdAt: number;
}

export interface WhatsappConversationRecord {
  id: string;
  contactIdentifier: string;
  state: string;
  createdAt: number;
  updatedAt: number;
}

/// One `smb_app_state_sync` event: a contact added/edited/removed in the
/// business's WhatsApp Business app phone address book. Meta only sends
/// `fullName`/`firstName` for `add`; a `remove` must delete the stored row.
export interface WhatsappContactSync {
  phoneNumber: string;
  fullName: string | null;
  firstName: string | null;
  action: "add" | "remove";
}

export interface WhatsappStore {
  findMessageByWamid(wamid: string): Promise<WhatsappMessageRecord | null>;
  createConversationIfMissing(contactIdentifier: string): Promise<string>;
  insertMessage(record: WhatsappMessageRecord): Promise<void>;
  listPendingMessages(limit: number): Promise<WhatsappMessageRecord[]>;
  markProcessed(messageIds: string[]): Promise<void>;
  insertOutbound(record: WhatsappMessageRecord): Promise<void>;
  /// Keeps the address-book mirror in sync. `add` upserts, `remove` deletes.
  syncContact(contact: WhatsappContactSync): Promise<void>;
}

export interface WhatsappBridgeHandlerDeps {
  store?: WhatsappStore;
  /** Injectable fetch for Meta Graph API calls. Defaults to global fetch. */
  fetchImpl?: typeof fetch;
  /** Injectable id generator (uuid). Defaults to crypto.randomUUID. */
  newId?: () => string;
  now?: () => number;
}

const metaMessagesUrl = "https://graph.facebook.com/v26.0";
const maxReplyTextLength = 4096;
const defaultInboxLimit = 20;
const maxInboxLimit = 50;
const maxProcessedBatch = 200;

export async function handleRequest(
  req: Request,
  env: WhatsappBridgeEnv,
  deps: WhatsappBridgeHandlerDeps = {},
): Promise<Response> {
  const store = deps.store;
  const fetchImpl = deps.fetchImpl ?? fetch;
  const newId = deps.newId ?? (() => crypto.randomUUID());
  const now = deps.now ?? (() => Date.now());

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

  const route = routeOf(req.url);
  switch (route) {
    case "webhook": {
      if (req.method === "GET") {
        return handleVerification(req, env, corsHeaders);
      }
      if (req.method === "POST") {
        // Signature verification happens BEFORE any configuration check inside
        // `handleWebhook`. Answering `503 not_configured` to an unsigned caller
        // would disclose whether the backend has Supabase credentials, and it
        // would be reachable with no credential at all.
        return handleWebhook(req, env, { store, newId, now }, corsHeaders);
      }
      return methodNotAllowed(corsHeaders);
    }
    case "inbox": {
      if (req.method !== "GET") return methodNotAllowed(corsHeaders);
      if (authorize(req, env) !== "ok") return unauthorized(corsHeaders);
      if (store == null) return notConfigured(corsHeaders);
      return handleInbox(req, { store }, corsHeaders);
    }
    case "reply": {
      if (req.method !== "POST") return methodNotAllowed(corsHeaders);
      if (authorize(req, env) !== "ok") return unauthorized(corsHeaders);
      if (store == null) return notConfigured(corsHeaders);
      return handleReply(req, env, { store, fetchImpl, newId, now }, corsHeaders);
    }
    case "processed": {
      if (req.method !== "POST") return methodNotAllowed(corsHeaders);
      if (authorize(req, env) !== "ok") return unauthorized(corsHeaders);
      if (store == null) return notConfigured(corsHeaders);
      return handleProcessed(req, { store, now }, corsHeaders);
    }
    default:
      return json(
        { error: { code: "not_found", message: "Unknown route." } },
        404,
        corsHeaders,
      );
  }
}

// `Deno.serve` is guarded so the module can also be loaded/tested under Node
// (type-stripped) and in Deno itself.
const denoGlobal = (globalThis as unknown as {
  Deno?: { serve: (handler: (req: Request) => Promise<Response>) => unknown };
}).Deno;

if (denoGlobal?.serve) {
  denoGlobal.serve(async (req) => {
    const env: WhatsappBridgeEnv = {
      WHATSAPP_VERIFY_TOKEN: Deno.env.get("WHATSAPP_VERIFY_TOKEN") ?? undefined,
      WHATSAPP_APP_SECRET: Deno.env.get("WHATSAPP_APP_SECRET") ?? undefined,
      WHATSAPP_ACCESS_TOKEN: Deno.env.get("WHATSAPP_ACCESS_TOKEN") ?? undefined,
      WHATSAPP_PHONE_NUMBER_ID: Deno.env.get("WHATSAPP_PHONE_NUMBER_ID") ??
        undefined,
      BRIDGE_API_KEY: Deno.env.get("BRIDGE_API_KEY") ?? undefined,
      SUPABASE_URL: Deno.env.get("SUPABASE_URL") ?? undefined,
      SUPABASE_SERVICE_ROLE_KEY: Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ??
        undefined,
      WHATSAPP_CORS_ORIGINS: Deno.env.get("WHATSAPP_CORS_ORIGINS") ?? undefined,
    };
    const deps: WhatsappBridgeHandlerDeps = {
      store: env.SUPABASE_URL && env.SUPABASE_SERVICE_ROLE_KEY
        ? createSupabaseStore(env)
        : undefined,
    };
    return handleRequest(req, env, deps);
  });
}

// ------------------------------------------------------- Supabase store (REST)
// Persists the relay inbox in Supabase via the REST API with the service-role
// key (bypasses RLS). The Flutter app never sees this key — it only talks to
// the bridge's authenticated routes. All identifiers/phone numbers are stored
// verbatim here, and `GET /inbox` returns them verbatim too: `from` is the
// recipient the app must pass back to `/reply`, so masking it would break the
// reply. Only LOGS are masked (`maskPhone`). Consequence to keep in mind: anyone
// holding the app bearer can read full customer phone numbers from `/inbox`.

export function createSupabaseStore(
  env: WhatsappBridgeEnv,
  fetchImpl: typeof fetch = fetch,
): WhatsappStore {
  const baseUrl = (env.SUPABASE_URL ?? "").replace(/\/$/, "");
  const serviceKey = env.SUPABASE_SERVICE_ROLE_KEY ?? "";
  if (baseUrl.length === 0 || serviceKey.length === 0) {
    throw new Error("SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY are required.");
  }

  /// `prefer` exists so an INSERT can opt into `resolution=ignore-duplicates`.
  /// `wamid` and `contact_identifier` are both UNIQUE, and Meta legitimately
  /// redelivers a webhook (or delivers two concurrently). Without this a losing
  /// duplicate POST returns 409, which would surface as a 500 and make Meta
  /// retry a delivery that was already stored. Conflict handling is per-INSERT
  /// on purpose: a real write error (network, permission) must keep throwing so
  /// the caller answers 5xx and Meta retries instead of silently dropping it.
  async function request(
    method: "GET" | "POST" | "PATCH" | "DELETE",
    table: string,
    query: string,
    body?: unknown,
    prefer = "return=representation",
  ): Promise<unknown> {
    const res = await fetchImpl(`${baseUrl}/rest/v1/${table}${query}`, {
      method,
      headers: {
        "apikey": serviceKey,
        "Authorization": `Bearer ${serviceKey}`,
        "Content-Type": "application/json",
        "Prefer": prefer,
      },
      body: body == null ? undefined : JSON.stringify(body),
    });
    // The body is consumed BEFORE the status check on purpose: throwing first
    // would leave the response stream (and its underlying connection) open on
    // every failed request, which Deno's sanitizer reports as a leak.
    const text = await res.text();
    if (!res.ok) {
      throw new Error(`Supabase ${table} ${method} failed: ${res.status}`);
    }
    return text.length === 0 ? null : JSON.parse(text);
  }

  return {
    async findMessageByWamid(wamid) {
      const rows = (await request(
        "GET",
        "whatsapp_messages",
        `?wamid=eq.${encodeURIComponent(wamid)}&select=*&limit=1`,
      )) as Array<Record<string, unknown>>;
      if (!Array.isArray(rows) || rows.length === 0) return null;
      return rowToMessage(rows[0]);
    },

    async createConversationIfMissing(contactIdentifier) {
      const findId = async (): Promise<string | null> => {
        const rows = (await request(
          "GET",
          "whatsapp_conversations",
          `?contact_identifier=eq.${encodeURIComponent(contactIdentifier)}&select=id&limit=1`,
        )) as Array<Record<string, unknown>>;
        if (!Array.isArray(rows) || rows.length === 0) return null;
        return String(rows[0]["id"]);
      };

      const existing = await findId();
      if (existing != null) return existing;

      const id = crypto.randomUUID();
      const nowIso = new Date().toISOString();
      // `ignore-duplicates` so a concurrent writer that won the UNIQUE race
      // makes this insert a no-op instead of a 409 (which would become a 500).
      const inserted = (await request(
        "POST",
        "whatsapp_conversations",
        "",
        {
          id,
          contact_identifier: contactIdentifier,
          state: "open",
          created_at: nowIso,
          updated_at: nowIso,
        },
        "return=representation,resolution=ignore-duplicates",
      )) as Array<Record<string, unknown>>;
      const row = Array.isArray(inserted) ? inserted[0] : inserted;
      const insertedId = row == null
        ? null
        : (row as Record<string, unknown>)["id"] ?? null;
      // An ignored duplicate returns an EMPTY representation — the row belongs
      // to the winner, so read it back rather than inventing a second id.
      if (insertedId == null) {
        return (await findId()) ?? id;
      }
      return String(insertedId);
    },

    async insertMessage(record) {
      await request("POST", "whatsapp_messages", "", {
        id: record.id,
        conversation_id: record.conversationId,
        wamid: record.wamid,
        direction: record.direction,
        message_type: record.messageType,
        content: record.content,
        "from": record.from,
        "timestamp": record.timestamp,
        status: record.status,
        processed_at: record.processedAt,
        created_at: new Date(record.createdAt).toISOString(),
      }, "return=representation,resolution=ignore-duplicates");
    },

    async listPendingMessages(limit) {
      const rows = (await request(
        "GET",
        "whatsapp_messages",
        `?direction=eq.inbound&status=eq.pending&order=created_at.asc&limit=${limit}&select=*`,
      )) as Array<Record<string, unknown>>;
      if (!Array.isArray(rows)) return [];
      return rows.map(rowToMessage);
    },

    async markProcessed(messageIds) {
      await request(
        "PATCH",
        "whatsapp_messages",
        `?id=in.(${messageIds.map(encodeURIComponent).join(",")})`,
        { status: "processed", processed_at: new Date().toISOString() },
      );
    },

    async insertOutbound(record) {
      await request("POST", "whatsapp_messages", "", {
        id: record.id,
        conversation_id: record.conversationId,
        wamid: record.wamid,
        direction: record.direction,
        message_type: record.messageType,
        content: record.content,
        "from": record.from,
        "timestamp": record.timestamp,
        status: record.status,
        processed_at: record.processedAt,
        created_at: new Date(record.createdAt).toISOString(),
      }, "return=representation,resolution=ignore-duplicates");
    },

    // Coexistence address-book mirror. `remove` deletes rather than flags,
    // because the table is documented as "the contacts the business currently
    // has" — Meta stops sending the name fields once a contact is removed, so a
    // lingering row would be nameless and misleading.
    async syncContact(change) {
      const filter = `?phone_number=eq.${encodeURIComponent(change.phoneNumber)}`;
      if (change.action === "remove") {
        await request("DELETE", "whatsapp_contacts", filter);
        return;
      }
      const rows = (await request(
        "GET",
        "whatsapp_contacts",
        `${filter}&select=id&limit=1`,
      )) as Array<Record<string, unknown>>;
      const syncedAt = new Date().toISOString();
      if (Array.isArray(rows) && rows.length > 0) {
        await request(
          "PATCH",
          "whatsapp_contacts",
          `?id=eq.${encodeURIComponent(String(rows[0]["id"]))}`,
          {
            full_name: change.fullName,
            first_name: change.firstName,
            synced_at: syncedAt,
          },
        );
        return;
      }
      await request("POST", "whatsapp_contacts", "", {
        id: crypto.randomUUID(),
        phone_number: change.phoneNumber,
        full_name: change.fullName,
        first_name: change.firstName,
        synced_at: syncedAt,
      });
    },
  };
}

function rowToMessage(row: Record<string, unknown>): WhatsappMessageRecord {
  return {
    id: String(row["id"]),
    conversationId: String(row["conversation_id"]),
    wamid: String(row["wamid"]),
    direction: row["direction"] === "outbound" ? "outbound" : "inbound",
    messageType: String(row["message_type"] ?? "unknown"),
    content: row["content"] == null ? null : String(row["content"]),
    from: row["from"] == null ? null : String(row["from"]),
    timestamp: row["timestamp"] == null ? null : Number(row["timestamp"]),
    status: String(row["status"] ?? "pending"),
    processedAt: row["processed_at"] == null
      ? null
      : new Date(String(row["processed_at"])).getTime(),
    createdAt: new Date(String(row["created_at"])).getTime(),
  };
}

// ------------------------------------------------------------- webhook (GET)

async function handleVerification(
  req: Request,
  env: WhatsappBridgeEnv,
  headers: Record<string, string>,
): Promise<Response> {
  const url = new URL(req.url);
  const mode = url.searchParams.get("hub.mode");
  const token = url.searchParams.get("hub.verify_token");
  const challenge = url.searchParams.get("hub.challenge");

  const expected = env.WHATSAPP_VERIFY_TOKEN ?? "";
  if (
    mode === "subscribe" &&
    expected.length > 0 &&
    token != null &&
    constantTimeEqual(token, expected) &&
    challenge != null
  ) {
    return new Response(challenge, {
      status: 200,
      headers: { ...headers, "Content-Type": "text/plain" },
    });
  }
  return json(
    { error: { code: "verification_failed", message: "Verification failed." } },
    403,
    headers,
  );
}

// ------------------------------------------------------------- webhook (POST)

async function handleWebhook(
  req: Request,
  env: WhatsappBridgeEnv,
  deps: WhatsappBridgeHandlerDeps,
  headers: Record<string, string>,
): Promise<Response> {
  const newId = deps.newId ?? (() => crypto.randomUUID());
  const now = deps.now ?? (() => Date.now());
  const rawBody = await req.text().catch(() => null);
  if (rawBody == null) {
    return json(
      { error: { code: "invalid_request", message: "Invalid body." } },
      400,
      headers,
    );
  }
  if (rawBody.length > 256 * 1024) {
    return json(
      { error: { code: "payload_too_large", message: "Payload too large." } },
      413,
      headers,
    );
  }

  if (!verifyHubSignature(req, env.WHATSAPP_APP_SECRET ?? "", rawBody)) {
    return json(
      { error: { code: "invalid_signature", message: "Invalid signature." } },
      401,
      headers,
    );
  }

  let payload: unknown;
  try {
    payload = JSON.parse(rawBody);
  } catch {
    return json(
      { error: { code: "invalid_request", message: "Invalid JSON." } },
      400,
      headers,
    );
  }

  const parsed = parseWebhook(payload);

  // Only now, once the HMAC proves the caller is Meta, is the configuration
  // state allowed to influence the answer.
  const store = deps.store;
  if (store == null) return notConfigured(headers);
  const persistence = { store, newId, now };

  let accepted = 0;
  let skipped = 0;

  // (1) Genuine new customer messages. The ONLY reply-eligible path.
  for (const message of parsed.messages) {
    if (await store.findMessageByWamid(message.wamid) != null) {
      // Idempotent: Meta may redeliver; never double-process.
      skipped++;
      continue;
    }
    const conversationId = await store.createConversationIfMissing(
      message.from,
    );
    await store.insertMessage({
      id: newId(),
      conversationId,
      wamid: message.wamid,
      direction: "inbound",
      messageType: message.messageType,
      content: message.content,
      from: message.from,
      timestamp: message.timestamp,
      status: "pending",
      processedAt: null,
      createdAt: now(),
    });
    accepted++;
  }

  // (2) Messages the business sent from the WhatsApp Business app. Stored as
  // `sent` outbound so the app never answers its own owner. Also idempotent,
  // because the underlying row is keyed by the same Meta message id.
  let echoes = 0;
  for (const echo of parsed.echoes) {
    if (await store.findMessageByWamid(echo.wamid) != null) {
      skipped++;
      continue;
    }
    await persistOutbound(persistence, echo.wamid, echo.contact, {
      messageType: echo.messageType,
      content: echo.content,
      timestamp: echo.timestamp,
    });
    echoes++;
  }

  // (3) Shared chat history. Terminal on arrival: a history message may be up
  // to 180 days old, so it must never be `pending` (that would make the app
  // auto-reply to ancient conversations). Inbound history is marked `processed`
  // and outbound history `sent`, which keeps it out of `GET /inbox` by
  // construction — `listPendingMessages` filters itself.
  let history = 0;
  for (const message of parsed.history) {
    if (await store.findMessageByWamid(message.wamid) != null) {
      skipped++;
      continue;
    }
    if (message.direction === "outbound") {
      await persistOutbound(persistence, message.wamid, message.contact, {
        messageType: message.messageType,
        content: message.content,
        timestamp: message.timestamp,
      });
    } else {
      const conversationId = await store.createConversationIfMissing(
        message.contact,
      );
      await store.insertMessage({
        id: newId(),
        conversationId,
        wamid: message.wamid,
        direction: "inbound",
        messageType: message.messageType,
        content: message.content,
        from: message.contact,
        timestamp: message.timestamp,
        status: "processed",
        processedAt: now(),
        createdAt: now(),
      });
    }
    history++;
  }

  // (4) Address-book mirror. Deliberately non-fatal: contacts share nothing with
  // the message pipeline, so a missing/failed sync must never cost us an
  // inbound customer message (Meta would retry the whole batch, and an
  // unhealthy endpoint can get the subscription disabled).
  let contacts = 0;
  for (const contact of parsed.contacts) {
    try {
      await store.syncContact(contact);
      contacts++;
    } catch (error) {
      console.log(
        `[whatsapp-bridge] contact sync skipped (${
          error instanceof Error ? error.name : "unknown"
        })`,
      );
    }
  }

  // (5) Account-level events (e.g. PARTNER_REMOVED after an offboarding). No
  // message is persisted; the masked log is the record.
  for (const event of parsed.accountEvents) {
    console.log(
      `[whatsapp-bridge] account_update event=${event.event} phone=${
        maskPhone(event.phoneNumber)
      }`,
    );
  }

  console.log(
    `[whatsapp-bridge] webhook accepted=${accepted} echoes=${echoes} history=${history} contacts=${contacts} account=${parsed.accountEvents.length} skipped=${skipped}`,
  );
  return json(
    {
      ok: true,
      accepted,
      echoes,
      history,
      contacts,
      accountEvents: parsed.accountEvents.length,
      skipped,
    },
    200,
    headers,
  );
}

async function persistOutbound(
  deps: {
    store: WhatsappStore;
    newId: () => string;
    now: () => number;
  },
  wamid: string,
  contact: string,
  content: {
    messageType: string;
    content: string | null;
    timestamp: number | null;
  },
): Promise<void> {
  await deps.store.insertOutbound({
    id: deps.newId(),
    conversationId: await deps.store.createConversationIfMissing(contact),
    wamid,
    direction: "outbound",
    messageType: content.messageType,
    content: content.content,
    from: null,
    timestamp: content.timestamp,
    status: "sent",
    processedAt: null,
    createdAt: deps.now(),
  });
}

interface ExtractedInboundMessage {
  wamid: string;
  from: string;
  timestamp: number | null;
  messageType: string;
  content: string | null;
}

/// A message the business sent from the WhatsApp Business app / companion
/// device. `from` is the BUSINESS number, so the counterpart to record is `to`.
interface ExtractedEchoMessage {
  wamid: string;
  contact: string;
  timestamp: number | null;
  messageType: string;
  content: string | null;
}

interface ExtractedHistoryMessage {
  wamid: string;
  contact: string;
  direction: WhatsappDirection;
  timestamp: number | null;
  messageType: string;
  content: string | null;
}

export interface ExtractedContactChange {
  phoneNumber: string;
  fullName: string | null;
  firstName: string | null;
  action: "add" | "remove";
}

export interface ExtractedAccountEvent {
  phoneNumber: string | null;
  event: string | null;
}

export interface ParsedWebhook {
  messages: ExtractedInboundMessage[];
  echoes: ExtractedEchoMessage[];
  history: ExtractedHistoryMessage[];
  contacts: ExtractedContactChange[];
  accountEvents: ExtractedAccountEvent[];
}

/// Splits a Meta webhook delivery into the five event kinds the D1 relay
/// understands. Dispatch is driven by the SHAPE of `value` (its array/field
/// keys) rather than by `change.field`, because the keys are unambiguous and
/// this keeps working if Meta adds or renames the `field` label.
///
/// Exported so the classification contract can be tested directly, without
/// going through persistence.
export function parseWebhook(payload: unknown): ParsedWebhook {
  const parsed: ParsedWebhook = {
    messages: [],
    echoes: [],
    history: [],
    contacts: [],
    accountEvents: [],
  };
  if (typeof payload !== "object" || payload == null) return parsed;
  const root = payload as Record<string, unknown>;
  if (root["object"] !== "whatsapp_business_account") return parsed;

  const entries = root["entry"];
  if (!Array.isArray(entries)) return parsed;
  for (const entry of entries) {
    if (typeof entry !== "object" || entry == null) continue;
    const changes = (entry as Record<string, unknown>)["changes"];
    if (!Array.isArray(changes)) continue;
    for (const change of changes) {
      if (typeof change !== "object" || change == null) continue;
      const value = (change as Record<string, unknown>)["value"];
      if (typeof value !== "object" || value == null) continue;
      const body = value as Record<string, unknown>;
      collectMessages(body, parsed);
      collectEchoes(body, parsed);
      collectHistory(body, parsed);
      collectContacts(body, parsed);
      collectAccountEvents(body, parsed);
    }
  }
  return parsed;
}

function collectMessages(
  body: Record<string, unknown>,
  parsed: ParsedWebhook,
): void {
  const messages = body["messages"];
  if (!Array.isArray(messages)) return;
  for (const raw of messages) {
    if (typeof raw !== "object" || raw == null) continue;
    const message = raw as Record<string, unknown>;
    const wamid = asString(message["id"]);
    const from = asString(message["from"]);
    if (wamid.length === 0 || from.length === 0) continue;
    const type = asString(message["type"]);
    if (type.length === 0) continue;
    parsed.messages.push({
      wamid,
      from,
      timestamp: asEpochSeconds(message["timestamp"]),
      messageType: type,
      content: extractContent(type, message[type]),
    });
  }
}

function collectEchoes(
  body: Record<string, unknown>,
  parsed: ParsedWebhook,
): void {
  const echoes = body["message_echoes"];
  if (!Array.isArray(echoes)) return;
  for (const raw of echoes) {
    if (typeof raw !== "object" || raw == null) continue;
    const echo = raw as Record<string, unknown>;
    const wamid = asString(echo["id"]);
    // `to` is the WhatsApp user the business wrote to — not `from`, which is
    // our own number here.
    const contact = onlyDigits(asString(echo["to"]));
    if (wamid.length === 0 || contact.length === 0) continue;
    const type = asString(echo["type"]);
    if (type.length === 0) continue;
    parsed.echoes.push({
      wamid,
      contact,
      timestamp: asEpochSeconds(echo["timestamp"]),
      messageType: type,
      content: extractContent(type, echo[type]),
    });
  }
}

function collectHistory(
  body: Record<string, unknown>,
  parsed: ParsedWebhook,
): void {
  const history = body["history"];
  if (!Array.isArray(history)) return;
  const businessNumber = onlyDigits(
    asString((body["metadata"] as Record<string, unknown> | undefined)?.[
      "display_phone_number"
    ]),
  );

  for (const rawChunk of history) {
    if (typeof rawChunk !== "object" || rawChunk == null) continue;
    const threads = (rawChunk as Record<string, unknown>)["threads"];
    if (!Array.isArray(threads)) continue;
    for (const rawThread of threads) {
      if (typeof rawThread !== "object" || rawThread == null) continue;
      const thread = rawThread as Record<string, unknown>;
      // A thread id IS the WhatsApp user phone number of the counterpart.
      const threadContact = onlyDigits(asString(thread["id"]));
      const threadMessages = thread["messages"];
      if (!Array.isArray(threadMessages)) continue;
      for (const rawMessage of threadMessages) {
        if (typeof rawMessage !== "object" || rawMessage == null) continue;
        const message = rawMessage as Record<string, unknown>;
        const wamid = asString(message["id"]);
        if (wamid.length === 0) continue;
        const type = asString(message["type"]);
        if (type.length === 0) continue;
        const from = onlyDigits(asString(message["from"]));
        const to = onlyDigits(asString(message["to"]));
        // Presence of `to` is Meta's own signal for an SMB echo; otherwise the
        // business number as `from` means we sent it.
        const isOutbound = to.length > 0 ||
          (businessNumber.length > 0 && from === businessNumber);
        const contact = isOutbound
          ? (to.length > 0 ? to : threadContact)
          : (from.length > 0 ? from : threadContact);
        if (contact.length === 0) continue;
        parsed.history.push({
          wamid,
          contact,
          direction: isOutbound ? "outbound" : "inbound",
          timestamp: asEpochSeconds(message["timestamp"]),
          messageType: type,
          content: extractContent(type, message[type]),
        });
      }
    }
  }
}

function collectContacts(
  body: Record<string, unknown>,
  parsed: ParsedWebhook,
): void {
  const stateSync = body["state_sync"];
  if (!Array.isArray(stateSync)) return;
  for (const raw of stateSync) {
    if (typeof raw !== "object" || raw == null) continue;
    const entry = raw as Record<string, unknown>;
    if (asString(entry["type"]) !== "contact") continue;
    const contact = entry["contact"];
    if (typeof contact !== "object" || contact == null) continue;
    const record = contact as Record<string, unknown>;
    const phoneNumber = onlyDigits(asString(record["phone_number"]));
    if (phoneNumber.length === 0) continue;
    const action = asString(entry["action"]) === "remove" ? "remove" : "add";
    parsed.contacts.push({
      phoneNumber,
      fullName: action === "remove" ? null : asNullableString(record["full_name"]),
      firstName: action === "remove"
        ? null
        : asNullableString(record["first_name"]),
      action,
    });
  }
}

function collectAccountEvents(
  body: Record<string, unknown>,
  parsed: ParsedWebhook,
): void {
  const event = asNullableString(body["event"]);
  if (event == null) return;
  parsed.accountEvents.push({
    phoneNumber: asNullableString(body["phone_number"]),
    event,
  });
}

function asString(value: unknown): string {
  return typeof value === "string" ? value : "";
}

function asNullableString(value: unknown): string | null {
  return typeof value === "string" && value.length > 0 ? value : null;
}

function asEpochSeconds(value: unknown): number | null {
  if (typeof value !== "string") return null;
  return parseIntSafe(value);
}

/// Digits only, so `5511999998888`, `+55 11 99999-8888` and
/// `5511999998888@s.whatsapp.net` all compare equal against the ERP records.
function onlyDigits(value: string): string {
  return value.replace(/[^0-9]/g, "");
}

function extractContent(type: string, raw: unknown): string | null {
  if (type === "text" && typeof raw === "object" && raw != null) {
    const body = (raw as Record<string, unknown>)["body"];
    if (typeof body === "string" && body.trim().length > 0) {
      return body.slice(0, maxReplyTextLength);
    }
  }
  if (type === "button" && typeof raw === "object" && raw != null) {
    const text = (raw as Record<string, unknown>)["text"];
    if (typeof text === "string" && text.trim().length > 0) {
      return text.slice(0, maxReplyTextLength);
    }
  }
  return null;
}

// -------------------------------------------------------------------- inbox

async function handleInbox(
  req: Request,
  deps: Required<Pick<WhatsappBridgeHandlerDeps, "store">>,
  headers: Record<string, string>,
): Promise<Response> {
  const store = deps.store!;
  const url = new URL(req.url);
  const rawLimit = url.searchParams.get("limit");
  const limit = clampLimit(
    rawLimit == null ? defaultInboxLimit : parseIntSafe(rawLimit),
  );

  const messages = await store.listPendingMessages(limit);
  return json(
    {
      messages: messages.map((m) => ({
        id: m.id,
        wamid: m.wamid,
        conversationId: m.conversationId,
        from: m.from,
        messageType: m.messageType,
        content: m.content,
        timestamp: m.timestamp,
      })),
      count: messages.length,
    },
    200,
    headers,
  );
}

// -------------------------------------------------------------------- reply

/// Records a reply attempt the relay could not confirm, so an upstream failure
/// leaves an auditable row instead of living only in a log line. The row is
/// `failed` — never `sent` — and `GET /inbox` ignores it by construction (that
/// query filters `direction=inbound&status=pending`).
///
/// Persistence is best-effort: the caller already holds a truthful 5xx to
/// return, and a broken store must not replace that answer with a different
/// one. Losing the record is reported in the log, never swallowed silently.
async function recordFailedReply(
  deps: Required<Pick<WhatsappBridgeHandlerDeps, "store" | "newId" | "now">>,
  recipient: string,
  text: string,
): Promise<void> {
  try {
    const failedAt = deps.now();
    const conversationId = await deps.store.createConversationIfMissing(
      recipient,
    );
    await deps.store.insertOutbound({
      id: deps.newId(),
      conversationId,
      // Local placeholder: Meta returned no id, so there is nothing to match a
      // future status webhook against, and nothing that can collide with one.
      wamid: `out-${failedAt}-${deps.newId()}`,
      direction: "outbound",
      messageType: "text",
      content: text,
      from: null,
      timestamp: failedAt,
      status: "failed",
      processedAt: null,
      createdAt: failedAt,
    });
  } catch (error) {
    console.log(
      `[whatsapp-bridge] failed-reply record skipped (${
        error instanceof Error ? error.name : "unknown"
      })`,
    );
  }
}

async function handleReply(
  req: Request,
  env: WhatsappBridgeEnv,
  deps: Required<
    Pick<WhatsappBridgeHandlerDeps, "store" | "fetchImpl" | "newId" | "now">
  >,
  headers: Record<string, string>,
): Promise<Response> {
  const store = deps.store!;
  let body: unknown;
  try {
    body = await req.json();
  } catch {
    return json(
      { error: { code: "invalid_request", message: "Invalid JSON body." } },
      400,
      headers,
    );
  }

  const parsed = validateReplyPayload(body);
  if (parsed.error != null) {
    return json({ error: parsed.error }, 400, headers);
  }
  const recipient = parsed.value.to;
  const replyText = parsed.value.text;

  const accessToken = env.WHATSAPP_ACCESS_TOKEN ?? "";
  const phoneNumberId = env.WHATSAPP_PHONE_NUMBER_ID ?? "";
  if (accessToken.length === 0 || phoneNumberId.length === 0) {
    return json(
      {
        error: {
          code: "server_missing_credential",
          message: "Backend not configured.",
        },
      },
      503,
      headers,
    );
  }

  const sendPayload = {
    messaging_product: "whatsapp",
    recipient_type: "individual",
    to: recipient,
    type: "text",
    text: { body: replyText },
  };

  let upstream: Response;
  try {
    upstream = await deps.fetchImpl(`${metaMessagesUrl}/${phoneNumberId}/messages`, {
      method: "POST",
      headers: {
        "Authorization": `Bearer ${accessToken}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify(sendPayload),
    });
  } catch (error) {
    console.log(
      `[whatsapp-bridge] reply upstream failure (${error instanceof Error ? error.name : "unknown"})`,
    );
    await recordFailedReply(deps, recipient, replyText);
    return json(
      {
        error: {
          code: "provider_unavailable",
          message: "WhatsApp unavailable.",
        },
      },
      502,
      headers,
    );
  }

  if (!upstream.ok) {
    const upstreamBody = await upstream.text().catch(() => "");
    console.log(
      `[whatsapp-bridge] reply upstream status=${upstream.status}`,
    );
    await recordFailedReply(deps, recipient, replyText);
    return json(
      {
        error: {
          code: upstream.status === 429
            ? "rate_limited"
            : upstream.status === 401 || upstream.status === 403
              ? "invalid_token"
              : "provider_error",
          message: "WhatsApp rejected the message.",
          details: [`status:${upstream.status}`, upstreamBody.slice(0, 200)],
        },
      },
      502,
      headers,
    );
  }

  // A 2xx alone is NOT proof of sending: Meta answers 200 even when the payload
  // carries nothing usable. Consume the body (which also releases the stream)
  // and require the returned message id before claiming success.
  const confirmedWamid = extractConfirmedWamid(
    await upstream.text().catch(() => ""),
  );

  const sentAt = deps.now();
  const conversationId = await store.createConversationIfMissing(recipient);

  if (confirmedWamid == null) {
    // We genuinely do not know whether this went out. Recording it as `sent`
    // would show a delivery that was never verified, so it is recorded as
    // `failed` — the relay's vocabulary has no "unknown", and `failed` is the
    // only value that stops anything downstream from treating it as delivered.
    // The reply is NOT retried automatically: the app is told the truth and
    // decides what to do.
    await store.insertOutbound({
      id: deps.newId(),
      conversationId,
      wamid: `out-${sentAt}-${deps.newId()}`,
      direction: "outbound",
      messageType: "text",
      content: replyText,
      from: null,
      timestamp: sentAt,
      status: "failed",
      processedAt: null,
      createdAt: sentAt,
    });
    console.log(
      `[whatsapp-bridge] reply unconfirmed to=${maskPhone(recipient)}`,
    );
    return json(
      {
        ok: false,
        sent: false,
        error: {
          code: "unconfirmed",
          message: "Meta did not confirm the send.",
        },
      },
      200,
      headers,
    );
  }

  await store.insertOutbound({
    id: deps.newId(),
    conversationId,
    // The REAL Meta id, not a local placeholder: it is the key that makes a
    // status webhook (`sent`/`delivered`/`read`) match this row, and the key
    // that keeps a redelivery from duplicating it.
    wamid: confirmedWamid,
    direction: "outbound",
    messageType: "text",
    content: replyText,
    from: null,
    timestamp: sentAt,
    status: "sent",
    processedAt: null,
    createdAt: sentAt,
  });

  console.log(`[whatsapp-bridge] reply sent to=${maskPhone(recipient)}`);
  return json({ ok: true, sent: true, wamid: confirmedWamid }, 200, headers);
}

/// Extracts the Meta message id from a send response, or `null` when the send
/// was not confirmed. `null` covers every unusable shape: empty body, non-JSON,
/// a JSON payload without `messages`, an empty array, a non-string id, a blank
/// id, and an id that is not `wamid.`-prefixed.
///
/// The `wamid.` prefix is required on purpose. A false NEGATIVE (reporting
/// `unconfirmed` for a send that actually succeeded) is the safe direction: it
/// is visible and never retried automatically, whereas a false POSITIVE would
/// display a delivery that never happened. Exported so the contract can be
/// tested directly.
export function extractConfirmedWamid(rawBody: string): string | null {
  let payload: unknown;
  try {
    payload = JSON.parse(rawBody);
  } catch {
    return null;
  }
  if (typeof payload !== "object" || payload == null) return null;
  const messages = (payload as Record<string, unknown>)["messages"];
  if (!Array.isArray(messages) || messages.length === 0) return null;
  const first = messages[0];
  if (typeof first !== "object" || first == null) return null;
  const id = (first as Record<string, unknown>)["id"];
  if (typeof id !== "string") return null;
  const wamid = id.trim();
  if (wamid.length === 0 || wamid.length > 512) return null;
  if (/\s/.test(wamid)) return null;
  if (!wamid.startsWith("wamid.")) return null;
  return wamid;
}

interface ParsedReply {
  to: string;
  text: string;
}

function validateReplyPayload(
  body: unknown,
): { value: ParsedReply; error: null } | { value: null; error: { code: string; message: string } } {
  if (typeof body !== "object" || body == null) {
    return { value: null, error: { code: "invalid_request", message: "Invalid body." } };
  }
  const record = body as Record<string, unknown>;
  const to = typeof record["to"] === "string" ? record["to"].trim() : "";
  const text = typeof record["text"] === "string" ? record["text"].trim() : "";
  if (!/^[0-9]{8,15}$/.test(to)) {
    return {
      value: null,
      error: { code: "invalid_recipient", message: "Invalid recipient." },
    };
  }
  if (text.length === 0 || text.length > maxReplyTextLength) {
    return {
      value: null,
      error: { code: "invalid_content", message: "Invalid content." },
    };
  }
  return { value: { to, text }, error: null };
}

// ---------------------------------------------------------------- processed

async function handleProcessed(
  req: Request,
  deps: Required<Pick<WhatsappBridgeHandlerDeps, "store" | "now">>,
  headers: Record<string, string>,
): Promise<Response> {
  const store = deps.store!;
  let body: unknown;
  try {
    body = await req.json();
  } catch {
    return json(
      { error: { code: "invalid_request", message: "Invalid JSON body." } },
      400,
      headers,
    );
  }
  const record = (typeof body === "object" && body != null)
    ? (body as Record<string, unknown>)
    : {};
  const rawIds = record["messageIds"];
  if (!Array.isArray(rawIds)) {
    return json(
      { error: { code: "invalid_request", message: "messageIds is required." } },
      400,
      headers,
    );
  }
  const ids = rawIds.filter((id): id is string => typeof id === "string");
  if (ids.length === 0 || ids.length > maxProcessedBatch) {
    return json(
      {
        error: {
          code: "invalid_request",
          message: "messageIds must contain 1..200 ids.",
        },
      },
      400,
      headers,
    );
  }
  await store.markProcessed(ids);
  return json({ ok: true, processed: ids.length }, 200, headers);
}

// ---------------------------------------------------------------- security

type AuthResult = "ok" | "invalid" | "server_missing_credential";

function authorize(req: Request, env: WhatsappBridgeEnv): AuthResult {
  const expected = env.BRIDGE_API_KEY ?? "";
  if (expected.length === 0) {
    return "server_missing_credential";
  }
  const header = req.headers.get("authorization") ?? "";
  if (!header.startsWith("Bearer ")) return "invalid";
  const provided = header.slice("Bearer ".length).trim();
  if (provided.length === 0) return "invalid";
  return constantTimeEqual(provided, expected) ? "ok" : "invalid";
}

export function verifyHubSignature(
  req: Request,
  appSecret: string,
  rawBody: string,
): boolean {
  const expected = appSecret;
  if (expected.length === 0) return false;
  const header = req.headers.get("x-hub-signature-256") ?? "";
  if (!header.startsWith("sha256=")) return false;
  const provided = header.slice("sha256=".length);
  if (!/^[0-9a-f]{64}$/i.test(provided)) return false;
  const computed = hmacSha256Hex(expected, rawBody);
  return constantTimeEqual(provided.toLowerCase(), computed);
}

// ------------------------------------------------------------------ sha-256
// Synchronous HMAC-SHA256 (pure TS, no WebCrypto) so signature verification is
// deterministic in unit tests. SHA-256 per FIPS 180-4, HMAC per RFC 2104.

const K = [
  0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1,
  0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
  0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786,
  0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
  0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147,
  0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
  0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b,
  0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
  0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a,
  0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
  0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
];

function rotr(value: number, bits: number): number {
  return (value >>> bits) | (value << (32 - bits));
}

function sha256Bytes(message: Uint8Array): Uint8Array {
  const bitLen = message.length * 8;
  const withOne = new Uint8Array(message.length + 1);
  withOne.set(message);
  withOne[message.length] = 0x80;

  const rem = withOne.length % 64;
  const padLen = rem < 56 ? 56 - rem : 56 + 64 - rem;
  const padded = new Uint8Array(withOne.length + padLen + 8);
  padded.set(withOne);

  const view = new DataView(padded.buffer);
  view.setUint32(padded.length - 8, Math.floor(bitLen / 0x100000000));
  view.setUint32(padded.length - 4, bitLen >>> 0);

  const h = new Uint32Array([
    0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
    0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
  ]);

  const w = new Uint32Array(64);
  for (let offset = 0; offset < padded.length; offset += 64) {
    for (let i = 0; i < 16; i++) {
      w[i] = view.getUint32(offset + i * 4);
    }
    for (let i = 16; i < 64; i++) {
      const s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >>> 3);
      const s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >>> 10);
      w[i] = (w[i - 16] + s0 + w[i - 7] + s1) >>> 0;
    }

    let a = h[0];
    let b = h[1];
    let c = h[2];
    let d = h[3];
    let e = h[4];
    let f = h[5];
    let g = h[6];
    let hh = h[7];

    for (let i = 0; i < 64; i++) {
      const S1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25);
      const ch = (e & f) ^ (~e & g);
      const temp1 = (hh + S1 + ch + K[i] + w[i]) >>> 0;
      const S0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22);
      const maj = (a & b) ^ (a & c) ^ (b & c);
      const temp2 = (S0 + maj) >>> 0;

      hh = g;
      g = f;
      f = e;
      e = (d + temp1) >>> 0;
      d = c;
      c = b;
      b = a;
      a = (temp1 + temp2) >>> 0;
    }

    h[0] = (h[0] + a) >>> 0;
    h[1] = (h[1] + b) >>> 0;
    h[2] = (h[2] + c) >>> 0;
    h[3] = (h[3] + d) >>> 0;
    h[4] = (h[4] + e) >>> 0;
    h[5] = (h[5] + f) >>> 0;
    h[6] = (h[6] + g) >>> 0;
    h[7] = (h[7] + hh) >>> 0;
  }

  const out = new Uint8Array(32);
  for (let i = 0; i < 8; i++) {
    out[i * 4] = (h[i] >>> 24) & 0xff;
    out[i * 4 + 1] = (h[i] >>> 16) & 0xff;
    out[i * 4 + 2] = (h[i] >>> 8) & 0xff;
    out[i * 4 + 3] = h[i] & 0xff;
  }
  return out;
}

export function hmacSha256Hex(secret: string, message: string): string {
  const key = new TextEncoder().encode(secret);
  const data = new TextEncoder().encode(message);

  const blockSize = 64;
  const keyBytes =
    key.length > blockSize
      ? sha256Bytes(key)
      : key;
  const keyPadded = new Uint8Array(blockSize);
  keyPadded.set(keyBytes);

  const inner = new Uint8Array(blockSize + data.length);
  const outerKey = new Uint8Array(blockSize);
  for (let i = 0; i < blockSize; i++) {
    inner[i] = keyPadded[i] ^ 0x36;
    outerKey[i] = keyPadded[i] ^ 0x5c;
  }
  inner.set(data, blockSize);

  const innerHash = sha256Bytes(inner);
  const outer = new Uint8Array(blockSize + innerHash.length);
  outer.set(outerKey);
  outer.set(innerHash, blockSize);

  const digest = sha256Bytes(outer);
  let hex = "";
  for (const byte of digest) hex += byte.toString(16).padStart(2, "0");
  return hex;
}

function constantTimeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) {
    diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  }
  return diff === 0;
}

type CorsResolution =
  | { status: "ok"; headers: Record<string, string> }
  | { status: "forbidden"; headers: Record<string, string> };

function resolveCors(req: Request, env: WhatsappBridgeEnv): CorsResolution {
  const origin = req.headers.get("origin");
  const allowed = (env.WHATSAPP_CORS_ORIGINS ?? "")
    .split(",")
    .map((value) => value.trim())
    .filter((value) => value.length > 0);
  if (origin === null) return { status: "ok", headers: {} };
  if (!allowed.includes(origin)) return { status: "forbidden", headers: {} };
  return {
    status: "ok",
    headers: {
      "Access-Control-Allow-Origin": origin,
      "Access-Control-Allow-Headers": "authorization, content-type",
      "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
      "Vary": "Origin",
    },
  };
}

// ------------------------------------------------------------------ helpers

function routeOf(url: string): string {
  const path = new URL(url).pathname;
  // Trailing slashes are stripped so `/whatsapp-bridge/` and
  // `/whatsapp-bridge/inbox/` resolve to the same routes as their
  // slash-less forms. Meta's dashboard accepts the callback URL verbatim,
  // and a pasted trailing slash used to fall through to 404 — a confusing
  // failure for the *webhook* route, which is the one Meta verifies first.
  const normalized = path
    .replace(/^\/functions\/v1\//, "")
    .replace(/^\/+/, "")
    .replace(/\/+$/, "");
  if (normalized === "whatsapp-bridge" || normalized === "") return "webhook";
  if (normalized === "whatsapp-bridge/inbox") return "inbox";
  if (normalized === "whatsapp-bridge/reply") return "reply";
  if (normalized === "whatsapp-bridge/processed") return "processed";
  return normalized;
}

function clampLimit(raw: number): number {
  if (Number.isNaN(raw) || raw < 1) return defaultInboxLimit;
  return Math.min(raw, maxInboxLimit);
}

function parseIntSafe(value: string): number {
  const parsed = Number.parseInt(value, 10);
  return Number.isNaN(parsed) ? NaN : parsed;
}

function maskPhone(phone: string | null): string | null {
  if (phone == null || phone.length < 8) return phone;
  return `${phone.slice(0, 2)}****${phone.slice(-4)}`;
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

function unauthorized(headers: Record<string, string>): Response {
  return json(
    { error: { code: "unauthorized", message: "Unauthorized." } },
    401,
    headers,
  );
}

function methodNotAllowed(headers: Record<string, string>): Response {
  return json(
    { error: { code: "method_not_allowed", message: "Use a supported method." } },
    405,
    headers,
  );
}

// The relay inbox lives in Supabase, so every route except webhook verification
// needs the store. When `SUPABASE_URL`/`SUPABASE_SERVICE_ROLE_KEY` are absent the
// function is deployed but inert: without this guard the handlers would throw a
// TypeError and answer an opaque 500. The 503 is the deterministic answer the
// app already maps to `notConfigured` (see WhatsAppBridgeFailure.notConfigured).
function notConfigured(headers: Record<string, string>): Response {
  return json(
    {
      error: {
        code: "not_configured",
        message: "Relay inbox is not configured on this backend.",
      },
    },
    503,
    headers,
  );
}
