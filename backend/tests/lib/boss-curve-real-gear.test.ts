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
import { levelGap } from '@/lib/game/level-gap'
import { WORLD_BEASTS, beastEnemy } from '@/lib/game/world-beasts'
import { BOSS_CURVE_REAL_GEAR, REAL_GEAR_FACTOR, bossCurveRealGearSql, factorAt } from '../../scripts/generate-boss-curve-real-gear-migration'
import { BOSS_CURVE_TALENTS } from '../../scripts/generate-boss-curve-talents-migration'
import { bossDuel, bossWins, expectedKit, type Foe } from '../helpers/talent-sim'

const root = join(__dirname, '../..')
const CODE = ['desecrated_catacombs', 'volcanic_forge']
const LIVE = ['fungal_grotto', 'scorched_mines', 'frozen_abyss', 'realm_of_light', 'shadow_realm']
const CLASSES = ['warrior', 'tank', 'rogue', 'mage']
const foe = (slug: string, floor: number): Foe => {
  const r = BOSS_CURVE_REAL_GEAR.find((x) => x.slug === slug && x.floor === floor)
  return r
    ? { level: r.level, maxHp: r.hp, str: r.damage, agi: r.speed, armor: r.defense, magicResist: Math.round(r.defense * BOSS_MAGIC_RESIST_FACTOR) }
    : generateDungeonFloor(floor, 'normal', slug).enemies[0]
}
const mean = (xs: number[]) => xs.reduce((a, b) => a + b, 0) / xs.length
const wins = async (f: Foe, points: number, n: number) =>
  mean(await Promise.all(CLASSES.map(async (c) => mean(await bossWins(c, f, points, n)))))
const duel = async (f: Foe, o: Parameters<typeof bossDuel>[2]) =>
  mean(await Promise.all(CLASSES.map(async (c) => (await bossDuel(c, f, o)).win)))

