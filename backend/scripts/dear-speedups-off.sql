-- Back to the code's own prices. Takes away only what dear-speedups-on.sql set:
-- a figure changed since in the admin panel stays.
DELETE FROM "game_config" WHERE "updated_by" = 'dear-speedups' AND "key" IN (
  'gem_costs.stamina_refill', 'stamina_refill_dr.cost_multipliers', 'dungeon_laps.wake_gems',
  'stamina_potion_dr.daily_cap', 'consumable.price.stamina_potion_small', 'consumable.price.stamina_potion_medium',
  'consumable.price.stamina_potion_large', 'consumable.price.stamina_potion_large_again'
);
