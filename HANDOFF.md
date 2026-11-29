# TourisCam AI — v2 Agent Handoff (for opencode)

_Last updated: 2026-11-29 after chat-history repair, republish and live retest._

## 1. What this is
TourisCam AI = a multilingual (EN/FR/Cameroon Pidgin) WhatsApp tourism concierge for Cameroon.
v1 was a fixed RAG pipeline; v2 is a **stateful, tool-calling AI agent** on n8n Cloud.

- Repo: `/home/thementalist/Desktop/touriscam ai ` (NOTE: trailing space in dir name — always quote).
  Git remote `https://github.com/ESPRITJOKER/TourisKam-AI-.git`, branch `main`.
  Pushed commits: `67a68c3` (v2 schema/seed/prompt + migration status), `a954fd0` (README for v2 agent), `1d46333` (final handoff/cleanup docs), `1e48fa2` (personalised greetings).
- n8n instance: `https://touriscam.app.n8n.cloud` (managed via the official n8n MCP).
- n8n MCP config was added locally in `opencode.json` (project-scoped, untracked at last check).

## 2. Key IDs
- **Agent workflow:** `JkaZRlIWDy2oRlqB` ("TourisCam WhatsApp Agent") — live bot, 41 nodes.
  Published version after this pass: `484ca1ae-d7df-4ce5-8da2-49ac5f56e787`
  (previous live version `d87e2276-9b33-47e7-a05d-d3cd492bb96d`).
- **Reminder cron workflow:** `fkgcSD75rdb2L7jT` ("TourisCam Reminder Cron") — now **active**, 5 nodes.
  Published version: `17b04dec-93de-47cc-9248-350ea19f3564`. Manual test execution `44` succeeded.
- **Diagnostic workflows:** `43EomINC4X6rLcDK` ("Diag Gemini") and `Wvt5xuaWxvrjykyQ` ("Temp Gemini Probe") — both **archived**; neither is part of the bot.
- n8n credentials (names/types/ids): `Postgres account` postgres `PB2N5gZCM92Wd5qb`; `Google Gemini(PaLM) Api account` googlePalmApi `hEUYnBUdr89t5B1c`; `WhatsApp account` whatsAppApi `UUZqXKLKVt4adK11`; `WhatsApp OAuth account` whatsAppTriggerApi `jhZDbeIjpnYMK5bD` (unused — native trigger was removed).

## 3. Meta / WhatsApp Cloud API (live, with caveats)
- App "TourisKam AI" App ID `1534656391795990`; WABA ID `1521340909839849`.
- Test number `+1 555-166-2583`, phone_number_id `1440548959147289` (name_status AVAILABLE_WITHOUT_REVIEW). Registered on Cloud API (2FA PIN held by user).
- Business profile: TourisCam profile picture (`assets/touriscam_profile_640.png`) + About/description/vertical=TRAVEL set.
- Allowed test recipient / the user's phone: `237679536267` (dev mode — only added numbers work).
- **Inbound webhook (custom, replaces native trigger):** callback URL `https://touriscam.app.n8n.cloud/webhook/touriscam-whatsapp`, verify token `touriscam-verify-7G2k`, subscribed field `messages`. The app is subscribed to the WABA via `POST /{WABA}/subscribed_apps`.
- ⚠️ **Tokens:** all Graph API calls so far used TEMPORARY tokens pasted in chat (stale/compromised). The user MUST put a **permanent System User token** (scopes `whatsapp_business_messaging` + `whatsapp_business_management`) into the `WhatsApp account` credential, or outbound replies die in ~24h.
- ⚠️ A GitHub PAT was exposed in chat and used for a push; the user was told to revoke it at `https://github.com/settings/tokens`. Do not repeat or commit any token value.

