-- 20261228_dice_nests
-- The nest round a hero's dice on the duel board (lib/game/dice-nests.ts). Null =
-- the one of the hall he stands in. Owned nests are account cosmetics (type 'nest').
-- Additive: the server before this change ignores both, so this runs BEFORE the
-- deploy; the deployed code reads the column with every hero.
ALTER TYPE "public"."CosmeticType" ADD VALUE IF NOT EXISTS 'nest';
ALTER TABLE "characters" ADD COLUMN IF NOT EXISTS "dice_nest" TEXT;
