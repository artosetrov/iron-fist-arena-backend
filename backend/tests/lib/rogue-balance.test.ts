import { describe, expect, it, vi } from 'vitest'
import { existsSync, readFileSync } from 'node:fs'
import { join } from 'node:path'

vi.mock('@/lib/prisma', () => ({ prisma: {} }))
vi.mock('../../src/lib/game/config', () => ({
  getGameConfig: async (_k: string, fallback: unknown) => fallback,
  getGameConfigs: async (defaults: Record<string, unknown>) => defaults,
}))

import { COMBAT } from '@/lib/game/balance'
import { diceHitProfile, type CharacterStats } from '@/lib/game/combat'

const root = join(__dirname, '../..')
const hero = (cls: string, armor: number): CharacterStats => ({
  id: cls, name: cls, class: cls, level: 40, str: 100, agi: 100, vit: 50, end: 50, int: 100, wis: 10, luk: 0, cha: 0,
  maxHp: 1000, armor, magicResist: 0, combatStance: { attack: 'chest', defense: 'chest' },
}) as CharacterStats

describe('rogue and mage balance', () => {
  // The share of a strike that armor lets through, against no armor at all.
  const through = async (cls: string, armor: number) =>
    (await diceHitProfile(hero(cls, 0), hero('warrior', armor))).hit / (await diceHitProfile(hero(cls, 0), hero('warrior', 0))).hit

  it('poison keeps its edge over a plain strike on heavy armor', async () => {
    expect(await through('warrior', 400)).toBeCloseTo(1 - COMBAT.MAX_RESIST_REDUCTION, 1)
    expect(await through('rogue', 400)).toBeCloseTo(1 - COMBAT.POISON_MAX_RESIST_REDUCTION, 1)
    expect(await through('rogue', 400)).toBeGreaterThan(await through('warrior', 400))
  })
  it('light armor is as before: 30% ignored, no ceiling in play', async () => {
    expect(await through('rogue', 60)).toBeCloseTo(100 / 142, 1)
  })

  it('magic has its own ceiling, and only heavy resist meets it', async () => {
    const mage = async (magicResist: number) =>
      (await diceHitProfile(hero('mage', 0), { ...hero('warrior', 0), magicResist })).hit / (await diceHitProfile(hero('mage', 0), hero('warrior', 0))).hit
    expect(await mage(60)).toBeCloseTo(100 / 160, 1)
    expect(await mage(180)).toBeCloseTo(1 - COMBAT.MAGIC_MAX_RESIST_REDUCTION, 1)
  })

  it('a mage has a weapon of his own at every step a warrior does', () => {
    type Row = { id: string; type: string; level: number; cls: string | null; stats: Record<string, number> }
    const items = (JSON.parse(readFileSync(join(root, 'scripts/data/item-catalog.snapshot.json'), 'utf8')) as { items: Row[] }).items
    const comet = items.find((i) => i.id === 'wpn_captive_comet')
    const warrior = items.find((i) => i.id === 'wpn_worldbreaker')
    const sum = (i?: Row) => Object.values(i?.stats ?? {}).reduce((a, b) => a + b, 0)
    expect([comet?.cls, comet?.level, sum(comet)]).toEqual(['mage', 30, sum(warrior)])
    const art = join(root, '../Hexbound/Hexbound/Resources/Assets.xcassets/Items')
    for (const id of ['wpn_captive_comet', 'chest_hedge_robe', 'chest_battle_robe', 'glove_cinderhand', 'glove_inkstained', 'glove_cutpurse', 'legs_rooftop']) {
      expect(existsSync(join(art, `${id}.imageset/${id}@3x.png`)), id).toBe(true)
    }
  })

  it("a rogue weapon keeps up with the warrior's", () => {
    type Row = { id: string; type: string; rarity: string; level: number; cls: string | null; stats: Record<string, number> }
    const items = (JSON.parse(readFileSync(join(root, 'scripts/data/item-catalog.snapshot.json'), 'utf8')) as { items: Row[] }).items
    const best = (cls: string, level: number) => Math.max(...items
      .filter((i) => i.type === 'weapon' && i.cls === cls && i.level <= level)
      .map((i) => Object.values(i.stats).reduce((a, b) => a + b, 0)))
    for (const level of [10, 30, 40, 50]) expect(best('rogue', level) / best('warrior', level), `L${level}`).toBeGreaterThan(0.95)
    const art = join(root, '../Hexbound/Hexbound/Resources/Assets.xcassets/Items')
    for (const id of ['wpn_gutter_kisses', 'wpn_widowmakers', 'wpn_nightreapers', 'wpn_quiet_pair']) {
      expect(existsSync(join(art, `${id}.imageset/${id}@3x.png`)), id).toBe(true)
    }
  })

  it('the migration inserts what the snapshot holds', () => {
    type Row = { id: string; level: number; buy: number; sell: number; drop: number; stats: Record<string, number> }
    const items = (JSON.parse(readFileSync(join(root, 'scripts/data/item-catalog.snapshot.json'), 'utf8')) as { items: Row[] }).items
    const sql = ['20261225_rogue_weapons', '20261225c_mage_rogue_gear']
      .map((m) => readFileSync(join(root, `prisma/migrations/${m}/migration.sql`), 'utf8')).join('\n')
    const rows = [...sql.matchAll(/uuid\(\), '(\w+)', '(?:[^']|'')+', '\w+', '\w+', (\d+), (?:'\w+'|NULL), '(\{.*?\})'::jsonb, (\d+), (\d+), '(?:[^']|'')+', ([\d.]+)/g)]
    expect(rows).toHaveLength(11)
    for (const [, id, level, stats, buy, sell, drop] of rows) {
      const item = items.find((i) => i.id === id)
      expect([+level, JSON.parse(stats), +buy, +sell, +drop], id).toEqual([item?.level, item?.stats, item?.buy, item?.sell, item?.drop])
    }
  })
})
