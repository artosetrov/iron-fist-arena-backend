// Writes prisma/migrations/20261227c_boss_curve_talents/migration.sql: HP and
// damage of the 80 database bosses, the curve of 2026-12-25 times a factor given
// for floors 1, 5 and 10 (docs/06_game_systems/BOSS_CURVE_TALENTS_2026-12-27.md).
// cd backend && npx tsx scripts/generate-boss-curve-talents-migration.ts
import { mkdirSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import { BOSS_CURVE, type BossRow } from './generate-boss-curve-migration'

type Three = readonly [floor1: number, floor5: number, floor10: number]
// HP grows faster than damage: a longer fight, not a coin toss.
const L40: { hp: Three; damage: Three } = { hp: [2.05, 1.92, 1.87], damage: [1.65, 1.58, 1.55] }
const L45: { hp: Three; damage: Three } = { hp: [2.05, 2, 2], damage: [1.65, 1.62, 1.62] }
const L50: { hp: Three; damage: Three } = { hp: [2.4, 2.2, 2.03], damage: [1.85, 1.74, 1.64] }
const FACTOR: Record<string, { hp: Three; damage: Three }> = {
  fungal_grotto: { hp: [1.65, 1.55, 1.65], damage: [1.42, 1.36, 1.42] },
  scorched_mines: { hp: [1.89, 1.92, 1.9], damage: [1.56, 1.58, 1.57] },
  frozen_abyss: L40, clockwork_citadel: L40,
  realm_of_light: L45, abyssal_depths: L45,
  shadow_realm: L50, infernal_throne: L50,
}
const at = ([a, b, c]: Three, floor: number) => floor <= 5 ? a + (b - a) * (floor - 1) / 4 : b + (c - b) * (floor - 5) / 5

export const BOSS_CURVE_TALENTS: BossRow[] = BOSS_CURVE.map((r) => ({
  ...r,
  hp: Math.round(r.hp * at(FACTOR[r.slug].hp, r.floor) / 5) * 5,
  damage: Math.round(r.damage * at(FACTOR[r.slug].damage, r.floor)),
}))

export const bossCurveTalentsSql = `-- 20261227c_boss_curve_talents (generated: scripts/generate-boss-curve-talents-migration.ts)
-- The curve of 2026-12-25 was set on heroes without talents: with their points
-- spent they won 99-100% of the fights, final bosses included. HP x1.6-2.4,
-- damage x1.4-1.9; level, defense and speed stay. Absolute values, idempotent.
-- Rollback: the values of 20261225f_boss_curve.
UPDATE "dungeon_bosses" AS b SET "hp" = v.hp, "damage" = v.damage, "updated_at" = NOW()
FROM "dungeons" AS d, (VALUES
${BOSS_CURVE_TALENTS.map((r) => `  ('${r.slug}', ${r.floor}, ${r.hp}, ${r.damage})`).join(',\n')}
) AS v(slug, floor, hp, damage)
WHERE b."dungeon_id" = d."id" AND d."slug" = v.slug AND b."floor_number" = v.floor;
`
if (process.argv[1]?.endsWith('generate-boss-curve-talents-migration.ts')) {
  const dir = join(__dirname, '../prisma/migrations/20261227c_boss_curve_talents')
  mkdirSync(dir, { recursive: true })
  writeFileSync(join(dir, 'migration.sql'), bossCurveTalentsSql)
}
