-- 20261225g_dungeon_finds
-- Which of the small things hidden in a dungeon the hero has taken, one bit per
-- place: on this lap (coins) and for good (crystal, pages).
-- Additive: the server before this change ignores the columns, so this runs
-- BEFORE the deploy. The deployed code reads them.
ALTER TABLE "dungeon_progress"
  ADD COLUMN IF NOT EXISTS "finds_lap" INTEGER NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS "finds_ever" INTEGER NOT NULL DEFAULT 0;
