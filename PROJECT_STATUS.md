# TOURISCAM AI STATUS

_Last updated: 2026-11-29 (v2 agent live; greetings, buttons, itinerary, reminders and chat-history repair verified ✅)_

### Latest pass (29 Nov, after the v2 upgrade log below)
- Agent `JkaZRlIWDy2oRlqB` is **published/live** at 41 nodes with 12 tools: added
  `opt_in_reminders` (explicit consent + `pgp_sym_encrypt` with `{{ $vars.PROFILE_ENC_KEY }}`)
  and `send_whatsapp_quick_replies` (Graph API `v23.0` interactive buttons via the
  existing `WhatsApp account` credential). `Normalize Message` now accepts button/list
  replies as text. `confirm_itinerary` inserts `scheduled_reminders` rows from
  `itinerary_json`. A `Polish System Prompt` node allows brief warm/travel small talk.
- Reminder cron `fkgcSD75rdb2L7jT` is now **active**; placeholders replaced with
  `{{ $vars.PROFILE_ENC_KEY }}` and phone number id `1440548959147289`. Manual test exec 44 passed.
- Throwaway `Diag Gemini` workflow `43EomINC4X6rLcDK` and temporary `Temp Gemini Probe`
  workflow `Wvt5xuaWxvrjykyQ` were **archived**.
- Generation model is now `models/gemini-3.5-flash-lite`. The current Gemini key is valid,
  but `gemini-3.8-flash` returns 503 high-demand and `gemini-2.5-flash` is retired for
  new users. Full live reply + WhatsApp delivery verified in exec `66`.
- Additional live verifications: button tap normalization + reminder opt-in (exec `72`),
  real Graph API interactive buttons (exec `87`), itinerary draft save (exec `103`),
  confirmation → two `scheduled_reminders` rows (exec `113`).
- Short greetings now use the saved profile name: `hey` with name `Nova` replied
  `Hey Nova! What would you like to do today?` (exec `141`). Rule covers hi/hello/
  hey/greetings and French/Pidgin equivalents, and overrides firstContact re-asking.
- **29 Nov — chat-history repair:** exec `455` failed with Gemini `400 Bad Request`
  because the 40-row Postgres memory window started with orphaned tool-call rows.
  Added `Repair Chat History` + `Restore Agent Input` (agent now 41 nodes) and cleared
  the affected session. Republished at `484ca1ae-d7df-4ce5-8da2-49ac5f56e787`.
  Live retest: `hey` → `Hey Nova! What would you like to do today?` (exec `463`);
  explicit `get_live_transport_fare` tool call succeeded (exec `471`).
- Still blocking: `PROFILE_ENC_KEY` is unset/null in n8n, so consent is stored but
  `phone_enc` stays NULL and cron delivery has no due rows. The temporary Meta token
  also needs replacing before go-live. See `HANDOFF.md` §7 for the checklist.

## v2 AGENT UPGRADE (current track)
Upgrading the fixed RAG pipeline into a stateful, tool-calling concierge agent.
Channel = Meta WhatsApp Cloud API; LLM = Gemini only; privacy = two-plane
(salted `session_id` hash is the universal key; raw phone/email only on
`tourist_profiles`, pgp_sym_encrypted + consent-gated).

- ✅ **Migrated** v1 workflow to new instance `touriscam.app.n8n.cloud`
  (workflow `jspEf2hg64wbNja9`, pinned-test verified).
- ✅ **Credentials created** on the instance (28 Nov): `Postgres account`
  (`postgres`), `WhatsApp account` (`whatsAppApi`, Meta), `Google Gemini(PaLM)
  Api account` (`googlePalmApi`). The last two are for the Phase B agent nodes.
- ✅ **Phase A APPLIED** (28 Nov) to live Supabase via a one-off n8n Postgres
  node using `db/v2_agent_schema.sql` + `db/v2_agent_seed.sql`. Verified counts:
  `cameroon_transport_tariffs`=13, `cameroon_pois`=6, `tourist_profiles`=0,
  `pending_itineraries`=0, `scheduled_reminders`=0. Rollback:
  `db/v2_agent_schema_rollback.sql`.
