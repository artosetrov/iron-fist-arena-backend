-- 20261227e_skargath_hand
-- The bones of Hexar's hand a hero has gathered, and the wins left in the hand
-- that opens Skargath's lair (backend/src/lib/game/skargath/raid.ts).
--
-- Additive: a new table nobody reads before the new server. Runs BEFORE the
-- deploy, since the new server names it when a hero is loaded for the lair.
CREATE TABLE IF NOT EXISTS "skargath_hands" (
  "character_id" TEXT NOT NULL,
  "pinky"        INTEGER NOT NULL DEFAULT 0,
  "ring"         INTEGER NOT NULL DEFAULT 0,
  "middle"       INTEGER NOT NULL DEFAULT 0,
  "forefinger"   INTEGER NOT NULL DEFAULT 0,
  "thumb"        INTEGER NOT NULL DEFAULT 0,
  "wins_left"    INTEGER NOT NULL DEFAULT 0,
  "finger_notes" JSONB NOT NULL DEFAULT '{}',
  "created_at"   TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updated_at"   TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "skargath_hands_pkey" PRIMARY KEY ("character_id"),
  CONSTRAINT "skargath_hands_character_id_fkey" FOREIGN KEY ("character_id")
    REFERENCES "characters"("id") ON DELETE CASCADE ON UPDATE CASCADE
);

-- Row level security on, no policies: only the server reads it.
ALTER TABLE "skargath_hands" ENABLE ROW LEVEL SECURITY;
