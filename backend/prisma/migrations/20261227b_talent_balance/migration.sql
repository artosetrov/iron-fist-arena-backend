-- 20261227b_talent_balance
-- Talents level the classes: with talents on, a tank won 66% of his fights and
-- a warrior 41%; now all four stand at about 50%. No node gives cooldown
-- reduction any more (dice fights have no cooldowns).
-- Why and the numbers: docs/06_game_systems/TALENT_BALANCE_2026-12-27.md.
-- Values only: tree, costs, runes and learned ranks stay. Idempotent. The server
-- reads both the old and the new values, but run this BEFORE the deploy: the deploy opens
-- a new tree cache (passives:tree:v8), and it must fill with these numbers. Stored Max HP of a hero who owns a
-- Max HP node catches up at his next equip, stat point or talent.
UPDATE "passive_nodes" AS n
   SET "bonus_type" = v.bonus_type::"PassiveBonusType",
       "bonus_value" = v.bonus_value,
       "description" = v.description
  FROM (VALUES
  ('mage.found.resonance', 'percent_hp', 3, '+3%/+6%/+9% Max HP'),
  ('mage.arc.chronomancy', 'percent_damage', 5, '+5%/+10%/+15% Damage'),
  ('mage.key.manaflow', 'percent_damage', 15, '+15% Damage'),
  ('mage.ult.timewarp', 'percent_damage', 15, '+15% Damage. Active: Rewind.'),
  ('mage.key.frostbite', 'percent_damage', 18, '+18% Damage'),
  ('mage.cryo.glacial', 'damage_reduction', 8, '+8%/+16%/+24% Damage Reduction'),
  ('warrior.exec.decapitate', 'percent_damage', 5, '+5%/+10%/+15% Damage'),
  ('warrior.ult.champion', 'percent_hp', 10, '+10% Max HP. Active: Guardian Oath.'),
  ('warrior.key.frenzy', 'percent_damage', 15, '+15% Damage'),
  ('rogue.found.shadows', 'percent_hp', 4, '+4%/+8%/+12% Max HP'),
  ('rogue.found.agility', 'flat_dodge_chance', 2, '+2%/+4%/+6% Dodge Chance'),
  ('rogue.asn.deep_cut', 'flat_crit_chance', 6, '+6%/+12%/+18% Critical Strike Chance'),
  ('rogue.ult.vanish', 'percent_damage', 25, '+25% Damage. Active: Fade.'),
  ('rogue.key.shadowstrike', 'percent_damage', 20, '+20% Damage'),
  ('tank.ward.absolution', 'lifesteal', 4, '+4%/+8%/+12% Life Steal'),
  ('tank.jug.unbreakable', 'lifesteal', 5, '+5%/+10%/+15% Life Steal'),
  ('tank.ult.fortress', 'percent_hp', 12, '+12% Max HP. Active: Bastion.'),
  ('tank.ult.earthshatter', 'percent_damage', 22, '+22% Damage. Active: Quake.'),
  ('warrior.berserk.rage', 'percent_damage', 5, '+5%/+10%/+15% Damage'),
  ('warrior.berserk.momentum', 'flat_crit_chance', 4, '+4%/+8%/+12% Critical Strike Chance'),
  ('rogue.asn.bleed', 'percent_damage', 5, '+5%/+10%/+15% Damage'),
  ('tank.key.unstoppable', 'percent_hp', 12, '+12% Max HP'),
  ('tank.jug.immovable', 'damage_reduction', 8, '+8%/+16%/+24% Damage Reduction'),
  ('warrior.crus.fortitude', 'percent_hp', 6, '+6%/+12%/+18% Max HP'),
  ('tank.key.aegis_wall', 'damage_reduction', 12, '+12% Damage Reduction')
  ) AS v(node_key, bonus_type, bonus_value, description)
 WHERE n."node_key" = v.node_key;