- ✅ **Phase B BUILT & pinned-tested** (28 Nov) — new workflow **TourisCam
  WhatsApp Agent** (`JkaZRlIWDy2oRlqB`, 24 nodes) on the instance. Architecture:
  Meta **WhatsApp Trigger** → Normalize → Hash Session → IF text →
  [deterministic grounding: Gemini embed → match_documents RAG + FCDO safety +
  Tariff Guard → Format Context] → Load Profile → Build System Prompt v3 →
  **AI Agent** (Gemini `models/gemini-flash-latest` + **Postgres Chat Memory**
  20-msg, keyed by the salted session_id + tools **get_live_transport_fare**,
  **update_user_profile**) → Format Answer → WhatsApp send → analytics logging.
  Non-text → bilingual text-only reply. Design refinement: RAG/FCDO/Tariff Guard
  kept DETERMINISTIC (grounding guarantee) rather than optional tools; the two
  live tools are the structured/stateful ones. Pinned test (exec 3) passed:
  routing, hash privacy, profile injection, trust-labelled context, analytics
  all correct.
- ✅ **Go-live ingress DONE (supersedes the old trigger checklist):** native
  WhatsApp Trigger was replaced by custom webhook nodes (`GET` verify + `POST`
  events) at `https://touriscam.app.n8n.cloud/webhook/touriscam-whatsapp`; the WABA
  is subscribed to the app. Production session salt is set in `Hash Session`.
  Streaming is disabled (`responseNode` responds before the agent runs).
  Model history: native `gemini-flash-latest` hung, `gemini-3.8-flash` hit 503
  high-demand after the key change, and current live model is verified
  `models/gemini-3.5-flash-lite`.
- ✅ **Phase C + D BUILT & pinned-tested** (28 Nov). Agent `JkaZRlIWDy2oRlqB`
  was expanded to **9 tools** here (added `find_places`, `emergency_and_phrase_helper`,
  `save_itinerary_draft`, `confirm_itinerary`, `send_whatsapp_location`,
  `check_weather` [Open-Meteo, keyless], `currency_rates_xaf` [open.er-api, keyless])
  + system prompt v3 (`n8n/AGENT_SYSTEM_PROMPT.txt`) covering all tools, the
  Draft→Confirm itinerary flow, and city coordinates. The latest pass brings it to
  **12 tools** (adds `opt_in_reminders`, `send_whatsapp_quick_replies`, and the existing
  `make_calendar_link` tool). New **Reminder Cron** workflow `fkgcSD75rdb2L7jT`
  (5-min Schedule → find due reminders + decrypt phone via `pgp_sym_decrypt` → send
  WhatsApp → mark sent); pinned test passed. Cron is published/active, but delivery
  remains blocked until `PROFILE_ENC_KEY` is set in n8n.
- ✅ **Calendar = link approach** (28 Nov, user-chosen): added `make_calendar_link`
  Code tool (10th agent tool) that builds a Google Calendar "add to calendar" URL
  — zero credential, zero OAuth, no email/PII. The agent sends the link after a
  confirmed itinerary; the tourist taps to save it to their own calendar. (The
  service-account/attendee-invite path was dropped as unnecessary.)
- ✅ **Reminder prerequisites implemented (supersedes the old placeholder note):**
  `opt_in_reminders` captures explicit consent and encrypted phone via an upsert;
  `confirm_itinerary` inserts `scheduled_reminders`; cron uses
  `{{ $vars.PROFILE_ENC_KEY }}` and the production phone number id, and is active.
  **Verified blocker:** `PROFILE_ENC_KEY` is currently unset/null in n8n, so
  `contact_consent` is stored but `phone_enc` is NULL. Set that variable (same key as
  any existing encrypted data), send "Yes, remind me" again, then rerun the cron.
- Deferred robustness (both workflows): dedicated error-fallback reply branch.

---

## Current Phase (v1 history)
**Day 3 IN PROGRESS — WhatsApp round-trip built (text), pending live credentials.**
The full text pipeline is built and validated as an n8n workflow (`TourisCam
WhatsApp`, id `LACeG3RxqrtB7Jwn`). It runs the same guardrailed RAG as Day 2
(embed → match_documents → gemini-flash-latest, thinking_budget=0) and logs
anonymous analytics. Live phone test is gated on the user adding 3 credentials +
wiring the Twilio Sandbox webhook. Voice notes are Phase 2.

_Day 2 COMPLETE — RAG working end-to-end._ 118 chunks embedded in Supabase;
semantic retrieval + guardrailed multilingual answers validated (EN/FR/miss-case).

## Working models (current Gemini key)
- Embedding: `gemini-embedding-001` (truncated to 768 dims via output_dimensionality).
- Generation (live v2): `gemini-3.5-flash-lite` — verified by raw probe and full
  agent/webhook/WhatsApp round-trip. `gemini-3.1-flash-lite` also succeeded in probe.
