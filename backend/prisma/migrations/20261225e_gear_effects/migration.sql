-- 20261225e_gear_effects (generated: scripts/generate-gear-effects-migration.ts)
-- One slot, one effect (src/lib/game/gear-effects.ts): armour and jewels say what
-- they do in a dice fight. Run after the backend with the effects is live.
UPDATE "items" AS i SET "special_effect" = v.t, "updated_at" = NOW()
FROM (VALUES
  ('helmet', 'rare', 'Head hits you take are 2% weaker'),
  ('helmet', 'epic', 'Head hits you take are 3% weaker'),
  ('helmet', 'legendary', 'Head hits you take are 5% weaker'),
  ('chest', 'rare', 'Chest hits you take are 3% weaker'),
  ('chest', 'epic', 'Chest hits you take are 6% weaker'),
  ('chest', 'legendary', 'Chest hits you take are 9% weaker'),
  ('legs', 'rare', 'Leg hits you take are 3% weaker'),
  ('legs', 'epic', 'Leg hits you take are 6% weaker'),
  ('legs', 'legendary', 'Leg hits you take are 10% weaker'),
  ('ring', 'rare', 'Your head hits are 2% stronger'),
  ('ring', 'epic', 'Your head hits are 3% stronger'),
  ('ring', 'legendary', 'Your head hits are 5% stronger'),
  ('gloves', 'rare', 'Your chest hits are 3% stronger'),
  ('gloves', 'epic', 'Your chest hits are 6% stronger'),
  ('gloves', 'legendary', 'Your chest hits are 9% stronger'),
  ('boots', 'rare', 'Your leg hits are 3% stronger'),
  ('boots', 'epic', 'Your leg hits are 6% stronger'),
  ('boots', 'legendary', 'Your leg hits are 10% stronger'),
  ('accessory', 'rare', 'Your block returns 4% of the blow'),
  ('accessory', 'epic', 'Your block returns 7% of the blow'),
  ('accessory', 'legendary', 'Your block returns 11% of the blow'),
  ('belt', 'rare', 'Your block heals 1% of your health'),
  ('belt', 'epic', 'Your block heals 2% of your health'),
  ('belt', 'legendary', 'Your block heals 3% of your health'),
  ('amulet', 'rare', 'Once a fight, 5% chance to survive a killing strike at 1 health'),
  ('amulet', 'epic', 'Once a fight, 10% chance to survive a killing strike at 1 health'),
  ('amulet', 'legendary', 'Once a fight, 16% chance to survive a killing strike at 1 health'),
  ('necklace', 'rare', 'Heals you for 1% of the damage dealt'),
  ('necklace', 'epic', 'Heals you for 2% of the damage dealt'),
  ('necklace', 'legendary', 'Heals you for 4% of the damage dealt'),
  ('relic', 'rare', 'Each round, 3% chance of 1 extra Focus'),
  ('relic', 'epic', 'Each round, 7% chance of 1 extra Focus'),
  ('relic', 'legendary', 'Each round, 10% chance of 1 extra Focus')
) AS v(slot, rarity, t)
WHERE i."item_type"::text = v.slot AND i."rarity"::text = v.rarity AND i."catalog_id" NOT LIKE 'brood\_%';

-- Brood pieces: the slot's effect goes in front of the set text already there.
UPDATE "items" AS i SET "special_effect" = v.t || '. ' || i."special_effect", "updated_at" = NOW()
FROM (VALUES
  ('helmet', 'rare', 'Head hits you take are 2% weaker'),
  ('helmet', 'epic', 'Head hits you take are 3% weaker'),
  ('helmet', 'legendary', 'Head hits you take are 5% weaker'),
  ('chest', 'rare', 'Chest hits you take are 3% weaker'),
  ('chest', 'epic', 'Chest hits you take are 6% weaker'),
  ('chest', 'legendary', 'Chest hits you take are 9% weaker'),
  ('legs', 'rare', 'Leg hits you take are 3% weaker'),
  ('legs', 'epic', 'Leg hits you take are 6% weaker'),
  ('legs', 'legendary', 'Leg hits you take are 10% weaker'),
  ('ring', 'rare', 'Your head hits are 2% stronger'),
  ('ring', 'epic', 'Your head hits are 3% stronger'),
  ('ring', 'legendary', 'Your head hits are 5% stronger'),
  ('gloves', 'rare', 'Your chest hits are 3% stronger'),
  ('gloves', 'epic', 'Your chest hits are 6% stronger'),
  ('gloves', 'legendary', 'Your chest hits are 9% stronger'),
  ('boots', 'rare', 'Your leg hits are 3% stronger'),
  ('boots', 'epic', 'Your leg hits are 6% stronger'),
  ('boots', 'legendary', 'Your leg hits are 10% stronger'),
  ('accessory', 'rare', 'Your block returns 4% of the blow'),
  ('accessory', 'epic', 'Your block returns 7% of the blow'),
  ('accessory', 'legendary', 'Your block returns 11% of the blow'),
  ('belt', 'rare', 'Your block heals 1% of your health'),
  ('belt', 'epic', 'Your block heals 2% of your health'),
  ('belt', 'legendary', 'Your block heals 3% of your health'),
  ('amulet', 'rare', 'Once a fight, 5% chance to survive a killing strike at 1 health'),
  ('amulet', 'epic', 'Once a fight, 10% chance to survive a killing strike at 1 health'),
  ('amulet', 'legendary', 'Once a fight, 16% chance to survive a killing strike at 1 health'),
  ('necklace', 'rare', 'Heals you for 1% of the damage dealt'),
  ('necklace', 'epic', 'Heals you for 2% of the damage dealt'),
  ('necklace', 'legendary', 'Heals you for 4% of the damage dealt'),
  ('relic', 'rare', 'Each round, 3% chance of 1 extra Focus'),
  ('relic', 'epic', 'Each round, 7% chance of 1 extra Focus'),
  ('relic', 'legendary', 'Each round, 10% chance of 1 extra Focus')
) AS v(slot, rarity, t)
WHERE i."item_type"::text = v.slot AND i."rarity"::text = v.rarity AND i."catalog_id" LIKE 'brood\_%'
  AND i."special_effect" LIKE 'Set %';

-- Trophy weapons.
UPDATE "items" AS i SET "special_effect" = v.t, "updated_at" = NOW()
FROM (VALUES
  ('trophy_mage_wand', 'A hit has a 20% chance to give 1 Focus'),
  ('trophy_shadow_dagger', 'Hits poison for 4% more damage over 2 rounds'),
  ('trophy_wardens_blade', 'Head hits deal 14% more damage'),
  ('trophy_knights_edge', 'Head hits deal 7% more damage'),
  ('trophy_wraith_blade', 'A hit numbs: the enemy''s next strike is 15% weaker'),
  ('trophy_lich_scythe', 'Heals you for 14% of the damage dealt'),
  ('trophy_hound_fang', 'Hits bleed for 4% more damage next round'),
  ('trophy_obsidian_blade', 'Hits bleed for 8% more damage next round'),
  ('trophy_titan_hammer', 'A blocked strike still deals 25% of its damage'),
  ('trophy_pyrox_greatsword', 'Head hits burn for 28% more damage over 2 rounds')
) AS v(id, t)
WHERE i."catalog_id" = v.id;