## 4. Database (Supabase Postgres + pgvector)
- Accessed only via the `Postgres account` n8n credential (Session pooler). Phase A schema+seed APPLIED & verified: tables `tourist_profiles, pending_itineraries, scheduled_reminders, cameroon_transport_tariffs(13 rows), cameroon_pois(6 rows)` + enums. Files: `db/v2_agent_schema.sql`, `db/v2_agent_seed.sql`, `db/v2_agent_schema_rollback.sql`.
- v1 tables still used: `knowledge_documents` (+`match_documents` RPC, 1451 chunks), `tariffs`, `emergency_contacts`, `tourist_queries`, `query_events`, `destinations/attractions/guides/hotels`.
- Privacy = two-plane: `session_id = SHA256(<salt> + phone)` is the universal key (chat memory + analytics + profile PK). Raw phone/email only on `tourist_profiles` as pgp_sym_encrypted (consent-gated). Salt is set in the agent's "Hash Session" node (not in git).
- Reminder encryption now uses the n8n variable **`PROFILE_ENC_KEY`**, referenced as `{{ $vars.PROFILE_ENC_KEY }}` in both `opt_in_reminders` (agent) and `Find Due Reminders` (cron). **VERIFIED 2026-11-28:** the variable is currently unset/null — `pgp_sym_encrypt(..., $vars.PROFILE_ENC_KEY)` returns NULL, so `contact_consent` is stored but `phone_enc` stays NULL. The user must set the variable before reminders can deliver.

## 5. Agent workflow architecture (JkaZRlIWDy2oRlqB, 41 nodes)
Webhook Verify (GET→Respond Challenge echoes hub.challenge) / Webhook Events (POST→Respond OK 200→Extract Payload) → **Normalize Message** (now also reads interactive button/list replies) → **Hash Session** (salted session_id) → **Has Text?** →
[Grounding, deterministic: **Gemini Embed Query** → **Build Retrieval Query** (match_documents + FCDO safety + Tariff Guard) → **Retrieve Documents** → **Format Context**] →
**Load Profile** → **Build System Prompt** → **Polish System Prompt** (adds opt-in/quick-reply tool instructions + warmer STYLE at runtime) → **Repair Chat History** (deletes leading orphaned Tool/AI rows from the last-40-row memory window; `alwaysOutputData`) → **Restore Agent Input** (hands the original prompt/item to the agent) → **TourisCam Agent** (`@n8n/n8n-nodes-langchain.agent` v3.1) → **Format Answer** → **Send WhatsApp Reply** → analytics (Build Tourist Query Row → Log Tourist Query → Build Event Row → Log Query Event). Non-text → Send Text-Only Reply → unsupported event.
Agent subnodes: model **Gemini Flash** (`models/gemini-3.5-flash-lite` — 3.8 Flash returns 503 high-demand, 2.5 Flash is retired for this key), memory **Chat Memory** (20-msg Postgres), and **12 tools**:
`get_live_transport_fare`, `update_user_profile`, `find_places`, `emergency_and_phrase_helper`, `save_itinerary_draft`, `confirm_itinerary`, `opt_in_reminders`, `send_whatsapp_quick_replies`, `send_whatsapp_location`, `check_weather`, `currency_rates_xaf`, `make_calendar_link`.

## 6. What changed in this pass
1. **Cleanup:** archived throwaway `Diag Gemini` workflow.
2. **Warmth / small talk:** `Polish System Prompt` node amends STYLE to allow brief human greetings and travel-related small talk while staying under 900 characters; `update_user_profile` still silent.
3. **Gemini fix:** the new key is valid (models endpoint 200), but `gemini-3.8-flash` returns 503 high-demand and `gemini-2.5-flash` is retired for new users. Switched `Gemini Flash` to `models/gemini-3.5-flash-lite`, verified with a raw generateContent probe, published, and confirmed a full live reply + WhatsApp delivery (exec `66`).
4. **Reminders:**
   - `opt_in_reminders` encrypts the sender's number with `pgp_sym_encrypt` and sets `contact_consent=true` / `consent_at` only after explicit agreement. It is now an **upsert**, so it works even when no profile row exists.
   - `save_itinerary_draft` now ensures a `tourist_profiles` row exists first (FK fix — previous version failed with "Key ... is not present in table tourist_profiles"). Verified: draft saved, exec `103`.
   - `confirm_itinerary` inserts `scheduled_reminders` rows from `itinerary_json` and casts the jsonb day ordinality to `int` (previous `date + bigint` error). Verified: two reminder rows created for Kribi Beach and Chutes de la Lobé, exec `113`.
   - Cron decrypts with `{{ $vars.PROFILE_ENC_KEY }}`; `Send Reminder` uses phone number id `1440548959147289`. Cron is published/active.
