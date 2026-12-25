-- 20261225f_dungeon_laps
-- A cleared dungeon can be walked again. boss_index stays the furthest boss ever
-- (it opens the next dungeon); the lap has a counter of its own.
-- Additive: the server before this change ignores the new columns, so this runs
-- BEFORE the deploy. The deployed code reads them.
ALTER TABLE "dungeon_progress"
  ADD COLUMN IF NOT EXISTS "lap" INTEGER NOT NULL DEFAULT 1,
  ADD COLUMN IF NOT EXISTS "lap_index" INTEGER NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS "cleared_at" TIMESTAMP(3),
  ADD COLUMN IF NOT EXISTS "paid_wake_at" TIMESTAMP(3),
  ADD COLUMN IF NOT EXISTS "trophy_misses" JSONB NOT NULL DEFAULT '{}';

-- Heroes already on their way keep their place; the cleared ones wake tomorrow
-- at the latest. A win on the old server between this and the deploy moves only
-- boss_index; the new code reads the larger of the two on a first lap.
UPDATE "dungeon_progress" SET "lap_index" = "boss_index" WHERE "lap" = 1 AND "lap_index" < "boss_index";
UPDATE "dungeon_progress" SET "cleared_at" = "updated_at" WHERE "completed" AND "cleared_at" IS NULL;
