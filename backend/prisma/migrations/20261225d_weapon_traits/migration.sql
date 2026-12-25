-- 20261225d_weapon_traits (generated: scripts/generate-weapon-traits-migration.ts)
-- A weapon's special_effect used to be a line nothing read. Now the dice engine
-- has the trait (src/lib/game/weapon-traits.ts) and this writes the true text.
-- Run after the backend with the traits is live, otherwise the text lies again.
INSERT INTO "items" ("id", "catalog_id", "item_name", "item_type", "rarity", "item_level", "class_restriction", "base_stats", "buy_price", "sell_price", "description", "drop_chance", "image_key", "image_url", "created_at", "updated_at")
VALUES
  (gen_random_uuid(), 'ring_blind_witness', 'Blind Witness', 'ring', 'epic', 10, NULL, '{"agi":10,"luk":8}'::jsonb, 2300, 575, 'It was there. It saw nothing. It will swear to that.', 0.8, 'ring_blind_witness', 'https://gqnyozmqbhgzprsftdzp.supabase.co/storage/v1/object/public/assets/items/ring_silver.png', NOW(), NOW()),
  (gen_random_uuid(), 'wpn_ember_wand', 'Ember Wand', 'weapon', 'rare', 20, 'mage', '{"int":15,"wis":6,"vit":3}'::jsonb, 2200, 550, 'Someone put out the fire. It took this personally.', 1, 'wpn_ember_wand', 'https://gqnyozmqbhgzprsftdzp.supabase.co/storage/v1/object/public/assets/items/wpn_arcane_wand.png', NOW(), NOW()),
  (gen_random_uuid(), 'wpn_bell_ringer', 'Bell Ringer', 'weapon', 'epic', 22, 'tank', '{"str":22,"vit":13,"end":8,"luk":3}'::jsonb, 4500, 1125, 'One note. Everyone hears it once.', 0.6, 'wpn_bell_ringer', 'https://gqnyozmqbhgzprsftdzp.supabase.co/storage/v1/object/public/assets/items/wpn_training_mace.png', NOW(), NOW()),
  (gen_random_uuid(), 'wpn_gravemaker', 'Gravemaker', 'weapon', 'legendary', 30, 'tank', '{"str":37,"vit":22,"end":14,"luk":5}'::jsonb, 45000, 3750, 'Digs the hole and fills it with the same swing.', 0.2, 'wpn_gravemaker', 'https://gqnyozmqbhgzprsftdzp.supabase.co/storage/v1/object/public/assets/items/wpn_war_hammer.png', NOW(), NOW()),
  (gen_random_uuid(), 'wpn_last_argument', 'Last Argument', 'weapon', 'legendary', 40, 'tank', '{"str":46,"vit":27,"end":18,"luk":6}'::jsonb, 66000, 5500, 'Shields are an opinion.', 0.1, 'wpn_last_argument', 'https://gqnyozmqbhgzprsftdzp.supabase.co/storage/v1/object/public/assets/items/wpn_training_mace.png', NOW(), NOW())
ON CONFLICT ("catalog_id") DO NOTHING;

UPDATE "items" AS i SET "base_stats" = v.s::jsonb, "updated_at" = NOW()
FROM (VALUES
  ('brood_stopped_hour_helmet', '{"vit":21,"end":14,"int":9,"wis":5,"luk":5}'),
  ('brood_stopped_hour_chest', '{"vit":24,"end":16,"int":10,"wis":6,"luk":6}'),
  ('brood_stopped_hour_gloves', '{"vit":18,"end":12,"int":8,"wis":5,"luk":5}'),
  ('brood_stopped_hour_belt', '{"vit":18,"end":12,"int":8,"wis":5,"luk":5}'),
  ('brood_stopped_hour_boots', '{"vit":17,"end":12,"int":7,"wis":5,"luk":5}'),
  ('brood_stopped_hour_weapon', '{"int":39,"wis":19,"luk":10,"cha":6}')
) AS v(id, s)
WHERE i."catalog_id" = v.id;

