import { readFileSync } from 'node:fs'
import { join } from 'node:path'
import { describe, expect, it, vi } from 'vitest'

vi.mock('@/lib/prisma', () => ({ prisma: {} }))
vi.mock('@prisma/client', () => ({ Prisma: {}, PrismaClient: class {} }))
vi.mock('../../src/lib/game/config', () => ({
  getGameConfig: async (_k: string, fallback: unknown) => fallback,
  getGameConfigs: async (defaults: Record<string, unknown>) => defaults,
}))

import { BOSS_CURVE_TALENTS, bossCurveTalentsSql } from '../../scripts/generate-boss-curve-talents-migration'

const root = join(__dirname, '../..')
const LIVE = ['fungal_grotto', 'scorched_mines', 'frozen_abyss', 'realm_of_light', 'shadow_realm']
// The curve of 2026-12-27. What the game fights with now: boss-curve-real-gear.test.ts.
describe('boss curve for a hero with talents', () => {
  it('the migration is the generated one and covers 8 dungeons of 10 floors', () => {
    expect(readFileSync(join(root, 'prisma/migrations/20261227c_boss_curve_talents/migration.sql'), 'utf8')).toBe(bossCurveTalentsSql)
    expect(BOSS_CURVE_TALENTS).toHaveLength(80)
  })
  it('inside a dungeon a boss was never clearly weaker than the one before', () => {
    for (const slug of LIVE) {
      const rows = BOSS_CURVE_TALENTS.filter((r) => r.slug === slug)
      rows.slice(1).forEach((r, i) => expect(r.hp * r.damage, `${slug} ${r.floor}`).toBeGreaterThan(rows[i].hp * rows[i].damage * 0.97))
    }
  })
})
