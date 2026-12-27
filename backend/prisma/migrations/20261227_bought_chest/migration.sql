-- 20261227_bought_chest
-- The shared chest is bought for gold, in four sizes (STASH_CHESTS in balance.ts).
-- One row per account that owns one; no row = no chest.
-- Additive: the server before this change never reads the table, so this runs
-- BEFORE the deploy.
CREATE TABLE IF NOT EXISTS "stash_chests" (
  "user_id"   TEXT NOT NULL,
  "tier"      INTEGER NOT NULL,
  "bought_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "stash_chests_pkey" PRIMARY KEY ("user_id"),
  CONSTRAINT "stash_chests_user_id_fkey" FOREIGN KEY ("user_id")
    REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE
);

-- Row level security on, no policies: only the server reads it.
ALTER TABLE "stash_chests" ENABLE ROW LEVEL SECURITY;

-- Whoever kept things in the free chest gets, free of charge, the smallest one
-- that holds them all. The free chest took 100, the largest holds 100.
INSERT INTO "stash_chests" ("user_id", "tier")
SELECT "user_id",
       CASE WHEN COUNT(*) <= 20 THEN 1 WHEN COUNT(*) <= 40 THEN 2 WHEN COUNT(*) <= 70 THEN 3 ELSE 4 END
FROM "stash_items"
GROUP BY "user_id"
ON CONFLICT ("user_id") DO NOTHING;
