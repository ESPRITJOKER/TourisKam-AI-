-- =====================================================================
-- TourisCam AI v2 — Phase A schema ROLLBACK
-- Reverses db/v2_agent_schema.sql.
-- Apply: python scripts/apply_sql.py db/v2_agent_schema_rollback.sql
--
-- Drops only objects introduced in Phase A. The shared verification_status
-- enum and set_updated_at() function are left intact (used by v1 tables).
-- WARNING: this drops the v2 tables and all rows in them (profiles,
-- itineraries, reminders, reference data).
-- =====================================================================

drop table if exists scheduled_reminders cascade;
drop table if exists pending_itineraries cascade;
drop table if exists tourist_profiles cascade;
drop table if exists cameroon_pois cascade;
drop table if exists cameroon_transport_tariffs cascade;

drop type if exists reminder_status;
drop type if exists itinerary_status;
drop type if exists budget_tier;
