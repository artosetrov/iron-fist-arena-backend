// Writes prisma/migrations/20261226b_items_found_faces_names/migration.sql: the
// table of found things, the pictures of the fallen hundred, five new names.
// (20261226_items_one_world, which this script wrote first, is applied and frozen.)
// cd backend && npx tsx scripts/generate-items-world-migration.ts
import { writeFileSync } from 'node:fs'
import { join } from 'node:path'
import { FALLEN_ITEMS } from '../src/lib/game/fallen-hundred'

/** Old names were other people's: a legend, Moorcock's sword, a video game. */
export const RENAMED: ReadonlyArray<[id: string, old: string, name: string]> = [
  ['wpn_excalibur', 'Excalibur', 'Six Signatures'],
  ['wpn_stormbringer', 'Stormbringer', "Bell's Edge"],
  ['wpn_soulreaver', 'Soulreaver', 'The Late Sword'],
  ['wpn_worldbreaker', 'Worldbreaker', 'The Missing Point'],
  ['wpn_dawnbreaker', 'Dawnbreaker', "The Bishop's Proof"],
]
const q = (s: string) => `'${s.replace(/'/g, "''")}'`

export const itemsFacesSql = `-- 20261226b_items_found_faces_names (generated: scripts/generate-items-world-migration.ts)
-- Order does not matter for the app; run it after the backend is live, because
-- the pictures of image_url are served by it (backend/public/items).

-- 1. What an account has ever held.
CREATE TABLE IF NOT EXISTS "item_discoveries" (
  "user_id"    TEXT NOT NULL,
  "catalog_id" TEXT NOT NULL,
  "found_at"   TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "item_discoveries_pkey" PRIMARY KEY ("user_id", "catalog_id")
);
DO $$ BEGIN
  ALTER TABLE "item_discoveries"
    ADD CONSTRAINT "item_discoveries_user_id_fkey"
    FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL; END $$;
ALTER TABLE "item_discoveries" ENABLE ROW LEVEL SECURITY;

-- 2. Their own pictures. An app without them downloads image_url.
UPDATE "items" SET "image_key" = "catalog_id",
  "image_url" = 'https://api.hexboundapp.com/items/' || "catalog_id" || '.png', "updated_at" = NOW()
WHERE "catalog_id" IN (
${FALLEN_ITEMS.map((i) => `  ${q(i.catalogId)}`).join(',\n')}
);

-- 3. Names of our own.
${RENAMED.map(([id, old, name]) => `UPDATE "items" SET "item_name" = ${q(name)}, "updated_at" = NOW() WHERE "catalog_id" = ${q(id)} AND "item_name" = ${q(old)};`).join('\n')}
`
if (process.argv[1]?.endsWith('generate-items-world-migration.ts')) {
  writeFileSync(join(__dirname, '../prisma/migrations/20261226b_items_found_faces_names/migration.sql'), itemsFacesSql)
}
