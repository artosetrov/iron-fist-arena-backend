import { BROOD_ITEMS, broodSet } from '../src/lib/game/brood-sets'

const q = (s: string | null) => (s === null ? 'NULL' : `'${s.replace(/'/g, "''")}'`)

/** The whole migration; tests/lib/brood-sets.test.ts compares the file with it. */
export function broodMigrationSql(): string {
  const rows = BROOD_ITEMS.map((i) => `  (${[
    q(i.catalogId), q(i.name), q(i.slot), q(i.rarity), i.level, q(i.cls), q(broodSet(i.set).name),
    q(JSON.stringify(i.stats)), i.sellPrice, q(i.imageKey), q(i.effect), q(i.description),
  ].join(', ')})`)
  return `-- 20261225_brood_sets
-- The 81 Brood Set items. Mirrors BROOD_ITEMS in src/lib/game/brood-sets.ts:
-- written by scripts/generate-brood-migration.ts, kept equal by a test.
--
-- Run it AFTER the backend that knows them is live: an older shop route would
-- put them on sale. drop_chance 0 keeps them out of the random pool, buy_price
-- is 0 because they are never sold.
INSERT INTO "items" ("id", "catalog_id", "item_name", "item_type", "rarity", "item_level", "class_restriction", "set_name", "base_stats", "sell_price", "image_key", "special_effect", "description", "buy_price", "drop_chance", "created_at", "updated_at")
SELECT gen_random_uuid(), v.catalog_id, v.item_name, v.item_type::"ItemType", v.rarity::"Rarity", v.item_level, v.class_restriction, v.set_name, v.base_stats::jsonb, v.sell_price, v.image_key, v.special_effect, v.description, 0, 0, NOW(), NOW()
FROM (VALUES
${rows.join(',\n')}
) AS v(catalog_id, item_name, item_type, rarity, item_level, class_restriction, set_name, base_stats, sell_price, image_key, special_effect, description)
ON CONFLICT ("catalog_id") DO NOTHING;
`
}
