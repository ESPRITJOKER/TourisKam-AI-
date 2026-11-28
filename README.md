# TourisCam AI 🇨🇲

**An autonomous multilingual tourism concierge for Cameroon, operating through WhatsApp.**

TourisCam AI helps tourists discover destinations, check verified/benchmark
prices, find certified guides, and get emergency information — in **French,
English, and Cameroon Pidgin**, by text. It remembers the conversation, can
draft and confirm itineraries, sends map pins and calendar links, and schedules
reminders. At the institutional level, it gives MINTOUL anonymous tourism
intelligence (popular destinations, visitor interests, language distribution,
demand trends).

> Current track: **v2 stateful tool-calling agent** (last updated 2026-11-28).
> The original fixed-pipeline v1 demo is still documented in
> [`n8n/README.md`](./n8n/README.md) and [`PROJECT_STATUS.md`](./PROJECT_STATUS.md).

## What makes it different

Not "ChatGPT on WhatsApp." The value is:
**WhatsApp + Cameroon tourism knowledge + verified information + specialized
tourism tools + multilingual interaction + institutional tourism intelligence.**

The v2 agent adds state and tools without giving up grounding: retrieval,
safety advisories and tariff lookup stay **deterministic** (they are assembled
before the LLM is called), while the agent handles memory, structured actions
and personalisation. Privacy uses a **two-plane model**: hashed `session_id`
everywhere, raw PII only in an encrypted, consent-gated profile table.

## Architecture

```
Tourist → Meta WhatsApp Cloud API → n8n WhatsApp Trigger → Normalize → Hash Session
       → deterministic grounding:
           Gemini embed → match_documents RAG → FCDO safety → Tariff Guard
       → Format Context → Load Profile → Build System Prompt
       → AI Agent (Gemini + Postgres Chat Memory + 10 tools)
       → Format Answer → WhatsApp send → anonymous analytics

                        └→ tourist_profiles / pending_itineraries /
                           scheduled_reminders → Reminder Cron → WhatsApp
```

| Layer | Choice |
|---|---|
| Messaging | Meta WhatsApp Cloud API (v1 demo: Twilio WhatsApp Sandbox) |
| Orchestration | n8n Cloud — `touriscam.app.n8n.cloud` |
| Database + vectors | Supabase Postgres + pgvector + pgcrypto |
| LLM + embeddings | Google Gemini (`gemini-flash-latest`, `gemini-embedding-001`) |
| Agent memory | n8n Postgres Chat Memory (20 messages, keyed by salted `session_id`) |
| Dashboard | Streamlit (MINTOUL) |
| VCS | Git / GitHub |

## Agent tools

The agent calls these instead of guessing facts:

1. **get_live_transport_fare(city)** — benchmark moto-taxi, shared taxi, depot
   taxi and intercity bus fares (day/night XAF ranges + trust label).
2. **find_places(city)** — curated points of interest, coordinates and price tier.
3. **save_itinerary_draft / confirm_itinerary** — Draft → Confirm itinerary flow.
4. **make_calendar_link** — Google Calendar "add to calendar" URL; the traveller
   saves events to their own calendar (no OAuth, no email/PII).
5. **send_whatsapp_location(latitude, longitude)** — WhatsApp map pin.
6. **check_weather(latitude, longitude)** — current weather + 3-day forecast
   (Open-Meteo, keyless).
7. **currency_rates_xaf()** — live XAF FX rates (open.er-api, keyless).
8. **emergency_and_phrase_helper(place)** — verified emergency contacts.
9. **update_user_profile(profile_json)** — silently remembers durable facts
   (name, language, budget, city, party, preferences).

Grounding is **not** delegated to the agent: RAG, FCDO safety advisories and
Tariff Guard run before the system prompt is built. See
[`n8n/AGENT_SYSTEM_PROMPT.txt`](./n8n/AGENT_SYSTEM_PROMPT.txt) for the full
tool contract.

