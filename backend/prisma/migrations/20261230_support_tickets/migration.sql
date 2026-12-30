-- 20261230_support_tickets
-- Letters to support written in the app. The admin panel reads and answers them.
-- Additive, safe to run twice. Runs BEFORE the deploy of the server and the
-- admin: the panel counts the open ones on every page.
CREATE TABLE IF NOT EXISTS "support_tickets" (
  "id"           TEXT NOT NULL,
  "user_id"      TEXT,
  "character_id" TEXT,
  "message"      VARCHAR(2000) NOT NULL,
  "reply_via"    TEXT NOT NULL,
  "email"        VARCHAR(254),
  "language"     TEXT NOT NULL DEFAULT 'en',
  "app_version"  VARCHAR(40),
  "device"       VARCHAR(80),
  "status"       TEXT NOT NULL DEFAULT 'open',
  "reply"        VARCHAR(2000),
  "resolved_by"  TEXT,
  "resolved_at"  TIMESTAMP(3),
  "created_at"   TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "support_tickets_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "support_tickets_user_id_fkey" FOREIGN KEY ("user_id")
    REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE
);
CREATE INDEX IF NOT EXISTS "support_tickets_status_created_at_idx" ON "support_tickets"("status", "created_at");
CREATE INDEX IF NOT EXISTS "support_tickets_user_id_idx" ON "support_tickets"("user_id");

-- Addresses and private words: row level security on, no policies, only the server reads it.
ALTER TABLE "support_tickets" ENABLE ROW LEVEL SECURITY;
