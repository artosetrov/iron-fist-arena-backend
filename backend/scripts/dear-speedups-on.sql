-- What speeds the game up is insanely dear (Art, 2026-12-31). ECONOMY_RULES R8.2.
--
-- NOT a migration: run by hand, and only once the app that asks before a refill
-- (GET /api/stamina/refill, `expected_cost`) is the one players have. Older apps
-- show the day's first price only and pay that for every refill.
-- The servers read it within five minutes. Off again: dear-speedups-off.sql.
INSERT INTO "game_config" ("key", "value", "category", "description", "updated_at", "updated_by") VALUES
  ('gem_costs.stamina_refill',                       '200',          'economy', 'First stamina refill of the day, gems', now(), 'dear-speedups'),
  ('stamina_refill_dr.cost_multipliers',             '[1, 2, 4, 8]', 'economy', '200 / 400 / 800 / 1600 gems',           now(), 'dear-speedups'),
  ('dungeon_laps.wake_gems',                         '150',          'economy', 'Wake a cleared dungeon, gems',          now(), 'dear-speedups'),
  ('stamina_potion_dr.daily_cap',                    '1',            'economy', 'Stamina potions drunk a day',           now(), 'dear-speedups'),
  ('consumable.price.stamina_potion_small',          '1500',         'economy', 'Gold',                                  now(), 'dear-speedups'),
  ('consumable.price.stamina_potion_medium',         '3000',         'economy', 'Gold',                                  now(), 'dear-speedups'),
  ('consumable.price.stamina_potion_large',          '8000',         'economy', 'Gold',                                  now(), 'dear-speedups'),
  ('consumable.price.stamina_potion_large_again',    '8000',         'economy', 'Gold',                                  now(), 'dear-speedups')
ON CONFLICT ("key") DO UPDATE SET "value" = EXCLUDED."value", "updated_at" = now(), "updated_by" = EXCLUDED."updated_by";
