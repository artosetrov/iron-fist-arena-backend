-- Anyone with the public key could upload any file to the public `site` bucket.
-- Nothing has written there since 2026-03-19. Applied on prod 2026-12-23.
-- Guarded: a plain Postgres (CI) has no `storage` schema.
DO $$
BEGIN
  IF to_regclass('storage.objects') IS NOT NULL THEN
    DROP POLICY IF EXISTS "Allow anon insert on site bucket" ON storage.objects;
  END IF;
END $$;
