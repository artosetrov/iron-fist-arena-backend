// Writes prisma/migrations/20261225d_weapon_traits/migration.sql: five new items
// from the catalog snapshot, the Stopped Hour stats, and special_effect of every
// weapon with a trait. cd backend && npx tsx scripts/generate-weapon-traits-migration.ts
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import { BROOD_ITEMS } from '../src/lib/game/brood-sets'
import { TRAIT_WEAPON_IDS, traitText } from '../src/lib/game/weapon-traits'

type Row = { id: string; type: string; rarity: string; level: number; cls: string | null; buy: number; sell: number; drop: number; stats: Record<string, number> }
const items = (JSON.parse(readFileSync(join(__dirname, 'data/item-catalog.snapshot.json'), 'utf8')) as { items: Row[] }).items
const q = (s: string) => `'${s.replace(/'/g, "''")}'`
const NEW: Array<[id: string, name: string, text: string, standIn: string]> = [
  ['ring_blind_witness', 'Blind Witness', 'It was there. It saw nothing. It will swear to that.', 'ring_silver'],
  ['wpn_ember_wand', 'Ember Wand', 'Someone put out the fire. It took this personally.', 'wpn_arcane_wand'],
  ['wpn_bell_ringer', 'Bell Ringer', 'One note. Everyone hears it once.', 'wpn_training_mace'],
  ['wpn_gravemaker', 'Gravemaker', 'Digs the hole and fills it with the same swing.', 'wpn_war_hammer'],
  ['wpn_last_argument', 'Last Argument', 'Shields are an opinion.', 'wpn_training_mace'],
]
const rows = NEW.map(([id, name, text, standIn]) => {
  const i = items.find((x) => x.id === id)
  if (!i) throw new Error(id)
  return `  (gen_random_uuid(), ${q(id)}, ${q(name)}, ${q(i.type)}, ${q(i.rarity)}, ${i.level}, ${i.cls ? q(i.cls) : 'NULL'}, ${q(JSON.stringify(i.stats))}::jsonb, ${i.buy}, ${i.sell}, ${q(text)}, ${i.drop}, ${q(id)}, 'https://gqnyozmqbhgzprsftdzp.supabase.co/storage/v1/object/public/assets/items/${standIn}.png', NOW(), NOW())`
})
// Trophies got their traits later: 20261225e_gear_effects.
const traits = TRAIT_WEAPON_IDS.filter((id) => !id.startsWith('trophy_')).map((id) => `  (${q(id)}, ${q(traitText(id) as string)})`)
const hour = BROOD_ITEMS.filter((i) => i.set === 'stopped_hour').map((i) => `  (${q(i.catalogId)}, ${q(JSON.stringify(i.stats))})`)

const dir = join(__dirname, '../prisma/migrations/20261225d_weapon_traits')
mkdirSync(dir, { recursive: true })
writeFileSync(join(dir, 'migration.sql'), `-- 20261225d_weapon_traits (generated: scripts/generate-weapon-traits-migration.ts)
-- A weapon's special_effect used to be a line nothing read. Now the dice engine
-- has the trait (src/lib/game/weapon-traits.ts) and this writes the true text.
-- Run after the backend with the traits is live, otherwise the text lies again.
INSERT INTO "items" ("id", "catalog_id", "item_name", "item_type", "rarity", "item_level", "class_restriction", "base_stats", "buy_price", "sell_price", "description", "drop_chance", "image_key", "image_url", "created_at", "updated_at")
VALUES
${rows.join(',\n')}
ON CONFLICT ("catalog_id") DO NOTHING;

UPDATE "items" AS i SET "base_stats" = v.s::jsonb, "updated_at" = NOW()
FROM (VALUES
${hour.join(',\n')}
) AS v(id, s)
WHERE i."catalog_id" = v.id;

UPDATE "items" AS i SET "special_effect" = v.t, "updated_at" = NOW()
FROM (VALUES
${traits.join(',\n')}
) AS v(id, t)
WHERE i."catalog_id" = v.id;
`)
