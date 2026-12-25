// Writes prisma/migrations/20261226_items_one_world/migration.sql: the 66 things
// of the fallen, and the card line of every catalog item.
// cd backend && npx tsx scripts/generate-items-world-migration.ts
import { writeFileSync } from 'node:fs'
import { join } from 'node:path'
import { FALLEN_ITEMS } from '../src/lib/game/fallen-hundred'
import { gearText } from '../src/lib/game/gear-effects'
import { ITEM_LORE } from '../src/lib/game/item-lore'
import { traitText } from '../src/lib/game/weapon-traits'

const q = (s: string) => `'${s.replace(/'/g, "''")}'`
const effect = (i: { catalogId: string; type: string; rarity: string }) => {
  const t = i.type === 'weapon' ? traitText(i.catalogId) : gearText(i.type, i.rarity)
  return t ? q(t) : 'NULL'
}
const fallen = new Set(FALLEN_ITEMS.map((i) => i.catalogId))

export const itemsWorldSql = `-- 20261226_items_one_world (generated: scripts/generate-items-world-migration.ts)
-- Run AFTER the backend that knows the fallen hundred is live: an older shop
-- route would put them on sale. drop_chance 0 keeps them out of the random pool.
INSERT INTO "items" ("id", "catalog_id", "item_name", "item_type", "rarity", "item_level", "base_stats", "sell_price", "image_key", "description", "special_effect", "buy_price", "drop_chance", "created_at", "updated_at")
SELECT gen_random_uuid(), v.catalog_id, v.item_name, v.item_type::"ItemType", v.rarity::"Rarity", v.item_level, v.base_stats::jsonb, v.sell_price, v.image_key, v.description, v.special_effect, 0, 0, NOW(), NOW()
FROM (VALUES
${FALLEN_ITEMS.map((i) => `  (${[q(i.catalogId), q(i.name), q(i.type), q(i.rarity), i.level, q(JSON.stringify(i.stats)), i.sellPrice, q(i.imageKey), q(i.description), effect(i)].join(', ')})`).join(',\n')}
) AS v(catalog_id, item_name, item_type, rarity, item_level, base_stats, sell_price, image_key, description, special_effect)
ON CONFLICT ("catalog_id") DO NOTHING;

-- The line on every card.
UPDATE "items" AS i SET "description" = v.d, "updated_at" = NOW()
FROM (VALUES
${Object.entries(ITEM_LORE).filter(([id]) => !fallen.has(id)).map(([id, l]) => `  (${q(id)}, ${q(l.line)})`).join(',\n')}
) AS v(id, d)
WHERE i."catalog_id" = v.id AND i."description" IS DISTINCT FROM v.d;
`
if (process.argv[1]?.endsWith('generate-items-world-migration.ts')) {
  writeFileSync(join(__dirname, '../prisma/migrations/20261226_items_one_world/migration.sql'), itemsWorldSql)
}
