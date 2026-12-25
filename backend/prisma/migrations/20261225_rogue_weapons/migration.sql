-- 20261225_rogue_weapons
-- Four rogue weapons. Between the L20 rare Feywisp Bow and the L44 Eclipse Fangs
-- a rogue had no weapon of his own, while a warrior had an epic at 10 and 22 and
-- legendaries at 15, 30 and 40. Prices, drop weights and stat totals are those of
-- the warrior weapon of the same level. image_url borrows Venom Fang for app
-- builds that do not carry the new art yet.
INSERT INTO "items" ("id", "catalog_id", "item_name", "item_type", "rarity", "item_level", "class_restriction", "base_stats", "buy_price", "sell_price", "description", "drop_chance", "image_key", "image_url", "created_at", "updated_at")
VALUES
  (gen_random_uuid(), 'wpn_gutter_kisses', 'Gutter Kisses', 'weapon', 'epic', 10, 'rogue', '{"agi":16,"luk":7,"str":3,"vit":2}'::jsonb, 2500, 625, 'Two quick ones, and the alley is yours.', 0.8, 'wpn_gutter_kisses', 'https://gqnyozmqbhgzprsftdzp.supabase.co/storage/v1/object/public/assets/items/wpn_venom_fang.png', NOW(), NOW()),
  (gen_random_uuid(), 'wpn_widowmakers', 'Widowmakers', 'weapon', 'epic', 22, 'rogue', '{"agi":28,"luk":11,"str":4,"vit":3}'::jsonb, 4500, 1125, 'A matched pair. The marriages were not.', 0.6, 'wpn_widowmakers', 'https://gqnyozmqbhgzprsftdzp.supabase.co/storage/v1/object/public/assets/items/wpn_venom_fang.png', NOW(), NOW()),
  (gen_random_uuid(), 'wpn_nightreapers', 'Nightreapers', 'weapon', 'legendary', 30, 'rogue', '{"agi":41,"luk":20,"str":9,"vit":8}'::jsonb, 45000, 3750, 'They take the harvest while the field sleeps.', 0.2, 'wpn_nightreapers', 'https://gqnyozmqbhgzprsftdzp.supabase.co/storage/v1/object/public/assets/items/wpn_venom_fang.png', NOW(), NOW()),
  (gen_random_uuid(), 'wpn_quiet_pair', 'The Quiet Pair', 'weapon', 'legendary', 40, 'rogue', '{"agi":51,"luk":25,"str":12,"vit":9}'::jsonb, 66000, 5500, 'Nobody who heard them has said so.', 0.1, 'wpn_quiet_pair', 'https://gqnyozmqbhgzprsftdzp.supabase.co/storage/v1/object/public/assets/items/wpn_venom_fang.png', NOW(), NOW())
ON CONFLICT ("catalog_id") DO NOTHING;
