-- 20261225c_mage_rogue_gear
-- Two rares (L7, L20), four epics (L10-14) and a mage weapon for L30. Nearly all
-- armour below L22 was made for strength, the mage's was all WIS and no health,
-- and he had no weapon between L22 and L35.
-- Stat totals, prices and drop weights are those of the pieces already at that
-- level. Armour stays open to every class, as in the rest of the catalog.
-- image_url borrows an older picture for app builds without the new art.
INSERT INTO "items" ("id", "catalog_id", "item_name", "item_type", "rarity", "item_level", "class_restriction", "base_stats", "buy_price", "sell_price", "description", "drop_chance", "image_key", "image_url", "created_at", "updated_at")
VALUES
  (gen_random_uuid(), 'glove_inkstained', 'Inkstained Gloves', 'gloves', 'rare', 7, NULL, '{"int":5,"vit":3,"end":2}'::jsonb, 750, 188, 'The ink is older than the spells.', 1.0, 'glove_inkstained', 'https://gqnyozmqbhgzprsftdzp.supabase.co/storage/v1/object/public/assets/items/glove_assassin.png', NOW(), NOW()),
  (gen_random_uuid(), 'chest_battle_robe', 'Battle Mage''s Robe', 'chest', 'rare', 20, NULL, '{"int":11,"vit":9,"end":7}'::jsonb, 2400, 600, 'Quilted by someone who expected to be hit.', 1.0, 'chest_battle_robe', 'https://gqnyozmqbhgzprsftdzp.supabase.co/storage/v1/object/public/assets/items/chest_spiritweave.png', NOW(), NOW()),
  (gen_random_uuid(), 'chest_hedge_robe', 'Hedge Wizard''s Robe', 'chest', 'epic', 10, NULL, '{"vit":11,"int":10,"end":7}'::jsonb, 2800, 700, 'Patched by nine owners. Eight of them learned something.', 0.8, 'chest_hedge_robe', 'https://gqnyozmqbhgzprsftdzp.supabase.co/storage/v1/object/public/assets/items/chest_spiritweave.png', NOW(), NOW()),
  (gen_random_uuid(), 'glove_cutpurse', 'Cutpurse Gloves', 'gloves', 'epic', 10, NULL, '{"agi":10,"luk":5,"vit":3}'::jsonb, 2000, 500, 'The purse was light. The owner is lighter.', 0.8, 'glove_cutpurse', 'https://gqnyozmqbhgzprsftdzp.supabase.co/storage/v1/object/public/assets/items/glove_assassin.png', NOW(), NOW()),
  (gen_random_uuid(), 'legs_rooftop', 'Rooftop Leggings', 'legs', 'epic', 10, NULL, '{"agi":10,"vit":8,"end":4}'::jsonb, 2200, 550, 'The street is for people with nothing to hide.', 0.8, 'legs_rooftop', 'https://gqnyozmqbhgzprsftdzp.supabase.co/storage/v1/object/public/assets/items/legs_shadow_pants.png', NOW(), NOW()),
  (gen_random_uuid(), 'glove_cinderhand', 'Cinderhand Gloves', 'gloves', 'epic', 14, NULL, '{"int":10,"vit":6,"end":5}'::jsonb, 2800, 700, 'Burned once. Burning since.', 0.7, 'glove_cinderhand', 'https://gqnyozmqbhgzprsftdzp.supabase.co/storage/v1/object/public/assets/items/glove_assassin.png', NOW(), NOW()),
  (gen_random_uuid(), 'wpn_captive_comet', 'Captive Comet', 'weapon', 'legendary', 30, 'mage', '{"int":38,"vit":16,"wis":16,"luk":8}'::jsonb, 45000, 3750, 'It fell for a thousand years. Now it waits for the door.', 0.2, 'wpn_captive_comet', 'https://gqnyozmqbhgzprsftdzp.supabase.co/storage/v1/object/public/assets/items/wpn_crystalcore_staff.png', NOW(), NOW())
ON CONFLICT ("catalog_id") DO NOTHING;
