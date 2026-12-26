-- 20261226d_dungeon_lap_mask
-- On a repeated lap the hero picks whom to fight: one bit per slain floor.
-- Additive: the server before this change ignores the column, so this runs
-- BEFORE the deploy. The deployed code reads it. A lap begun on the old server
-- has no bits and is read as "the first lap_index bosses".
ALTER TABLE "dungeon_progress"
  ADD COLUMN IF NOT EXISTS "lap_mask" INTEGER NOT NULL DEFAULT 0;
