import { readFileSync } from 'node:fs'
import { join } from 'node:path'
import { describe, expect, it, vi } from 'vitest'

vi.mock('@/lib/prisma', () => ({ prisma: {} }))
vi.mock('@prisma/client', () => ({ Prisma: {}, PrismaClient: class {} }))
vi.mock('../../src/lib/game/config', () => ({
  getGameConfig: async (_k: string, fallback: unknown) => fallback,
  getGameConfigs: async (defaults: Record<string, unknown>) => defaults,
}))

import { BOSS_MAGIC_RESIST_FACTOR, generateDungeonFloor } from '@/lib/game/dungeon'
import { WORLD_BEASTS, beastEnemy } from '@/lib/game/world-beasts'
import { BOSS_CURVE_TALENTS, bossCurveTalentsSql } from '../../scripts/generate-boss-curve-talents-migration'
import { bossWins, type Foe } from '../helpers/talent-sim'

const root = join(__dirname, '../..')
const LIVE = ['fungal_grotto', 'scorched_mines', 'frozen_abyss', 'realm_of_light', 'shadow_realm']
const foe = (slug: string, floor: number): Foe => {
  const r = BOSS_CURVE_TALENTS.find((x) => x.slug === slug && x.floor === floor)
  return r
    ? { level: r.level, maxHp: r.hp, str: r.damage, agi: r.speed, armor: r.defense, magicResist: Math.round(r.defense * BOSS_MAGIC_RESIST_FACTOR) }
    : generateDungeonFloor(floor, 'normal', slug).enemies[0]
}
const mean = (xs: number[]) => xs.reduce((a, b) => a + b, 0) / xs.length
const wins = async (f: Foe, points: number, n: number) =>
  mean(await Promise.all(['warrior', 'tank', 'rogue', 'mage'].map(async (c) => mean(await bossWins(c, f, points, n)))))

describe('boss curve for a hero with talents', () => {
  it('the migration is the generated one and covers 8 dungeons of 10 floors', () => {
    expect(readFileSync(join(root, 'prisma/migrations/20261227c_boss_curve_talents/migration.sql'), 'utf8')).toBe(bossCurveTalentsSql)
    expect(BOSS_CURVE_TALENTS).toHaveLength(80)
  })
  it('inside a dungeon a boss is never clearly weaker than the one before', () => {
    for (const slug of ['desecrated_catacombs', 'volcanic_forge', ...LIVE]) {
      for (let f = 2; f <= 10; f++) {
        const [a, b] = [foe(slug, f - 1), foe(slug, f)]
        expect(b.maxHp * b.str, `${slug} ${f}`).toBeGreaterThan(a.maxHp * a.str * 0.97)
      }
    }
  })
  it('the app lists the HP of the beasts the server fights with', () => {
    const swift = readFileSync(join(root, '../Hexbound/Hexbound/Models/WorldBeast.swift'), 'utf8')
    for (const b of WORLD_BEASTS) expect(swift).toContain(`"${b.name}", ${b.level}, ${b.hp},`)
  })
  it('half the points: a real fight at the end of a dungeon; all the points: an edge, not a given', async () => {
    for (const slug of ['desecrated_catacombs', 'volcanic_forge', ...LIVE]) {
      const [first, last, full] = [await wins(foe(slug, 1), 0.5, 120), await wins(foe(slug, 10), 0.5, 120), await wins(foe(slug, 10), 1, 120)]
      expect(first, `${slug} 1`).toBeGreaterThan(82)
      expect(last, `${slug} 10`).toBeGreaterThan(52)
      expect(last, `${slug} 10`).toBeLessThan(82)
      expect(full, `${slug} 10, all points`).toBeGreaterThan(last + 12)
    }
    // At the end of the late dungeons no class is left far behind.
    for (const slug of LIVE.slice(1)) {
      const by = await Promise.all(['warrior', 'tank', 'rogue', 'mage'].map(async (c) => mean(await bossWins(c, foe(slug, 10), 0.5, 240))))
      expect(Math.max(...by) - Math.min(...by), `${slug} 10: ${by.map(Math.round).join('/')}`).toBeLessThan(27)
    }
    for (const b of WORLD_BEASTS) {
      const w = await wins(beastEnemy(b), 0.5, 120)
      expect(w, b.name).toBeGreaterThan(52)
      expect(w, b.name).toBeLessThan(82)
    }
  }, 120_000)
})
