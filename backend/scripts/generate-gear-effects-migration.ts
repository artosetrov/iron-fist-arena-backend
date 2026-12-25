// Writes prisma/migrations/20261225e_gear_effects/migration.sql: the true
// special_effect of every rare+ piece of armour and jewellery, and of the trophy
// weapons. cd backend && npx tsx scripts/generate-gear-effects-migration.ts
import { mkdirSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import { GEAR_EFFECTS, gearText } from '../src/lib/game/gear-effects'
import { WEAPON_TRAITS, traitText } from '../src/lib/game/weapon-traits'

const q = (s: string) => `'${s.replace(/'/g, "''")}'`
const slots = Object.keys(GEAR_EFFECTS).flatMap((slot) => ['rare', 'epic', 'legendary']
  .map((r) => `  (${q(slot)}, ${q(r)}, ${q(gearText(slot, r) as string)})`))
const trophies = Object.keys(WEAPON_TRAITS).filter((id) => id.startsWith('trophy_'))
  .map((id) => `  (${q(id)}, ${q(traitText(id) as string)})`)

export const gearEffectsSql = `-- 20261225e_gear_effects (generated: scripts/generate-gear-effects-migration.ts)
-- One slot, one effect (src/lib/game/gear-effects.ts): armour and jewels say what
-- they do in a dice fight. Run after the backend with the effects is live.
UPDATE "items" AS i SET "special_effect" = v.t, "updated_at" = NOW()
FROM (VALUES
${slots.join(',\n')}
) AS v(slot, rarity, t)
WHERE i."item_type"::text = v.slot AND i."rarity"::text = v.rarity AND i."catalog_id" NOT LIKE 'brood\\_%';

-- Brood pieces: the slot's effect goes in front of the set text already there.
UPDATE "items" AS i SET "special_effect" = v.t || '. ' || i."special_effect", "updated_at" = NOW()
FROM (VALUES
${slots.join(',\n')}
) AS v(slot, rarity, t)
WHERE i."item_type"::text = v.slot AND i."rarity"::text = v.rarity AND i."catalog_id" LIKE 'brood\\_%'
  AND i."special_effect" LIKE 'Set %';

-- Trophy weapons.
UPDATE "items" AS i SET "special_effect" = v.t, "updated_at" = NOW()
FROM (VALUES
${trophies.join(',\n')}
) AS v(id, t)
WHERE i."catalog_id" = v.id;
`
if (process.argv[1]?.endsWith('generate-gear-effects-migration.ts')) {
  const dir = join(__dirname, '../prisma/migrations/20261225e_gear_effects')
  mkdirSync(dir, { recursive: true })
  writeFileSync(join(dir, 'migration.sql'), gearEffectsSql)
}