- Avoid: `gemini-3.8-flash` (503 high-demand), `gemini-3.7-flash` (503 high-demand),
  `gemini-2.5-flash` (retired/no longer available to new users on this key).
- Historical v1 note: `gemini-flash-latest` worked earlier as a THINKING model with
  `thinking_budget=0`, but the native node hung in the migrated v2 setup.

## Completed
- ✅ Git repo initialized locally and connected to `ESPRITJOKER/TourisKam-AI-` (Apache LICENSE preserved).
- ✅ Project folder structure (`db`, `knowledge/*`, `rag`, `n8n`, `dashboard`, `docs`, `scripts`).
- ✅ `.gitignore` (secrets protected) and `.env.example` (all credentials templated).
- ✅ `db/schema.sql` — all core tables (destinations, attractions, tariffs, guides, hotels, emergency_contacts, knowledge_documents+pgvector, tourist_queries, query_events), UUIDs, FKs, indexes, constraints, `updated_at` triggers, `match_documents` RPC.
- ✅ `db/seed.sql` — real, honestly-labeled data for Douala, Yaoundé, Limbe, Kribi, West Region.
- ✅ `knowledge/README.md` — verification/trust policy; example doc `knowledge/destinations/limbe.md`.
- ✅ `README.md`, `docs/architecture.md`, this tracker.

## Completed (Day 2)
- ✅ `rag/` pipeline written: `config.py`, `embed.py`, `ingest.py`, `retrieve.py`, `prompt.py`, `requirements.txt`, `README.md`.
- ✅ Guardrailed multilingual system prompt (single source of truth; will be copied into n8n Day 3).
- ✅ Knowledge docs for Douala, Yaoundé, Limbe, Kribi, Foumban.
- ✅ `db/reindex.sql`; removed embedding-less `knowledge_documents` rows from seed (ingestion now owns that table).

## Completed (validation)
- ✅ Python 3.13 installed; `rag/.venv` created; deps installed.
- ✅ Ingestion dry-run passed (5 docs, chunking OK).
- ✅ Reworked scripts to connect via **direct Postgres (psycopg2)** through the
  Supabase **Session pooler** (IPv4) — direct `db.*` host is IPv6-only.
- ✅ `db/schema.sql` + `db/seed.sql` applied to Supabase (verified: 9 tables,
  pgvector + pgcrypto extensions, `match_documents` RPC, seed rows present).

## Dataset (user-provided, 2026-09-11)
- `dataset/touriscam_dataset_final/` — curated MINTOUL/UNESCO/OSM-sourced package
  with `RAG_POLICY.md` (guardrails), CSVs (attractions, hotels, guides, heritage,
  events, practical info, sources), and consolidated RAG JSONL (113 records:
  hotel 32, heritage 20, event 16, practical 17, attraction 14, guide 14).
- `rag/ingest_dataset.py` merges both JSONL files + enriches with `sources.csv`
  (URL/authority) → `knowledge_documents`. Dry-run validated (113 records, all
  with source_url). No schema change needed.
- Note: dataset CSVs → relational tables (hotels/guides/etc. for the specialized
  tools) is a **Day 4** task; will replace the placeholder seed rows then.

## Dataset — synthetic query logs (user-provided, 2026-09-15)
- `dataset/whatsapp_visitor_query_logs.csv` — 6,200 **simulated** WhatsApp
  interactions (2026-06-01 → 2026-09-08) for the Day 5 dashboard demo. Checked:
  no duplicate ids, consistent SOS flags/site→region mapping.
- Loaded into new `demo_query_logs` table (`db/demo_query_logs.sql`) via
  `rag/load_query_logs.py` (truncate + reload). NOT in `knowledge_documents`
  (not RAG knowledge) and NOT in `query_events` (keeps real traffic clean).
- Site names reference `amenities_directory.csv`, which isn't in the repo; treat
  them as free-text labels. Drop the table once real usage data exists.

## Dataset — web scrape batch `web_2026-09-15` (✅ LOADED & LIVE, 2026-09-15)
- Scrapers in `rag/scrapers/` → `dataset/web_scrape_2026-09-15/` (see its README).
  Scrape complete: **842 records → 1,333 chunks** — Wikivoyage EN/FR 487 (901 chunks),
  OSM 196 (1,899 POIs), MINTOUL 99 (167; incl. festival calendar + news; injected
  casino/placeholder pages filtered; 17 CNI numbers scrubbed), FCDO 20 (29),
  staging CSV 40. UNESCO/TripAdvisor/Booking excluded (robots/ToS).