5. **Interactive quick replies:** `send_whatsapp_quick_replies` posts a WhatsApp `interactive` button payload to Graph API `v23.0/{phone_number_id}/messages`. **Important:** v23 requires `action.buttons[].reply.{id,title}` (a flat `id` is rejected with "Unexpected key id"). Verified by sending real buttons to the test number (exec `87`). `Normalize Message` reads `interactive.button_reply`, `interactive.list_reply` and legacy `button.text` as text — verified by a simulated button tap in exec `72`.
6. **Greeting personalisation:** `Polish System Prompt` now adds a `GREETINGS WITH A SAVED NAME` rule. A standalone short greeting (hi/hello/hey/greetings, bonjour/salut/bonsoir, etc.) uses the exact name from `TOURIST PROFILE`, asks what the traveller wants to do today, and does not re-ask for the name even when `firstContact=true`. Verified live: profile name `Nova`, message `hey` → `Hey Nova! What would you like to do today?` (exec `141`).
7. **Chat-history repair (29 Nov):** exec `455` failed at Gemini with `400 Bad Request: function call turn must come immediately after a user turn or after a function response turn`. Root cause: Postgres chat memory loads the last 40 rows; that window began with a `ToolMessage`/`AIMessage` tool-call pair whose originating human turn was outside the window. Added `Repair Chat History` (parameterised Postgres `DELETE`) before the agent to delete leading non-`human` rows in that 40-row window, plus `Restore Agent Input` so the agent still receives `$json.systemPrompt`/`$json.userText`. Cleared the affected session (`e6f4ddd…d429`, rows 37–40 then 33–34) and republished. Verified: `hey` → `Hey Nova! What would you like to do today?` (exec `463`), and an explicit `get_live_transport_fare` tool call completed successfully (exec `471`) with no ordering error.

Prompt source of truth: `n8n/AGENT_SYSTEM_PROMPT.txt` (updated to match the runtime prompt).

## 7. Current blockers / next checks
1. **n8n variable `PROFILE_ENC_KEY` (hard blocker for reminder delivery):** create it in the n8n instance/project variables UI with the same key used for any existing encrypted data. Verified unset: `contact_consent` is saved but `phone_enc` is NULL, so `Find Due Reminders` returns no rows. After setting it, send "Yes, remind me" again to re-encrypt the number, then run the cron.
2. **Permanent Meta token:** replace the temporary token in `WhatsApp account` before go-live.
3. **Repo:** the handoff/status edits for the chat-history repair are local and **not yet committed/pushed**. Ask before committing. Do not commit `.env`, `PROFILE_ENC_KEY`, any Meta token or any GitHub PAT.
4. **GitHub PAT revocation:** the user was told to revoke the PAT exposed earlier in chat at `https://github.com/settings/tokens`; confirmation is still pending.
5. **Stuck test executions:** a few manual/synthetic webhook runs (`46`, `64`, `65`, `71`) remain "running" at the webhook node. They do not block production runs, but can be cancelled in the n8n executions UI.
6. **Temp workflow:** `Wvt5xuaWxvrjykyQ` has been archived after diagnostics.

## 8. How to test end-to-end without the user
POST a Meta-shaped payload to the webhook (drives a real run that replies to 237679536267):
```
curl -X POST https://touriscam.app.n8n.cloud/webhook/touriscam-whatsapp -H 'Content-Type: application/json' \
 -d '{"object":"whatsapp_business_account","entry":[{"id":"1521340909839849","changes":[{"field":"messages","value":{"messaging_product":"whatsapp","metadata":{"display_phone_number":"15551662583","phone_number_id":"1440548959147289"},"contacts":[{"profile":{"name":"Nova"},"wa_id":"237679536267"}],"messages":[{"from":"237679536267","id":"wamid.t1","timestamp":"1","type":"text","text":{"body":"hello"}}]}}]}]}'
```
For a button tap, use `type:"interactive"` with `interactive.type:"button_reply"` and `interactive.button_reply.title` set to the button title. To exercise a tool after the history repair, send `Use your get_live_transport_fare tool for Douala taxi prices.` and check that `get_live_transport_fare` runs with no Gemini ordering error (exec `471`).
Then read executions (`search_workflow_executions` / `get_workflow_execution` with `includeData`). n8n Cloud only flushes node data at completion, so a "running" status with empty runData tells you nothing mid-run.
