-- D1 — WhatsApp bridge relay tables.
--
-- EventPRO stays LOCAL-FIRST: no ERP business data is migrated to Supabase.
-- These two tables are the *relay inbox* only: Meta webhook messages waiting
-- for the EventPRO app to process, plus the outbound trail.
--
-- Security:
--   * RLS is enabled on both tables.
--   * There are NO policies for anon/authenticated roles: the Flutter app
--     never reads Supabase directly and never holds the service_role key.
--   * Only the whatsapp-bridge Edge Function accesses these tables, using the
--     service_role key server-side (RLS bypassed by design for service_role).
--   * Message content and phone numbers are stored here (relay needs them);
--     the bridge masks them in its API responses and logs.

create table if not exists public.whatsapp_conversations (
  id                  uuid primary key,
  contact_identifier  text not null unique, -- normalized wa_id (digits only)
  state               text not null default 'open'
                      check (state in ('open', 'closed')),
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now()
);

create table if not exists public.whatsapp_messages (
  id              uuid primary key,
  conversation_id uuid not null
                  references public.whatsapp_conversations (id)
                  on delete cascade,
  wamid           text not null unique, -- Meta message id (idempotency key)
  direction       text not null check (direction in ('inbound', 'outbound')),
  message_type    text not null,        -- 'text' | 'button' | ...
  content         text,                 -- body used for deterministic processing
  "from"          text,                 -- sender wa_id (inbound only)
  timestamp       bigint,               -- Meta epoch seconds
  status          text not null default 'pending'
                  check (status in ('pending', 'processed', 'sent', 'failed')),
  processed_at    timestamptz,
  created_at      timestamptz not null default now()
);

create index if not exists whatsapp_messages_conversation_id_idx
  on public.whatsapp_messages (conversation_id);
create index if not exists whatsapp_messages_wamid_idx
  on public.whatsapp_messages (wamid);
create index if not exists whatsapp_messages_inbox_idx
  on public.whatsapp_messages (direction, status, created_at);

-- RLS: bridge-only access.
alter table public.whatsapp_conversations enable row level security;
alter table public.whatsapp_messages enable row level security;

-- Intentionally NO policies: service_role (used by the bridge server-side)
-- bypasses RLS, and anon/authenticated roles get zero access.
