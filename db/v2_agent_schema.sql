-- =====================================================================
-- TourisCam AI v2 — Stateful concierge agent schema (Phase A)
-- =====================================================================
-- Adds the persistence layer for the tool-calling agent:
--   tourist_profiles (long-term memory, PII plane), pending_itineraries,
--   scheduled_reminders, cameroon_transport_tariffs, cameroon_pois.
--
-- Apply:    python scripts/apply_sql.py db/v2_agent_schema.sql db/v2_agent_seed.sql
-- Rollback: python scripts/apply_sql.py db/v2_agent_schema_rollback.sql
--
-- PRIVACY (two-plane model, decided 2026-11-27):
--   The salted session_id = SHA256(SESSION_HASH_SALT + phone) remains the
--   universal key (same value used by tourist_queries / query_events and by the
--   n8n Postgres Chat Memory sessionId). Raw phone + email live ONLY on
--   tourist_profiles, pgp_sym_encrypted (key from Supabase Vault / an n8n
--   credential — NEVER in git), and only to enable proactive reminders +
--   calendar invites, gated by contact_consent. The analytics tables stay
--   hashed-only, exactly as in v1.
--
-- Idempotent: safe to re-run. Reuses v1's verification_status enum and the
-- shared set_updated_at() trigger function (redefined here so this file can be
-- applied standalone).
-- =====================================================================

create extension if not exists "pgcrypto";   -- gen_random_uuid(), pgp_sym_encrypt()

-- ---------- Shared enums ----------
-- verification_status already exists from db/schema.sql; (re)create defensively.
do $$ begin
  create type verification_status as enum
    ('verified', 'benchmark', 'estimated', 'unverified', 'unavailable');
exception when duplicate_object then null; end $$;

do $$ begin
  create type budget_tier as enum ('budget', 'mid-range', 'luxury');
exception when duplicate_object then null; end $$;

do $$ begin
  create type itinerary_status as enum
    ('pending_confirmation', 'confirmed', 'cancelled');
exception when duplicate_object then null; end $$;

do $$ begin
  create type reminder_status as enum
    ('pending', 'sent', 'failed', 'cancelled');
exception when duplicate_object then null; end $$;

-- Shared updated_at trigger (defined in db/schema.sql; repeated for standalone use).
create or replace function set_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end $$;

-- =====================================================================
-- LONG-TERM MEMORY (PII plane)
-- =====================================================================

-- PK = salted session_id hash (NOT PII). phone_enc / email_enc are
-- pgp_sym_encrypt(...) bytea blobs, readable only with the symmetric key held
-- outside git. contact_consent must be true before any proactive outreach.
create table if not exists tourist_profiles (
  session_id              text primary key,          -- SHA256(salt + phone)
  name                    text,
  preferred_language      text default 'en'
                            check (preferred_language in ('en','fr','pcm')),
  budget_tier             budget_tier default 'mid-range',
  current_city            text,
  travel_party            text
                            check (travel_party is null
                                   or travel_party in ('solo','couple','family','group')),
  dietary_or_access_notes text,
  preferences_notes       text,
  phone_enc               bytea,                     -- pgp_sym_encrypt(E.164 phone, key)
  email_enc               bytea,                     -- pgp_sym_encrypt(email, key)
  contact_consent         boolean not null default false,
  consent_at              timestamptz,
  active_itinerary_id     uuid,                      -- soft ref to pending_itineraries(id)
  created_at              timestamptz not null default now(),
  updated_at              timestamptz not null default now()
);
create index if not exists idx_profiles_city on tourist_profiles(current_city);
drop trigger if exists trg_profiles_updated on tourist_profiles;
create trigger trg_profiles_updated before update on tourist_profiles
  for each row execute function set_updated_at();

-- =====================================================================
-- STATEFUL ITINERARIES  (Draft -> Confirm -> Sync)
-- =====================================================================

create table if not exists pending_itineraries (
  id                  uuid primary key default gen_random_uuid(),
  session_id          text not null
                        references tourist_profiles(session_id) on delete cascade,
  city                text not null,
  start_date          date not null,
  end_date            date,
  itinerary_json      jsonb not null,
  status              itinerary_status not null default 'pending_confirmation',
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  constraint chk_itin_dates check (end_date is null or end_date >= start_date)
);
create index if not exists idx_pending_itin_session on pending_itineraries(session_id, status);
drop trigger if exists trg_pending_itin_updated on pending_itineraries;
create trigger trg_pending_itin_updated before update on pending_itineraries
  for each row execute function set_updated_at();

