-- 20261227d_warrior_sustain
-- Against late dungeon bosses a warrior healed himself 30% of every strike and
-- won 91-95% where a rogue won 56-63%. Half of Sanctified's life steal becomes
-- damage reduction in Retribution: level in the arena, closer in the dungeons.
-- Why and the numbers: docs/06_game_systems/WARRIOR_ROGUE_VS_BOSSES_2026-12-27.md.
-- Values only, idempotent. Run BEFORE the deploy: it opens a new tree cache
-- (passives:tree:v9), which must fill with these numbers.
UPDATE "passive_nodes" AS n
   SET "bonus_type" = v.bonus_type::"PassiveBonusType",
       "bonus_value" = v.bonus_value,
       "description" = v.description
  FROM (VALUES
  ('warrior.crus.sanctified', 'lifesteal', 5, '+5%/+10%/+15% Life Steal'),
  ('warrior.crus.retribution', 'damage_reduction', 5, '+5%/+10%/+15% Damage Reduction')
  ) AS v(node_key, bonus_type, bonus_value, description)
 WHERE n."node_key" = v.node_key;
