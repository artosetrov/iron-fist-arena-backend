-- 20261228b_skargath_finger_notes
-- Per finger: whether it ever dropped, the wins since, the day of the last
-- (backend/src/lib/game/skargath/fingers.ts).
--
-- On its own: production already had the table of 20261227e without it.
-- Additive. Runs BEFORE the deploy.
ALTER TABLE "skargath_hands" ADD COLUMN IF NOT EXISTS "finger_notes" JSONB NOT NULL DEFAULT '{}';
