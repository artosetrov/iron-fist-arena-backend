import { describe, expect, it, vi } from 'vitest'
import { existsSync, readFileSync } from 'node:fs'
import { join } from 'node:path'

vi.mock('@/lib/prisma', () => ({ prisma: {} }))

import { broodMigrationSql } from '../../scripts/brood-migration-sql'
import { ARMOUR_SLOTS, BROOD_ITEMS, BROOD_SETS, EFFECT_POWER, setPowerFor, type BroodEffect } from '@/lib/game/brood-sets'
import {
  WORLD_BEASTS, beastDrops, beastTable, beastUnlockLevel, isFirstWinOfDay, pickBeastDrop, worldBeast,
} from '@/lib/game/world-beasts'
import { applyAction, createDiceState, playerStrikesFirst, previewStrike, resolveRound, rollRound, type DiceState } from '@/lib/game/dice'

const root = join(__dirname, '../..')
const CLASSES = ['warrior', 'tank', 'mage', 'rogue'] as const
const ids = (set: BroodEffect, slots: readonly string[]) => slots.map((s) => `brood_${set}_${s}`)
const full = (set: BroodEffect) => ids(set, [...ARMOUR_SLOTS, 'weapon'])

describe('the catalog', () => {
  it('is 81 different items with different names', () => {
    expect(BROOD_ITEMS).toHaveLength(81)
    expect(new Set(BROOD_ITEMS.map((i) => i.catalogId)).size).toBe(81)
    expect(new Set(BROOD_ITEMS.map((i) => i.name)).size).toBe(81)
    expect(BROOD_SETS).toHaveLength(13)
  })
  it('is what the migration inserts', () => {
    expect(readFileSync(join(root, 'prisma/migrations/20261225_brood_sets/migration.sql'), 'utf8')).toBe(broodMigrationSql())
  })
  it('has its art in the app', () => {
    const items = join(root, '../Hexbound/Hexbound/Resources/Assets.xcassets/Items')
    for (const i of BROOD_ITEMS) expect(existsSync(join(items, `${i.imageKey}.imageset/${i.imageKey}@3x.png`)), i.imageKey).toBe(true)
  })
  it('gives every item whole, positive stats', () => {
    for (const i of BROOD_ITEMS) for (const v of Object.values(i.stats)) expect(Number.isInteger(v) && v > 0, i.catalogId).toBe(true)
  })
})

describe('worn pieces', () => {
  it('step at 2, 4 and 5, and the weapon doubles the effect', () => {
    expect(setPowerFor(ids('black_sun', ['helmet']), false)).toBeNull()
    expect(setPowerFor(ids('black_sun', ['helmet', 'chest']), false)).toMatchObject({ strike: 1.05, take: 1, effect: null })
    expect(setPowerFor(ids('black_sun', ['helmet', 'chest', 'belt', 'boots']), false)).toMatchObject({ take: 0.95, effect: null })
    expect(setPowerFor(ids('black_sun', ARMOUR_SLOTS), false)).toMatchObject({ effect: 'black_sun', power: EFFECT_POWER.black_sun[0] })
    expect(setPowerFor(full('black_sun'), false)).toMatchObject({ effect: 'black_sun', power: EFFECT_POWER.black_sun[1] })
  })
  it('the weapon never stands in for the fifth armour piece', () => {
    expect(setPowerFor(ids('nobody', ['helmet', 'chest', 'belt', 'boots', 'weapon']), false)?.effect).toBeNull()
  })
  it("Skargath's Hide sleeps against players", () => {
    const hide = [...ids('skargaths_hide', ARMOUR_SLOTS), 'brood_skargaths_hide_weapon_mage']
    expect(setPowerFor(hide, false)).toBeNull()
    expect(setPowerFor(hide, true)).toMatchObject({ effect: 'skargaths_hide', power: EFFECT_POWER.skargaths_hide[1] })
  })
  it('ignores everything else', () => expect(setPowerFor(['wpn_excalibur', 'nope'], true)).toBeNull())
})

