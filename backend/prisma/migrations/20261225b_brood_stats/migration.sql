-- 20261225b_brood_stats
-- Stats of the tank sets, the two lower rogue sets and the lowest mage set, retuned
-- with the new gear (docs/06_game_systems/ROGUE_BALANCE_2026-12-25.md). Nobody owned
-- a set piece yet. 20261225_brood_sets already carries these numbers for a new
-- database, so there this changes nothing.
UPDATE "items" AS i SET "base_stats" = v.s::jsonb, "updated_at" = NOW()
FROM (VALUES
  ('brood_living_palisade_helmet', '{"vit":23,"end":20,"str":12}'),
  ('brood_living_palisade_chest', '{"vit":26,"end":22,"str":14}'),
  ('brood_living_palisade_gloves', '{"vit":20,"end":17,"str":11}'),
  ('brood_living_palisade_belt', '{"vit":20,"end":17,"str":11}'),
  ('brood_living_palisade_boots', '{"vit":20,"end":17,"str":10}'),
  ('brood_living_palisade_weapon', '{"str":32,"vit":20,"end":14,"luk":5}'),
  ('brood_rotshade_helmet', '{"vit":19,"agi":12,"end":10,"luk":9}'),
  ('brood_rotshade_chest', '{"vit":21,"agi":13,"end":11,"luk":10}'),
  ('brood_rotshade_gloves', '{"vit":16,"agi":10,"end":8,"luk":8}'),
  ('brood_rotshade_belt', '{"vit":16,"agi":10,"end":8,"luk":8}'),
  ('brood_rotshade_boots', '{"vit":16,"agi":10,"end":8,"luk":7}'),
  ('brood_rotshade_weapon', '{"agi":33,"luk":15,"str":7,"vit":6}'),
  ('brood_permafrost_helmet', '{"vit":27,"end":23,"str":14}'),
  ('brood_permafrost_chest', '{"vit":31,"end":27,"str":16}'),
  ('brood_permafrost_gloves', '{"vit":24,"end":20,"str":12}'),
  ('brood_permafrost_belt', '{"vit":23,"end":20,"str":12}'),
  ('brood_permafrost_boots', '{"vit":23,"end":19,"str":12}'),
  ('brood_permafrost_weapon', '{"str":39,"vit":24,"end":17,"luk":6}'),
  ('brood_silent_snow_helmet', '{"vit":21,"agi":13,"end":11,"luk":10}'),
  ('brood_silent_snow_chest', '{"vit":24,"agi":15,"end":13,"luk":11}'),
  ('brood_silent_snow_gloves', '{"vit":18,"agi":12,"end":10,"luk":9}'),
  ('brood_silent_snow_belt', '{"vit":18,"agi":11,"end":9,"luk":8}'),
  ('brood_silent_snow_boots', '{"vit":17,"agi":11,"end":9,"luk":8}'),
  ('brood_silent_snow_weapon', '{"agi":40,"luk":19,"str":9,"vit":7}'),
  ('brood_last_wall_helmet', '{"vit":29,"end":25,"str":15}'),
  ('brood_last_wall_chest', '{"vit":35,"end":30,"str":19}'),
  ('brood_last_wall_gloves', '{"vit":26,"end":23,"str":14}'),
  ('brood_last_wall_belt', '{"vit":26,"end":22,"str":13}'),
  ('brood_last_wall_boots', '{"vit":25,"end":21,"str":13}'),
  ('brood_last_wall_weapon', '{"str":45,"vit":28,"end":20,"luk":7}'),
  ('brood_spore_whisper_helmet', '{"vit":18,"end":12,"int":8,"wis":5,"luk":5}'),
  ('brood_spore_whisper_chest', '{"vit":20,"end":14,"int":8,"wis":5,"luk":5}'),
  ('brood_spore_whisper_gloves', '{"vit":15,"end":10,"int":6,"wis":4,"luk":4}'),
  ('brood_spore_whisper_belt', '{"vit":15,"end":11,"int":6,"wis":4,"luk":4}'),
  ('brood_spore_whisper_boots', '{"vit":15,"end":10,"int":6,"wis":4,"luk":4}'),
  ('brood_spore_whisper_weapon', '{"int":32,"wis":15,"luk":8,"cha":5}')
) AS v(id, s)
WHERE i."catalog_id" = v.id;