create table if not exists scheduled_reminders (
  id                      uuid primary key default gen_random_uuid(),
  session_id              text not null
                            references tourist_profiles(session_id) on delete cascade,
  itinerary_id            uuid references pending_itineraries(id) on delete set null,
  event_title             text not null,
  event_description       text,
  location_name           text,
  latitude                double precision,
  longitude               double precision,
  estimated_fare_xaf      numeric(12,2),
  scheduled_time          timestamptz not null,
  reminder_offset_minutes integer not null default 30,
  status                  reminder_status not null default 'pending',
  created_at              timestamptz not null default now(),
  updated_at              timestamptz not null default now()
);
create index if not exists idx_reminders_status_time on scheduled_reminders(status, scheduled_time);
create index if not exists idx_reminders_session on scheduled_reminders(session_id);
drop trigger if exists trg_reminders_updated on scheduled_reminders;
create trigger trg_reminders_updated before update on scheduled_reminders
  for each row execute function set_updated_at();

-- =====================================================================
-- CAMEROON REFERENCE DATA (tools: get_live_transport_fare, generate_itinerary)
-- =====================================================================

-- Transport fares (day/night XAF ranges). verification_status keeps the trust
-- label the agent surfaces; the agent must NEVER invent a fare outside this table.
create table if not exists cameroon_transport_tariffs (
  id                  uuid primary key default gen_random_uuid(),
  city                text not null,
  transport_mode      text not null
                        check (transport_mode in
                               ('moto_taxi','taxi_ramassage','taxi_depot','intercity_bus')),
  origin_zone         text,
  destination_zone    text,
  day_fare_min_xaf    integer not null,
  day_fare_max_xaf    integer not null,
  night_fare_min_xaf  integer not null,
  night_fare_max_xaf  integer not null,
  source              text,
  verification_status verification_status not null default 'benchmark',
  last_verified       date,
  notes               text,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  constraint chk_transport_fare_ranges check (
    day_fare_min_xaf   <= day_fare_max_xaf and
    night_fare_min_xaf <= night_fare_max_xaf
  ),
  -- NULLS NOT DISTINCT (PG15+) so generic rows with NULL zones stay unique/idempotent.
  constraint uq_transport_tariff unique nulls not distinct
    (city, transport_mode, origin_zone, destination_zone)
);
drop trigger if exists trg_transport_updated on cameroon_transport_tariffs;
create trigger trg_transport_updated before update on cameroon_transport_tariffs
  for each row execute function set_updated_at();

-- Curated points of interest for itinerary generation.
-- NOTE (reconciliation / tech debt): v1 already has attractions / hotels /
-- destinations (mostly placeholder, unverified). This is the curated POI source
-- the agent's generate_itinerary tool reads; consolidating the v1 placeholder
-- tables into this one (or exposing a unifying view) is deferred to later cleanup.
create table if not exists cameroon_pois (
  id                  uuid primary key default gen_random_uuid(),
  name                text not null,
  category            text not null
                        check (category in
                               ('attraction','restaurant','hotel','beach',
                                'nightlife','nature','monument','market')),
  city                text not null,
  neighborhood        text,
  latitude            double precision,
  longitude           double precision,
  price_tier          budget_tier default 'mid-range',
  approx_price_xaf    integer,
  rating              numeric(2,1),
  description         text,
  tags                text[] default '{}',
  source              text,
  verification_status verification_status not null default 'unverified',
  last_verified       date,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  constraint uq_poi unique (name, city)
);
create index if not exists idx_pois_city_cat on cameroon_pois(city, category, price_tier);
drop trigger if exists trg_pois_updated on cameroon_pois;
create trigger trg_pois_updated before update on cameroon_pois
  for each row execute function set_updated_at();

-- =====================================================================
-- NOTES
--   Short-term chat memory lives in n8n_chat_histories (managed by the n8n
--   Postgres Chat Memory node), keyed by sessionId = the salted session_id.
--   RLS: these tables hold PII (tourist_profiles) — enable RLS + policies in
--   db/policies.sql before exposing the anon key to any client.
-- =====================================================================
