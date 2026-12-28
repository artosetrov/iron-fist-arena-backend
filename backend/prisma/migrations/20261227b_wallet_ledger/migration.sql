-- 20261227b_wallet_ledger
-- One row for every change of an account's gold or gems: how much, what was
-- left, why, which hero and his level. Written by a trigger, so no route can
-- skip it. Bots (auth_provider = 'bot') are not recorded.
--
-- The reason travels inside the UPDATE itself (wallet_reason,
-- wallet_character_id, see src/lib/wallet-ledger.ts). The trigger moves it to
-- the ledger and clears it, so both columns are NULL at rest.
--
-- Additive: the server before this change never names the columns, its changes
-- are recorded as 'unknown'. The new server does name them, so this runs
-- BEFORE the deploy.
ALTER TABLE "users" ADD COLUMN IF NOT EXISTS "wallet_reason" TEXT;
ALTER TABLE "users" ADD COLUMN IF NOT EXISTS "wallet_character_id" TEXT;

CREATE TABLE IF NOT EXISTS "wallet_ledger" (
  "id"           BIGSERIAL NOT NULL,
  "user_id"      TEXT NOT NULL,
  "character_id" TEXT,
  "level"        INTEGER,
  "reason"       TEXT NOT NULL,
  "gold_delta"   INTEGER NOT NULL DEFAULT 0,
  "gems_delta"   INTEGER NOT NULL DEFAULT 0,
  "gold_after"   INTEGER NOT NULL,
  "gems_after"   INTEGER NOT NULL,
  "created_at"   TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "wallet_ledger_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "wallet_ledger_user_id_fkey" FOREIGN KEY ("user_id")
    REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE
);
CREATE INDEX IF NOT EXISTS "wallet_ledger_user_id_created_at_idx" ON "wallet_ledger"("user_id", "created_at");
CREATE INDEX IF NOT EXISTS "wallet_ledger_created_at_idx" ON "wallet_ledger"("created_at");

-- Row level security on, no policies: only the server reads it.
ALTER TABLE "wallet_ledger" ENABLE ROW LEVEL SECURITY;

CREATE OR REPLACE FUNCTION "record_wallet_change"() RETURNS trigger
LANGUAGE plpgsql SET search_path = public, pg_temp AS $$
BEGIN
  IF (NEW.gold IS DISTINCT FROM OLD.gold OR NEW.gems IS DISTINCT FROM OLD.gems)
     AND NEW.auth_provider IS DISTINCT FROM 'bot' THEN
    -- The ledger only watches. If it breaks, the player still gets paid.
    BEGIN
      INSERT INTO wallet_ledger (user_id, character_id, level, reason, gold_delta, gems_delta, gold_after, gems_after, created_at)
      VALUES (
        NEW.id, NEW.wallet_character_id,
        (SELECT c.level FROM characters c WHERE c.id = NEW.wallet_character_id),
        COALESCE(NEW.wallet_reason, 'unknown'),
        NEW.gold - OLD.gold, NEW.gems - OLD.gems, NEW.gold, NEW.gems,
        now() AT TIME ZONE 'UTC'
      );
    EXCEPTION WHEN OTHERS THEN
      RAISE WARNING 'wallet_ledger: % (%)', SQLERRM, SQLSTATE;
    END;
  END IF;
  NEW.wallet_reason := NULL;
  NEW.wallet_character_id := NULL;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS "users_wallet_ledger" ON "users";
CREATE TRIGGER "users_wallet_ledger" BEFORE UPDATE ON "users"
FOR EACH ROW
WHEN (NEW.gold IS DISTINCT FROM OLD.gold OR NEW.gems IS DISTINCT FROM OLD.gems
      OR NEW.wallet_reason IS NOT NULL OR NEW.wallet_character_id IS NOT NULL)
EXECUTE FUNCTION "record_wallet_change"();
