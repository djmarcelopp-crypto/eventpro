-- D1 — Coexistence support for the WhatsApp bridge relay.
--
-- Context: the OPPER PRO number stays in use in the WhatsApp Business App and
-- is onboarded to Cloud API through *Coexistence* (Embedded Signup with
-- `featureType: whatsapp_business_app_onboarding`). That flow makes Meta deliver
-- three webhook fields this project did not consume before:
--
--   history             -> chat history shared at onboarding. Stored in the
--                          EXISTING `whatsapp_messages` table (inbound rows with
--                          status 'processed', echo rows with status 'sent'), so
--                          no schema change is needed for it.
--   smb_message_echoes  -> messages the business sends from the phone app. Also
--                          stored in `whatsapp_messages` as outbound/'sent'.
--   smb_app_state_sync  -> the business phone address book. This is the only one
--                          that needs storage of its own, hence this migration.
--
-- Scope: relay storage only. No ERP business data is moved to Supabase, and
-- EventPRO stays local-first.
--
-- Security (identical posture to `20260827170000_whatsapp_bridge.sql`):
--   * RLS is enabled and there are NO policies for anon/authenticated: the
--     Flutter app never reads Supabase directly and never holds the
--     service_role key.
--   * Only the whatsapp-bridge Edge Function accesses this table, server-side,
--     with the service_role key (RLS bypassed by design for service_role).
--   * Contact names and phone numbers ARE stored here: the relay needs them, and
--     `syncContact` is the only writer.
--
-- Privacy note: this table mirrors the business's WhatsApp phone address book,
-- which may include people unrelated to any ERP record. Retention, purge and
-- any exposure to the app UI are deliberate open decisions — see
-- `docs/tasks/D1-WHATSAPP-BRIDGE.md` §22. Nothing reads this table yet.

create table if not exists public.whatsapp_contacts (
  id            uuid primary key,
  -- Normalized wa_id, digits only (same normalization as
  -- `whatsapp_conversations.contact_identifier`). Unique so an `add` can be
  -- applied as an upsert rather than piling up duplicates.
  phone_number  text not null unique,
  full_name     text,   -- Meta omits both names when the contact is removed
  first_name    text,
  synced_at     timestamptz not null default now()
);

-- RLS: bridge-only access.
alter table public.whatsapp_contacts enable row level security;

-- Intentionally NO policies: service_role (used by the bridge server-side)
-- bypasses RLS, and anon/authenticated roles get zero access.