describe('boss curve for the gear heroes wear', () => {
  it('the migration is the generated one and covers 8 dungeons of 10 floors', () => {
    expect(readFileSync(join(root, 'prisma/migrations/20261229a_boss_curve_real_gear/migration.sql'), 'utf8')).toBe(bossCurveRealGearSql)
    expect(BOSS_CURVE_REAL_GEAR).toHaveLength(80)
    // Level, defense and speed stay; HP and damage only grow.
    for (const r of BOSS_CURVE_REAL_GEAR) {
      const was = BOSS_CURVE_TALENTS.find((x) => x.slug === r.slug && x.floor === r.floor)!
      expect([r.level, r.defense, r.speed]).toEqual([was.level, was.defense, was.speed])
      expect(r.hp).toBeGreaterThan(was.hp)
      expect(r.damage).toBeGreaterThan(was.damage)
    }
  })
  it('the gear a level wears: rares at 8, an epic more every level, all epics from 26, legendaries from 30', () => {
    expect(expectedKit(7).share).toBe(0)
    expect(expectedKit(12).share).toBeCloseTo(0.5, 2)
    expect(expectedKit(20)).toEqual({ share: 0.92, legendary: 0 })
    expect(expectedKit(26)).toEqual({ share: 1, legendary: 0 })
    expect(expectedKit(29).legendary).toBe(0)
    expect(expectedKit(50).legendary).toBeCloseTo(0.49, 2)
    for (let l = 1; l <= 50; l++) expect(expectedKit(l).share + expectedKit(l).legendary).toBeLessThanOrEqual(1)
  })
  it('the two dungeons in the code stand on the same factors: the fight is as long, the blows are heavier', () => {
    for (const slug of CODE) {
      for (let f = 1; f <= 10; f++) expect(factorAt(REAL_GEAR_FACTOR[slug].damage, f), `${slug} ${f}`).toBeGreaterThan(factorAt(REAL_GEAR_FACTOR[slug].hp, f))
    }
    // HP grows by half at most: no boss became a sponge.
    for (const k of Object.values(REAL_GEAR_FACTOR)) for (const x of k.hp) expect(x).toBeLessThanOrEqual(1.55)
  })
  it('inside a dungeon a boss is never clearly weaker than the one before', () => {
    for (const slug of [...CODE, ...new Set(BOSS_CURVE_REAL_GEAR.map((r) => r.slug))]) {
      for (let f = 2; f <= 10; f++) {
        const [a, b] = [foe(slug, f - 1), foe(slug, f)]
        expect(b.maxHp * b.str, `${slug} ${f}`).toBeGreaterThan(a.maxHp * a.str * 0.97)
      }
    }
  })
  it('the L30 dungeon carries on from the end of the Forge', () => {
    const [pyrox, first, last] = [foe('volcanic_forge', 10), foe('fungal_grotto', 1), foe('fungal_grotto', 10)]
    expect(first.maxHp * first.str).toBeGreaterThan(pyrox.maxHp * pyrox.str * 0.6)
    expect(last.maxHp * last.str).toBeGreaterThan(pyrox.maxHp * pyrox.str)
  })
  it('the app lists the HP of the beasts the server fights with', () => {
    const swift = readFileSync(join(root, '../Hexbound/Hexbound/Models/WorldBeast.swift'), 'utf8')
    for (const b of WORLD_BEASTS) expect(swift).toContain(`"${b.name}", ${b.level}, ${b.hp},`)
  })
  it('in that gear, half the points: a real fight at the end of a dungeon; all the points: an edge, not a given', async () => {
    for (const slug of [...CODE, ...LIVE]) {
      const [first, last, full] = [await wins(foe(slug, 1), 0.5, 120), await wins(foe(slug, 10), 0.5, 120), await wins(foe(slug, 10), 1, 120)]
      expect(first, `${slug} 1`).toBeGreaterThan(82)
      expect(first, `${slug} 1`).toBeLessThan(97)
      expect(last, `${slug} 10`).toBeGreaterThan(52)
      expect(last, `${slug} 10`).toBeLessThan(82)
      expect(full, `${slug} 10, all points`).toBeGreaterThan(last + 12)
    }
    // At the end of the late dungeons no class is left far behind.
    for (const slug of LIVE.slice(1)) {
      const by = await Promise.all(CLASSES.map(async (c) => mean(await bossWins(c, foe(slug, 10), 0.5, 240))))
      expect(Math.max(...by) - Math.min(...by), `${slug} 10: ${by.map(Math.round).join('/')}`).toBeLessThan(27)
    }
    for (const b of WORLD_BEASTS) {
      const w = await wins(beastEnemy(b), 0.5, 120)
      expect(w, b.name).toBeGreaterThan(52)
      expect(w, b.name).toBeLessThan(82)
    }
  }, 180_000)
  it('the hands are worth more than the dice alone, and rares are no longer enough', async () => {
    for (const slug of ['desecrated_catacombs', 'volcanic_forge', 'frozen_abyss']) {
      const f = foe(slug, 10)
      const [auto, hands, rares] = [await duel(f, { n: 100 }), await duel(f, { n: 100, hands: true }), await duel(f, { n: 100, kit: { base: 'rare', share: 0, points: 0.5 } })]
      expect(hands, `${slug} 10 by hand`).toBeGreaterThan(auto + 10)
      expect(rares, `${slug} 10 in rares`).toBeLessThan(auto - 25)
    }
  }, 120_000)
  it('a boss above the hero: two levels are a hard fight, four take the hands, seven the best gear, ten are a wall', async () => {
    const best = { base: 'epic', share: 0, points: 1 }, kit = (L: number) => ({ base: 'rare', ...expectedKit(L), points: 0.5 })
    for (const slug of CODE) {
      const f = foe(slug, 10), at = (gap: number, o: object) => duel(f, { n: 80, level: f.level - gap, gap: (h, b) => levelGap(h, b), ...o })
      const [level, two, four, fourHands] = [await at(0, { kit: kit(f.level) }), await at(2, { kit: kit(f.level - 2) }), await at(4, { kit: kit(f.level - 4) }), await at(4, { kit: kit(f.level - 4), hands: true })]
      expect(two, `${slug}: two above`).toBeLessThan(level - 10)
      expect(four, `${slug}: four above, auto`).toBeLessThan(25)
      expect(fourHands, `${slug}: four above, by hand`).toBeGreaterThan(four + 10)
      expect(fourHands, `${slug}: four above, by hand`).toBeLessThan(65)
      const [seven, sevenHands, ten] = [await at(7, { kit: best }), await at(7, { kit: best, hands: true }), await at(10, { kit: best, hands: true })]
      expect(seven, `${slug}: seven above, best gear, auto`).toBeLessThan(30)
      expect(sevenHands, `${slug}: seven above, best gear, by hand`).toBeLessThan(70)
      expect(ten, `${slug}: ten above, best gear, by hand`).toBeLessThan(10)
    }
  }, 180_000)
})