UPDATE "items" AS i SET "special_effect" = v.t, "updated_at" = NOW()
FROM (VALUES
  ('wpn_flamebrand', 'Head hits burn for 10% more damage over 2 rounds'),
  ('wpn_stormbringer', 'Head hits deal 14% more damage'),
  ('wpn_excalibur', 'Head hits deal 21% more damage'),
  ('wpn_serrated_cleaver', 'Hits bleed for 4% more damage next round'),
  ('wpn_hellfire_blade', 'Head hits burn for 18% more damage over 2 rounds'),
  ('wpn_worldbreaker', 'Hits bleed for 12% more damage next round'),
  ('wpn_soulreaver', 'Heals you for 14% of the damage dealt'),
  ('wpn_dawnbreaker', 'Head hits burn for 28% more damage over 2 rounds'),
  ('wpn_ascendant_blade', 'Head hits deal 21% more damage'),
  ('wpn_bonecleaver', 'A blocked strike still deals 25% of its damage'),
  ('wpn_bell_ringer', 'A hit numbs: the enemy''s next strike is 15% weaker'),
  ('wpn_gravemaker', 'A blocked strike still deals 37% of its damage'),
  ('wpn_last_argument', 'A hit numbs: the enemy''s next strike is 22% weaker'),
  ('wpn_colossus_maul', 'A blocked strike still deals 37% of its damage'),
  ('wpn_ascendant_bulwark', 'A hit numbs: the enemy''s next strike is 22% weaker'),
  ('wpn_venom_fang', 'Hits poison for 4% more damage over 2 rounds'),
  ('wpn_gutter_kisses', 'Hits poison for 8% more damage over 2 rounds'),
  ('wpn_fey_bow', 'Head hits deal 7% more damage'),
  ('wpn_widowmakers', 'Hits poison for 8% more damage over 2 rounds'),
  ('wpn_nightreapers', 'Heals you for 14% of the damage dealt'),
  ('wpn_quiet_pair', 'Hits poison for 12% more damage over 2 rounds'),
  ('wpn_eclipse_fangs', 'Head hits deal 21% more damage'),
  ('wpn_ascendant_edge', 'Hits poison for 12% more damage over 2 rounds'),
  ('wpn_frostbite_staff', 'A hit numbs: the enemy''s next strike is 8% weaker'),
  ('wpn_void_scepter', 'A hit has a 40% chance to give 1 Focus'),
  ('wpn_nightmare_staff', 'A hit numbs: the enemy''s next strike is 15% weaker'),
  ('wpn_ember_wand', 'Head hits burn for 10% more damage over 2 rounds'),
  ('wpn_crystalcore_staff', 'A hit has a 40% chance to give 1 Focus'),
  ('wpn_captive_comet', 'A hit numbs: the enemy''s next strike is 22% weaker'),
  ('wpn_astral_codex', 'A hit has a 60% chance to give 1 Focus'),
  ('wpn_starfall_codex', 'Head hits burn for 28% more damage over 2 rounds'),
  ('wpn_ascendant_staff', 'Head hits burn for 28% more damage over 2 rounds'),
  ('brood_seven_scars_weapon', 'Hits bleed for 8% more damage next round. Set Seven Scars. 2 pieces: strikes +3%. 4: damage taken -3%. 5: after a hit you take, your next strike is 12% harder. With its weapon: 24%.'),
  ('brood_living_palisade_weapon', 'A blocked strike still deals 25% of its damage. Set Living Palisade. 2 pieces: strikes +3%. 4: damage taken -3%. 5: a block heals 4% of your health. With its weapon: 8%.'),
  ('brood_spore_whisper_weapon', 'Head hits burn for 18% more damage over 2 rounds. Set Spore Whisper. 2 pieces: strikes +3%. 4: damage taken -3%. 5: a head hit leaves spores: 7% of it again for 2 rounds. With its weapon: 14%.'),
  ('brood_rotshade_weapon', 'Hits poison for 8% more damage over 2 rounds. Set Rotshade. 2 pieces: strikes +3%. 4: damage taken -3%. 5: a leg hit leaves rot: 12% of it again for 2 rounds. With its weapon: 24%.'),
  ('brood_frozen_wrath_weapon', 'Hits bleed for 12% more damage next round. Set Frozen Wrath. 2 pieces: strikes +4%. 4: damage taken -4%. 5: two hits in a row in one place break the guard for a round. With its weapon: two rounds.'),
  ('brood_permafrost_weapon', 'A blocked strike still deals 37% of its damage. Set Permafrost. 2 pieces: strikes +4%. 4: damage taken -4%. 5: after your block the foe''s next strike is 20% weaker. With its weapon: 40%.'),
  ('brood_stopped_hour_weapon', 'Head hits burn for 28% more damage over 2 rounds. Set Stopped Hour. 2 pieces: strikes +4%. 4: damage taken -4%. 5: the first reroll of a fight costs half its Focus. With its weapon: it is free.'),
  ('brood_silent_snow_weapon', 'Hits poison for 12% more damage over 2 rounds. Set Silent Snow. 2 pieces: strikes +4%. 4: damage taken -4%. 5: you open the fight, and that strike is 25% harder. With its weapon: 50%.'),
  ('brood_black_sun_weapon', 'Hits bleed for 12% more damage next round. Set Black Sun. 2 pieces: strikes +5%. 4: damage taken -5%. 5: the less health you have, the harder you strike, up to 10%. With its weapon: 20%.'),
  ('brood_last_wall_weapon', 'A blocked strike still deals 37% of its damage. Set Last Wall. 2 pieces: strikes +5%. 4: damage taken -5%. 5: once a fight a killing strike may leave you at 1 health: 25%. With its weapon: 50%.'),
  ('brood_forgotten_name_weapon', 'Head hits burn for 28% more damage over 2 rounds. Set Forgotten Name. 2 pieces: strikes +5%. 4: damage taken -5%. 5: every second round the foe''s guard rune is silent. With its weapon: every round.'),
  ('brood_nobody_weapon', 'Hits poison for 12% more damage over 2 rounds. Set Nobody. 2 pieces: strikes +5%. 4: damage taken -5%. 5: a blocked strike slips through at half force 25% of the time. With its weapon: 50%.'),
  ('brood_skargaths_hide_weapon_warrior', 'Hits bleed for 12% more damage next round. Set Skargath''s Hide. 2 pieces: strikes +8%. 4: damage taken -8%. 5: your strikes feed you 5% of their damage. With its weapon: 10%.'),
  ('brood_skargaths_hide_weapon_tank', 'A blocked strike still deals 37% of its damage. Set Skargath''s Hide. 2 pieces: strikes +8%. 4: damage taken -8%. 5: your strikes feed you 5% of their damage. With its weapon: 10%.'),
  ('brood_skargaths_hide_weapon_mage', 'Head hits burn for 28% more damage over 2 rounds. Set Skargath''s Hide. 2 pieces: strikes +8%. 4: damage taken -8%. 5: your strikes feed you 5% of their damage. With its weapon: 10%.'),
  ('brood_skargaths_hide_weapon_rogue', 'Hits poison for 12% more damage over 2 rounds. Set Skargath''s Hide. 2 pieces: strikes +8%. 4: damage taken -8%. 5: your strikes feed you 5% of their damage. With its weapon: 10%.')
) AS v(id, t)
WHERE i."catalog_id" = v.id;