- All 1,333 chunks embedded via `GEMINI_INGEST_API_KEY` (OSM needed
  `--batch-size 20 --pause 35`: per-minute token limit).
- Eval (`EVAL.md`, 15 EN/FR questions, top-5): plain load crowded out official facts
  (16/75 official); with rerank 31/75 official, 68 distinct records, top-1 better on
  13/15. User approved "load all + rerank".
- ✅ Loaded: `knowledge_documents` 118 → **1,451 rows**; index rebuilt as **HNSW**;
  **`match_documents` v2 live** (authority boost + max 2 chunks/record, same signature
  as the n8n node). Verified live on Kribi / Foumban festivals / North-West safety / Lac Nyos.
- Rollback: `delete from knowledge_documents where metadata->>'batch' = 'web_2026-09-15';`
  and `python scripts/apply_sql.py db/match_documents_v1.sql` (dumped live v1).
- Known weak spot: "gorillas" query ranks the generic MINTOUL "Visiter" page above
  Campo Ma'an / Korup / Lobéké.
- Found: several MINTOUL URLs cited in `touriscam_dataset_final/sources.csv` are 404.

## Completed (demo hardening + Tariff Guard, 2026-09-15) — workflow v`9790e47e`
- ✅ Readiness check found: 0 executions ever (never live-tested), replies could exceed
  Twilio's 1,600-char limit, no safety advisory on high-risk areas, voice notes hit the
  error reply, **and a production bug: Hash Session used `$env`, which n8n Cloud blocks
  → every message would fail after replying, so nothing was ever logged.**
- ✅ Prompt v2 (`rag/prompt.py` = `n8n/SYSTEM_PROMPT.txt` = n8n node): WhatsApp
  formatting, ~900-char target, advisory rule, prefer `Tariff:` rows.
- ✅ n8n "Build Retrieval Query": unions UK FCDO "Regional risks" chunks when a high-risk
  area is named, and ≤3 `tariffs` rows on pricing intent (keywords sanitized to
  `[a-z0-9-]`). "Format Context" de-dups; "Extract Answer" converts `**bold**`, caps at
  1,500 chars, logs `tool_used=tariff_guard`. Generation 5 tries/5 s; reply 3 tries.
  New "Has Text?" branch → text-only reply + `unsupported_media` event. Salt now inline
  (redacted in repo backup).
- ✅ Tariff Guard data: `db/tariffs_v2.sql` + `rag/load_tariffs.py` → **45 real rows**
  (5 MINTOUL transport fares incl. airport day 3,500 / night 5,000 FCFA; 40 staging
  prices with confidence) — placeholders removed.
- ✅ Verified: SQL run live (airport-night taxi → tariff row; Lac Nyos → FCDO advisory;
  Musée Maritime → 3,500 FCFA); `test_workflow` runs 1–3 (text path end-to-end incl.
  logging, voice-note branch). Published.

## Completed (Day 3 — WhatsApp workflow)
- ✅ n8n Cloud connected via n8n MCP (`touriscam.app.n8n.cloud`).
- ✅ Built & validated the `TourisCam WhatsApp` workflow (19 nodes, id
  `LACeG3RxqrtB7Jwn`) — text round-trip: Twilio webhook (instant ACK) → normalize
  → Gemini embed (768) → Supabase `match_documents(embedding,5,0.5)` → format
  context w/ trust labels → Gemini generate (`thinking_budget=0`, SYSTEM_PROMPT) →
  **async** Twilio reply → SHA256 session hash → log `tourist_queries` +
  `query_events`. Graceful fallback + `response_status='error'` on any
  embed/retrieve/generate failure; retry on Gemini 503.
- ✅ Decision: HTTP Request nodes for Gemini (reuse validated request shapes +
  `thinking_budget` control), native Postgres node for retrieval/logging — not the
  LangChain Gemini/AI-Agent nodes.
- ✅ Deliverables in `n8n/`: `touriscam_whatsapp.workflow.json` (importable
  backup), `SYSTEM_PROMPT.txt` (synced with `rag/prompt.py`), `README.md` (setup +
  test script).

## Demo Readiness
- **~85%.** P0 spine complete and verified end-to-end except on a real phone:
  RAG (1,451 chunks) · hardened WhatsApp workflow (published, safety advisories,
  WhatsApp-safe replies, analytics logging fixed) · Tariff Guard (45 sourced rows) ·
  MINTOUL dashboard (runs locally, numbers verified against SQL).
