-- 20261224_dungeon_trophies
-- The items the boss cards of the first three dungeons always named and that
-- never existed. Mirrors TROPHY_ITEMS in src/lib/game/dungeon-loot.ts
-- (tests/lib/dungeon-loot.test.ts keeps the two equal).
--
-- Run it AFTER the backend that knows them is live: an older shop route would
-- put them on sale. drop_chance 0 keeps them out of the random pool, buy_price
-- is 0 because they are never sold.
INSERT INTO "items" ("id", "catalog_id", "item_name", "item_type", "rarity", "item_level", "base_stats", "sell_price", "image_key", "description", "buy_price", "drop_chance", "created_at", "updated_at")
SELECT gen_random_uuid(), v.catalog_id, v.item_name, v.item_type::"ItemType", v.rarity::"Rarity", v.item_level, v.base_stats::jsonb, v.sell_price, v.image_key, v.description, 0, 0, NOW(), NOW()
FROM (VALUES
  ('trophy_rusty_blade', 'Rusty Blade', 'weapon', 'common', 2, '{"str":3,"agi":2}', 30, 'wpn_rusty_sword', 'The golem wore it as a finger.'),
  ('trophy_venom_vial', 'Venom Vial', 'relic', 'uncommon', 3, '{"agi":2,"luk":2}', 75, 'loot-venom-vial', 'Still warm. Keep the cork in.'),
  ('trophy_bone_shield', 'Bone Shield', 'accessory', 'uncommon', 4, '{"vit":5,"end":3}', 85, 'loot-bone-shield', 'Ribs, wire and stubbornness.'),
  ('trophy_fire_scroll', 'Fire Scroll', 'relic', 'uncommon', 5, '{"int":3,"wis":2}', 95, 'loot-fire-scroll', 'The imp signed it. The signature is still burning.'),
  ('trophy_mage_wand', 'Mage Wand', 'weapon', 'rare', 6, '{"int":10,"wis":4}', 225, 'loot-mage-wand', 'Pulled out of a scarecrow that had ideas.'),
  ('trophy_arcane_scroll', 'Arcane Scroll', 'relic', 'rare', 6, '{"int":5,"wis":4,"luk":1}', 240, 'loot-arcane-scroll', 'Nobody taught the scarecrow to read. It read anyway.'),
  ('trophy_shadow_dagger', 'Shadow Dagger', 'weapon', 'rare', 7, '{"agi":9,"luk":5}', 275, 'loot-shadow-dagger', 'It arrives before the hand does.'),
  ('trophy_iron_plate', 'Iron Plate', 'chest', 'rare', 8, '{"vit":11,"end":6,"str":3}', 290, 'loot-iron-plate', 'The gatekeeper will not be needing it.'),
  ('trophy_plague_elixir', 'Plague Elixir', 'relic', 'epic', 9, '{"agi":7,"luk":6,"vit":4}', 560, 'loot-plague-elixir', 'Do not drink. Do not smell. Do not lose.'),
  ('trophy_wardens_blade', 'Warden''s Blade', 'weapon', 'epic', 10, '{"str":16,"agi":8,"luk":4}', 625, 'loot-wardens-blade', 'He taught everyone. It taught him.'),
  ('trophy_crypt_sword', 'Crypt Sword', 'weapon', 'uncommon', 11, '{"str":9,"agi":3}', 150, 'loot-crypt-sword', 'Buried with its owner. Twice.'),
  ('trophy_ghoul_hide', 'Ghoul Hide', 'chest', 'rare', 12, '{"vit":12,"end":6,"str":4}', 390, 'loot-ghoul-hide', 'Tough, warm and still a little hungry.'),
  ('trophy_wail_scroll', 'Wail Scroll', 'relic', 'uncommon', 13, '{"int":5,"wis":3}', 165, 'loot-wail-scroll', 'Read it quietly. It will not return the favour.'),
  ('trophy_knights_edge', 'Knight''s Edge', 'weapon', 'rare', 14, '{"str":14,"agi":6}', 420, 'loot-knights-edge', 'The knight fell. The edge did not.'),
  ('trophy_death_thread', 'Death Thread', 'necklace', 'rare', 15, '{"wis":6,"int":5,"vit":5}', 430, 'loot-death-thread', 'The Weaver sews with nothing else.'),
  ('trophy_wraith_blade', 'Wraith Blade', 'weapon', 'epic', 16, '{"agi":19,"luk":9,"str":8}', 840, 'loot-wraith-blade', 'You feel the cold first and the cut later.'),
  ('trophy_bone_armor', 'Bone Armor', 'chest', 'epic', 17, '{"vit":18,"end":9,"str":6}', 890, 'loot-bone-armor', 'One hundred men stand between you and the next blow.'),
  ('trophy_necrotic_tome', 'Necrotic Tome', 'relic', 'epic', 18, '{"int":12,"wis":8,"luk":3}', 820, 'loot-necrotic-tome', 'The pages turn when the room is empty.'),
  ('trophy_lich_scythe', 'Lich Scythe', 'weapon', 'legendary', 20, '{"int":33,"wis":15,"luk":10}', 2500, 'loot-lich-scythe', 'Verath harvested a kingdom with it. The field is yours now.'),
  ('trophy_ember_rune', 'Ember Rune', 'amulet', 'uncommon', 21, '{"vit":6,"str":5}', 210, 'loot-ember-rune', 'A spark that forgot to go out.'),
  ('trophy_slag_plate', 'Slag Plate', 'chest', 'rare', 22, '{"vit":15,"end":9,"str":4}', 640, 'loot-slag-plate', 'Ugly. Heavy. Works.'),
  ('trophy_hound_fang', 'Hound Fang', 'weapon', 'rare', 23, '{"agi":17,"luk":8,"str":3}', 620, 'loot-hound-fang', 'It still pulls toward the smell of blood.'),
  ('trophy_lava_scroll', 'Lava Burst Scroll', 'relic', 'uncommon', 24, '{"int":7,"wis":4}', 230, 'loot-lava-scroll', 'Written on stone. Paper kept leaving.'),
  ('trophy_obsidian_blade', 'Obsidian Blade', 'weapon', 'epic', 25, '{"str":30,"agi":13,"luk":6}', 1250, 'loot-obsidian-blade', 'Black glass with a grudge.'),
  ('trophy_magma_core', 'Magma Core', 'amulet', 'epic', 26, '{"vit":13,"str":8,"cha":6}', 1050, 'loot-magma-core', 'The worm had one heart. It beats at your throat now.'),
  ('trophy_cinder_mail', 'Cinder Mail', 'chest', 'epic', 27, '{"vit":25,"end":13,"str":8}', 1400, 'loot-cinder-mail', 'Every ring was quenched in someone.'),
  ('trophy_titan_hammer', 'Titan Hammer', 'weapon', 'epic', 28, '{"str":34,"vit":12,"end":8}', 1450, 'loot-titan-hammer', 'The mountain used it to knock.'),
  ('trophy_pyrox_greatsword', 'Pyrox Greatsword', 'weapon', 'legendary', 30, '{"str":42,"agi":16,"vit":12,"luk":8}', 3750, 'loot-pyrox-greatsword', 'The Eternal ended. This did not.')
) AS v(catalog_id, item_name, item_type, rarity, item_level, base_stats, sell_price, image_key, description)
ON CONFLICT ("catalog_id") DO NOTHING;
