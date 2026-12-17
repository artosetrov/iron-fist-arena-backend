-- =============================================================================
-- 20261217_portrait_frames
--
-- Portrait frames (docs/06_game_systems/PORTRAIT_FRAMES.md): the frame a hero
-- wears in the dice duel. Additive and nullable — null is the plain ring, so
-- running code that does not know the column is unaffected. Ownership reuses
-- the existing cosmetics table (type = 'frame').
-- =============================================================================

ALTER TABLE "characters" ADD COLUMN IF NOT EXISTS "portrait_frame" TEXT;
