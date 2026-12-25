// Writes prisma/migrations/20261225f_boss_curve/migration.sql from
// scripts/data/boss-curve-2026-12-25.json: HP and damage of the 80 database
// bosses, scaled by a factor given for floors 1, 5 and 10.
// cd backend && npx tsx scripts/generate-boss-curve-migration.ts
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'

const data = JSON.parse(readFileSync(join(__dirname, 'data/boss-curve-2026-12-25.json'), 'utf8')) as {
  k: Record<string, [number, number, number]>; before: Record<string, string>
}
export interface BossRow { slug: string; floor: number; level: number; hp: number; damage: number; defense: number; speed: number }

const factor = ([a, b, c]: [number, number, number], floor: number) =>
  floor <= 5 ? a + (b - a) * (floor - 1) / 4 : b + (c - b) * (floor - 5) / 5

export const BOSS_CURVE: BossRow[] = Object.entries(data.before).flatMap(([slug, row]) => row.split(' ').map((x) => {
  const [floor, rest] = x.split(':')
  const [level, hp, damage, defense, speed] = rest.split('/').map(Number)
  const k = factor(data.k[slug], Number(floor))
  return { slug, floor: Number(floor), level, hp: Math.round(hp * k / 5) * 5, damage: Math.round(damage * k), defense, speed }
}))

export const bossCurveSql = `-- 20261225f_boss_curve (generated: scripts/generate-boss-curve-migration.ts)
-- From L30 on a hero in rare gear won 98-100% of boss fights, final bosses
-- included. HP and damage go up by 1.8-2.6; level, defense and speed stay.
-- Rollback: the values before are in scripts/data/boss-curve-2026-12-25.json.
UPDATE "dungeon_bosses" AS b SET "hp" = v.hp, "damage" = v.damage, "updated_at" = NOW()
FROM "dungeons" AS d, (VALUES
${BOSS_CURVE.map((r) => `  ('${r.slug}', ${r.floor}, ${r.hp}, ${r.damage})`).join(',\n')}
) AS v(slug, floor, hp, damage)
WHERE b."dungeon_id" = d."id" AND d."slug" = v.slug AND b."floor_number" = v.floor;
`
if (process.argv[1]?.endsWith('generate-boss-curve-migration.ts')) {
  const dir = join(__dirname, '../prisma/migrations/20261225f_boss_curve')
  mkdirSync(dir, { recursive: true })
  writeFileSync(join(dir, 'migration.sql'), bossCurveSql)
}