// Faces: 0 head, 2 chest, 4 legs. rng 0.5 = no variance, no slip under 50%.
const mid = () => 0.5
function duel(p?: BroodEffect, o?: BroodEffect, roll = { p: { a: 2, d: 0 }, o: { a: 2, d: 0 } }): DiceState {
  const side = (id: string, set: BroodEffect | undefined, agi: number) =>
    ({ id, name: id, maxHp: 1000, hit: 100, agi, set: set ? setPowerFor(full(set), true) : null })
  const s = createDiceState(side('p', p, 20), side('o', o, 10))
  rollRound(s, mid)
  s.roll = JSON.parse(JSON.stringify(roll)); s.acted = { p: null, o: null }
  return s
}
const strikes = (ev: ReturnType<typeof resolveRound>, from: string) => ev.flatMap((e) => (e.t === 'strike' && e.from === from ? [e] : []))

describe('set effects in a duel', () => {
  it('a preview shows the damage the strike then does', () => {
    for (const set of ['black_sun', 'silent_snow', 'seven_scars', 'permafrost'] as const) {
      const s = duel(set)
      s.p.hp = 600
      const expected = previewStrike(s, 'p').expected
      expect(Math.abs(strikes(resolveRound(s, mid, mid), 'p')[0].dmg - expected), set).toBeLessThanOrEqual(1)
    }
  })
  it('Seven Scars: a hit taken makes the next strike harder, once', () => {
    const s = duel('seven_scars')
    const before = previewStrike(s, 'p').expected
    resolveRound(s, mid, mid)
    s.roll = { p: { a: 2, d: 0 }, o: { a: 2, d: 0 } }
    expect(previewStrike(s, 'p').expected).toBeCloseTo(before * 1.24, -1)
  })
  it('Living Palisade heals on a block', () => {
    const s = duel('living_palisade', undefined, { p: { a: 2, d: 2 }, o: { a: 2, d: 0 } })
    s.p.hp = 500
    const ev = resolveRound(s, mid, mid)
    expect(ev.find((e) => e.t === 'rune' && e.fx === 'heal')).toMatchObject({ rune: 'Living Palisade', value: 80 })
    expect(s.p.hp).toBe(580)
  })
  it('Spore Whisper bites after a head hit, Rotshade after a leg hit', () => {
    for (const [set, a] of [['spore_whisper', 0], ['rotshade', 4]] as const) {
      const s = duel(set, undefined, { p: { a, d: 0 }, o: { a: 2, d: 2 } })
      resolveRound(s, mid, mid)
      expect(s.o.dots, set).toHaveLength(1)
      const chest = duel(set)
      resolveRound(chest, mid, mid)
      expect(chest.o.dots, set).toHaveLength(0)
    }
  })
  it('Frozen Wrath breaks the guard on the second hit in one place', () => {
    const s = duel('frozen_wrath')
    expect(strikes(resolveRound(s, mid, mid), 'p')[0].opens).toBe(false)
    s.roll = { p: { a: 3, d: 0 }, o: { a: 2, d: 0 } }
    expect(strikes(resolveRound(s, mid, mid), 'p')[0].opens).toBe(true)
    expect(s.o.opened).toBe(2)
  })
  it("Permafrost weakens the foe's next strike after a block", () => {
    const s = duel('permafrost', undefined, { p: { a: 2, d: 2 }, o: { a: 2, d: 0 } })
    resolveRound(s, mid, mid)
    s.roll = { p: { a: 2, d: 0 }, o: { a: 2, d: 0 } }
    const chilled = previewStrike(s, 'o').expected
    s.o.setState = {}
    expect(chilled).toBeCloseTo(previewStrike(s, 'o').expected * 0.6, -1)
  })
  it('Stopped Hour: the first reroll is free, the second is not', () => {
    const s = duel('stopped_hour')
    s.p.focus = 4
    applyAction(s, 'p', { type: 'reroll', die: 'a' }, mid)
    expect(s.p.focus).toBe(4)
    applyAction(s, 'p', { type: 'reroll', die: 'a' }, mid)
    expect(s.p.focus).toBe(4 - s.cfg.REROLL_COST)
  })
  it('Silent Snow opens the fight for the slower side too, first round only', () => {
    const s = duel(undefined, 'silent_snow')
    expect(playerStrikesFirst(s)).toBe(false)
    s.round = 3
    expect(playerStrikesFirst(s)).toBe(true)
  })
  it('Last Wall holds once, at 1 health', () => {
    const s = duel(undefined, 'last_wall', { p: { a: 2, d: 0 }, o: { a: 2, d: 0 } })
    s.o.hp = 5
    resolveRound(s, () => 0.4, mid)
    expect(s.finished).toBe(false)
    expect(s.o.hp).toBe(1)
    s.roll = { p: { a: 2, d: 0 }, o: { a: 2, d: 0 } }
    resolveRound(s, () => 0.4, mid)
    expect(s.winner).toBe('p')
  })
  it('Nobody slips through a block at half force', () => {
    const s = duel('nobody', undefined, { p: { a: 2, d: 0 }, o: { a: 2, d: 2 } })
    expect(strikes(resolveRound(s, () => 0.4, mid), 'p')[0]).toMatchObject({ out: 'pierce' })
    const t = duel('nobody', undefined, { p: { a: 2, d: 0 }, o: { a: 2, d: 2 } })
    expect(strikes(resolveRound(t, () => 0.6, mid), 'p')[0]).toMatchObject({ out: 'blocked', dmg: 0 })
  })
  it("Forgotten Name silences the foe's guard rune", () => {
    const make = (set?: BroodEffect) => {
      const s = duel(set)
      s.o.grd = Array(6).fill('mage.barrier')
      return previewStrike(s, 'p').expected
    }
    const plain = previewStrike(duel(), 'p').expected
    expect(make()).toBeLessThan(plain)
    expect(make('forgotten_name')).toBeGreaterThanOrEqual(plain)
  })
  it("Skargath's Hide feeds on the damage", () => {
    const s = duel('skargaths_hide')
    s.p.hp = 500
    const hit = strikes(resolveRound(s, mid, mid), 'p')[0]
    expect(hit.heal).toBe(Math.floor(hit.dmg * EFFECT_POWER.skargaths_hide[0]))
  })
})

