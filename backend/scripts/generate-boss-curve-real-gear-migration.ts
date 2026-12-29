// Writes prisma/migrations/20261229a_boss_curve_real_gear/migration.sql: HP and
// damage of the 80 database bosses, the curve of 2026-12-27 times a factor given
// for floors 1, 5 and 10 (docs/06_game_systems/BOSS_CURVE_REAL_GEAR_2026-12-29.md).
// cd backend && npx tsx scripts/generate-boss-curve-real-gear-migration.ts
import { mkdirSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import type { BossRow } from './generate-boss-curve-migration'
import { BOSS_CURVE_TALENTS } from './generate-boss-curve-talents-migration'

export type Three = readonly [floor1: number, floor5: number, floor10: number]
export interface Factor { hp: Three; damage: Three }
/** The factor of a floor: a straight line from floor 1 to 5 and from 5 to 10. */
export const factorAt = ([a, b, c]: Three, floor: number) => floor <= 5 ? a + (b - a) * (floor - 1) / 4 : b + (c - b) * (floor - 5) / 5

// HP by as much as a hero in the gear he really wears hits harder than the hero
// in rares the old curve was set on: the fight is as long as it was. The damage
// carries the rest, until he wins 90 / 80 / 65% (75% from L35) on auto play.
export const REAL_GEAR_FACTOR: Record<string, Factor> = {
  // The two dungeons that live in the code (lib/game/dungeon.ts) take theirs from here too.
  desecrated_catacombs: { hp: [1.067, 1.189, 1.289], damage: [1.352, 2.68, 3.102] },
  volcanic_forge: { hp: [1.289, 1.499, 1.477], damage: [3.008, 3.57, 3.805] },
  fungal_grotto: { hp: [1.477, 1.503, 1.493], damage: [3.43, 3.758, 3.852] },
  scorched_mines: { hp: [1.386, 1.319, 1.381], damage: [3.008, 2.82, 2.68] },
  frozen_abyss: { hp: [1.358, 1.322, 1.356], damage: [2.773, 2.867, 2.633] },
  clockwork_citadel: { hp: [1.322, 1.356, 1.321], damage: [3.102, 2.961, 2.82] },
  realm_of_light: { hp: [1.344, 1.318, 1.3], damage: [2.961, 2.539, 2.539] },
  abyssal_depths: { hp: [1.321, 1.32, 1.324], damage: [3.148, 3.055, 2.633] },
  shadow_realm: { hp: [1.324, 1.324, 1.324], damage: [2.586, 2.445, 2.36] },
  infernal_throne: { hp: [1.324, 1.324, 1.324], damage: [2.68, 2.586, 2.46] },
}

export const BOSS_CURVE_REAL_GEAR: BossRow[] = BOSS_CURVE_TALENTS.map((r) => ({
  ...r,
  hp: Math.round(r.hp * factorAt(REAL_GEAR_FACTOR[r.slug].hp, r.floor) / 5) * 5,
  damage: Math.round(r.damage * factorAt(REAL_GEAR_FACTOR[r.slug].damage, r.floor)),
}))

export const bossCurveRealGearSql = `-- 20261229a_boss_curve_real_gear (generated: scripts/generate-boss-curve-real-gear-migration.ts)
-- The curve of 2026-12-27 was set on a hero in rares. Heroes wear epics from
-- level 8 and nothing else from 21 (npm run sim:progression -- --kit): in that
-- gear every boss of the game fell in 100% of the fights on auto play.
-- HP x1.3-1.5 (the fight stays as long), damage x2.3-3.9; level, defense and
-- speed stay. Absolute values, idempotent.
-- Rollback: the values of 20261227c_boss_curve_talents.
UPDATE "dungeon_bosses" AS b SET "hp" = v.hp, "damage" = v.damage, "updated_at" = NOW()
FROM "dungeons" AS d, (VALUES
${BOSS_CURVE_REAL_GEAR.map((r) => `  ('${r.slug}', ${r.floor}, ${r.hp}, ${r.damage})`).join(',\n')}
) AS v(slug, floor, hp, damage)
WHERE b."dungeon_id" = d."id" AND d."slug" = v.slug AND b."floor_number" = v.floor;
`
if (process.argv[1]?.endsWith('generate-boss-curve-real-gear-migration.ts')) {
  const dir = join(__dirname, '../prisma/migrations/20261229a_boss_curve_real_gear')
  mkdirSync(dir, { recursive: true })
  writeFileSync(join(dir, 'migration.sql'), bossCurveRealGearSql)
}
