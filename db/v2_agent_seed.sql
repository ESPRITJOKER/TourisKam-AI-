-- =====================================================================
-- TourisCam AI v2 — Phase A seed data
-- Baseline Cameroon transport fares + a starter set of curated POIs so the
-- agent's get_live_transport_fare and generate_itinerary tools can be tested
-- immediately. Idempotent (ON CONFLICT DO NOTHING on natural keys).
--
-- Trust labels are honest: fares are 'benchmark' (indicative ranges, not an
-- official tariff); POIs are 'benchmark' because the places are real but the
-- GPS coordinates here are APPROXIMATE and must be verified before production
-- (they drive the WhatsApp location pins).
-- Apply AFTER db/v2_agent_schema.sql.
-- =====================================================================

-- ---------- Transport fares (XAF, per trip unless noted) ----------
-- Source ranges from the v2 spec draft; city-wide generic rows (zones NULL).
insert into cameroon_transport_tariffs
  (city, transport_mode, origin_zone, destination_zone,
   day_fare_min_xaf, day_fare_max_xaf, night_fare_min_xaf, night_fare_max_xaf,
   source, verification_status, notes)
values
  ('Douala',   'moto_taxi',      null, null, 200,  500,  300,  700,  'seed:v2 spec', 'benchmark', 'Benskin/okada; agree fare before boarding'),
  ('Douala',   'taxi_ramassage', null, null, 300,  350,  400,  400,  'seed:v2 spec', 'benchmark', 'Shared yellow taxi, course normale'),
  ('Douala',   'taxi_depot',     null, null, 2500, 3500, 3500, 5000, 'seed:v2 spec', 'benchmark', 'Private hire (dépôt), whole-car'),
  ('Yaoundé',  'moto_taxi',      null, null, 200,  500,  300,  700,  'seed:v2 spec', 'benchmark', 'Agree fare before boarding'),
  ('Yaoundé',  'taxi_ramassage', null, null, 300,  350,  400,  400,  'seed:v2 spec', 'benchmark', 'Shared yellow taxi, course normale'),
  ('Yaoundé',  'taxi_depot',     null, null, 2500, 3500, 3500, 5000, 'seed:v2 spec', 'benchmark', 'Private hire (dépôt), whole-car'),
  ('Kribi',    'moto_taxi',      null, null, 200,  500,  300,  700,  'seed:v2 spec', 'benchmark', 'Agree fare before boarding'),
  ('Kribi',    'taxi_ramassage', null, null, 300,  350,  400,  400,  'seed:v2 spec', 'benchmark', 'Shared taxi'),
  ('Kribi',    'taxi_depot',     null, null, 2500, 3500, 3500, 5000, 'seed:v2 spec', 'benchmark', 'Private hire (dépôt)'),
  ('Limbe',    'moto_taxi',      null, null, 200,  500,  300,  700,  'seed:v2 spec', 'benchmark', 'Agree fare before boarding'),
  ('Limbe',    'taxi_ramassage', null, null, 300,  350,  400,  400,  'seed:v2 spec', 'benchmark', 'Shared taxi'),
  ('Limbe',    'taxi_depot',     null, null, 2500, 3500, 3500, 5000, 'seed:v2 spec', 'benchmark', 'Private hire (dépôt)'),
  ('Douala',   'intercity_bus',  'Douala', 'Yaoundé', 3500, 6000, 3500, 6000, 'seed:v2 spec', 'benchmark', 'Finexs / Touristique VIP coaches')
on conflict (city, transport_mode, origin_zone, destination_zone) do nothing;

-- ---------- Curated POIs (coordinates APPROXIMATE — verify before production) ----------
insert into cameroon_pois
  (name, category, city, neighborhood, latitude, longitude,
   price_tier, approx_price_xaf, description, tags, source, verification_status)
values
  ('Chutes de la Lobé',            'nature',   'Kribi',    null, 2.8610, 9.8850,
     'budget',    0,    'Rare waterfalls that drop straight into the Atlantic, just south of Kribi.',
     array['waterfall','coast','nature','photo'], 'seed:v2', 'benchmark'),
  ('Kribi Beach (Plage de Kribi)', 'beach',    'Kribi',    null, 2.9400, 9.9070,
     'budget',    0,    'Long palm-fringed sandy beach, calm water, fresh grilled fish nearby.',
     array['beach','swimming','seafood'], 'seed:v2', 'benchmark'),
  ('Monument de la Réunification', 'monument', 'Yaoundé',  null, 3.8660, 11.5160,
     'budget',    1000, 'Iconic spiral monument marking Cameroon''s 1961 reunification.',
     array['monument','history','photo'], 'seed:v2', 'benchmark'),
  ('Musée Maritime de Douala',     'monument', 'Douala',   'Bonanjo', 4.0450, 9.6900,
     'budget',    3500, 'Maritime museum tracing the port city''s seafaring history.',
     array['museum','history','indoor'], 'seed:v2', 'benchmark'),
  ('Limbe Botanic Garden',         'nature',   'Limbe',    null, 4.0160, 9.2120,
     'budget',    2000, 'Historic coastal botanic garden founded in 1892, shaded riverside trails.',
     array['garden','nature','walk','family'], 'seed:v2', 'benchmark'),
  ('Down Beach (Limbe)',           'beach',    'Limbe',    null, 4.0190, 9.2050,
     'budget',    0,    'Black volcanic-sand beach below Mt Cameroon with fishing boats and fish market.',
     array['beach','volcanic-sand','seafood'], 'seed:v2', 'benchmark')
on conflict (name, city) do nothing;