## Privacy

- The salted hash `SHA256(SESSION_HASH_SALT + phone)` is the universal key for
  analytics (`tourist_queries`, `query_events`) and chat memory. Raw phone
  numbers never enter those tables.
- Raw phone/email live **only** on `tourist_profiles`, encrypted with
  `pgp_sym_encrypt` (`PROFILE_ENC_KEY`), and are used only for consent-gated
  reminders.
- The real salt and encryption key must be set in n8n / Supabase Vault — never
  in git. `.env.example` contains placeholders only.

## Repository layout

```
db/          SQL schema, seed data, RPC functions
             (schema.sql/seed.sql for v1; v2_agent_schema.sql,
              v2_agent_seed.sql, v2_agent_schema_rollback.sql for v2)
knowledge/   RAG source documents (see knowledge/README.md for the trust policy)
rag/         ingestion + retrieval scripts
n8n/         exported v1 workflow, agent system prompt, workflow docs
dashboard/   Streamlit MINTOUL dashboard
docs/        architecture, diagrams, competition dossier
scripts/     utilities (apply_sql.py)
```

## Setup

1. Copy `.env.example` → `.env` and fill in credentials.
   Get a free Gemini key at <https://aistudio.google.com/app/apikey>.
2. In the Supabase SQL editor, run `db/schema.sql`, then `db/seed.sql`.
3. Apply the v2 agent tables:
   ```bash
   python scripts/apply_sql.py db/v2_agent_schema.sql db/v2_agent_seed.sql
   ```
   Rollback with `python scripts/apply_sql.py db/v2_agent_schema_rollback.sql`.
4. Run RAG ingestion to populate embeddings (see [`rag/README.md`](./rag/README.md)).
5. In n8n Cloud, create the credentials referenced by name:
   `Postgres account`, `WhatsApp account` (Meta), `Google Gemini(PaLM) Api
   account`, and `whatsAppTriggerApi` (Meta App Client ID + Secret, for the
   WhatsApp Trigger node).
6. Replace the `<SESSION_HASH_SALT>`, `<PROFILE_ENC_KEY>` and
   `<WHATSAPP_PHONE_NUMBER_ID>` placeholders in the live workflows with real
   values, then activate them. n8n Cloud blocks `$env` inside nodes.

## Live workflows

| Workflow | ID | Purpose |
|---|---|---|
| TourisCam WhatsApp Agent | `JkaZRlIWDy2oRlqB` | v2 agent: grounded, stateful, 10 tools |
| Reminder Cron | `fkgcSD75rdb2L7jT` | 5-min schedule → decrypt phone → WhatsApp → mark sent |
| TourisCam WhatsApp (v1 demo) | `jspEf2hg64wbNja9` | fixed RAG pipeline, Twilio sandbox |

## Go-live checklist

- [ ] Attach `whatsAppTriggerApi` to the WhatsApp Trigger node.
- [ ] Replace the salt / encryption key / phone-number-ID placeholders.
- [ ] Activate both workflows (n8n registers the Meta webhook automatically).
- [ ] Message the business number and test EN / FR / Pidgin, tariffs, itinerary
      confirmation, calendar link and reminder capture.
- [ ] Reminders need `contact_consent` + phone captured into `tourist_profiles`
      and rows inserted into `scheduled_reminders` by `confirm_itinerary`.

## Security

Secrets live only in `.env` (git-ignored), n8n credentials, or Supabase Vault.
The Supabase **service role key** is used only by n8n/scripts and is **never**
exposed to any frontend. See `.env.example` for the full list. Rotate API keys
and database passwords after the competition.

## Status

See [`PROJECT_STATUS.md`](./PROJECT_STATUS.md) for the v2 upgrade log and the
v1 history, and [`n8n/README.md`](./n8n/README.md) for workflow-level details.

## License

Apache-2.0 — see [`LICENSE`](./LICENSE).
