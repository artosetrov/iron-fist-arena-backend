-- 20261231_bag_grid
-- The bag as a grid: a thing takes as many cells as it is big, the hero owns
-- rows of six cells and buys more for gold. Behind the flag `bag_grid`, which
-- is off: until it is opened no row is read differently and nothing is moved.
-- Additive, safe to run twice. Runs BEFORE the deploy of the server and the
-- admin: Prisma selects the new columns on every read of these three tables.
ALTER TABLE "characters"
  ADD COLUMN IF NOT EXISTS "bag_grid" BOOLEAN NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS "bag_rows" INTEGER NOT NULL DEFAULT 0;

ALTER TABLE "equipment_inventory"
  ADD COLUMN IF NOT EXISTS "bag_x" INTEGER,
  ADD COLUMN IF NOT EXISTS "bag_y" INTEGER;

ALTER TABLE "consumable_inventory"
  ADD COLUMN IF NOT EXISTS "bag_x" INTEGER,
  ADD COLUMN IF NOT EXISTS "bag_y" INTEGER;
