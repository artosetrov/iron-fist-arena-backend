-- 20261219_hero_halls
-- The room a hero stands in on his card (lib/game/hero-halls.ts). Null = the
-- hall his level has reached. Bought halls are account cosmetics (type 'hall').
ALTER TYPE "public"."CosmeticType" ADD VALUE IF NOT EXISTS 'hall';
ALTER TABLE "characters" ADD COLUMN IF NOT EXISTS "hero_hall" TEXT;