- **Remaining:** user wires the Twilio Sandbox webhook + runs the 10-message phone
  test (`n8n/README.md`); voice notes stay Phase 2 (bot replies "please type your
  question"); guides/emergency tables still placeholders.

## Completed (MINTOUL dashboard, 2026-09-16)
- ✅ `dashboard/app.py` (Streamlit) + `requirements.txt` + `README.md`. Two tabs:
  **Demo (simulated)** over `demo_query_logs` (banner on every view) and **Live bot**
  over `query_events` (empty state until the phone test).
- ✅ Views: 6 KPI tiles · region × week heatmap (one-hue sequential) · top-10 sites
  (single colour, value at tip) · diverging sentiment by query type (blue↔red,
  neutral grey, negative % direct-labelled) · language split (3 validated slots,
  direct labels) · latest SOS table. One filter row (date/region/visitor type)
  scopes everything; every chart has a table view; palette is theme-aware and was
  checked with the dataviz validator in light and dark mode.
- ✅ Verified headlessly (`streamlit.testing` AppTest): 0 exceptions; KPIs match SQL
  (6,200 rows, 36.9% foreign, 97.1% resolved, 27.6% voice, 3.20 s, 126 SOS, 578
  negative, fr 3,214 / en 2,263 / pidgin 723). Run:
  `rag/.venv/Scripts/python.exe -m streamlit run dashboard/app.py` → localhost:8501.
- ⚠ `DASHBOARD_PASSWORD` is not set in `.env` — the app warns and stays open; set it
  before sharing the URL. Hosting stays local (it uses the DB password).

## Completed (Day 3 — go-live wiring, 2026-09-13)
- ✅ 3 n8n credentials created (Header Auth `x-goog-api-key`, Postgres pooler,
  Twilio API-key) and attached to all 8 nodes via MCP.
- ✅ Workflow **published/active** (activeVersionId `74a6f175…`, triggerCount 1).
  Production webhook `https://touriscam.app.n8n.cloud/webhook/touriscam-whatsapp`.

## Blocked (user actions — final gate for the live phone test)
- **Set the Twilio WhatsApp Sandbox "when a message comes in"** to the webhook
  above (POST), then **join** the sandbox from the test phone.
- (Recommended) set n8n env var `SESSION_HASH_SALT`.
- **Gemini embedding quota (2026-09-15):** free tier = 1,000 embeds/day per project,
  every chunk counts. The web-scrape embedding run used the bot key's quota for
  15 Sep → bot can't embed questions until ~08:00 WAT 16 Sep. Fixed going forward:
  `GEMINI_INGEST_API_KEY` (separate Google project, verified to have its own quota)
  is in `.env`; bulk jobs (`embed_web.py`, `eval_retrieval.py`) use only that key.
- **SECURITY: rotate Supabase DB password, Gemini key, Gemini ingest key, Twilio API
  key/secret, AND the n8n API key after the competition** — several were pasted in chat.

## Next Tasks
- Live WhatsApp test (4 cases in `n8n/README.md`) once credentials are added — after
  ~08:00 WAT 16 Sep (bot key embedding quota reset); include new-corpus questions
  (Lac Nyos, North-West safety, Foumban festivals) and check answers cite sources.
- **Phase 2:** voice-note branch (Twilio media fetch → Gemini audio transcription).
- Day 4: specialized tool tables from the dataset CSVs; Day 5: dashboard.

## Known Bugs
- Fixed 2026-09-15: Hash Session `$env` access denied on n8n Cloud (logging never ran).
- "Gorillas" query ranks the generic MINTOUL "Visiter" page above specific parks.

## Technical Debt
- Seed **guides/emergency** rows are still **placeholders marked `unverified`** (tariffs replaced 2026-09-15 with 45 sourced rows). Not used by the bot today; replace before any emergency tool is added.
- RLS policies not yet defined (`db/policies.sql` planned) — anon key must not be exposed publicly until then.

## Deployment Status
- n8n workflow deployed to n8n Cloud (inactive until credentials + Sandbox webhook
  are wired, then Activate). Dashboard hosting TBD (Streamlit local/Community Cloud).

## Priority guardrail
Protect P0: Twilio WhatsApp · n8n · AI response · Tourism RAG · Tariff tool · Supabase · Analytics · Basic dashboard.