describe('world beasts', () => {
  it('each holds five armour pieces or one weapon for every class', () => {
    for (const b of WORLD_BEASTS) for (const c of CLASSES) {
      expect(beastDrops(b, c), `${b.id} ${c}`).toHaveLength(b.holds === 'armour' ? 5 : 1)
    }
  })
  it('stand at points the map has', () => {
    const map = readFileSync(join(root, '../Hexbound/Hexbound/Views/Dungeon/OpenWorld/WorldMap.swift'), 'utf8')
    for (const b of WORLD_BEASTS) expect(map).toContain(`WorldSpot("${b.spot}"`)
  })
  it('give the missing piece first and never under 5% (R6.4)', () => {
    const b = worldBeast('beast_snuffer')!
    const all = beastDrops(b, 'mage')
    const owned = new Set(all.slice(1).map((i) => i.catalogId))
    for (let i = 0; i < 50; i++) expect(pickBeastDrop(b, 'mage', owned, () => 0.1)?.catalogId).toBe(all[0].catalogId)
    expect(pickBeastDrop(b, 'mage', owned, () => 0.99)).toBeNull()
    for (const x of WORLD_BEASTS) expect(x.dropChance).toBeGreaterThanOrEqual(5)
  })
  it('hide until the level of their tier', () => {
    expect(WORLD_BEASTS.map(beastUnlockLevel)).toEqual([30, 30, 40, 40, 50, 50])
    const table = beastTable('rogue', 41, new Set(['beast_rootmother']), 20)
    expect(table.filter((b) => b.unlocked)).toHaveLength(4)
    expect(table[0]).toMatchObject({ beaten_today: true, set_name: 'Rotshade' })
  })
  it("pay only the day's first win", async () => {
    const db = { pvpMatch: { findFirst: vi.fn(async () => ({ id: 'first' })) } } as never
    const at = { playedAt: new Date('2026-12-25T10:00:00Z'), bossKey: 'beast_snuffer' }
    expect(await isFirstWinOfDay(db, 'hero', { id: 'first', ...at })).toBe(true)
    expect(await isFirstWinOfDay(db, 'hero', { id: 'second', ...at })).toBe(false)
  })
})
