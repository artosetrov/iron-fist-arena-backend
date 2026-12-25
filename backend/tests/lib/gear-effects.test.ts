import { describe, expect, it, vi } from 'vitest'
import { readFileSync } from 'node:fs'
import { join } from 'node:path'

vi.mock('@/lib/prisma', () => ({ prisma: {} }))

import { createDiceState, previewStrike, resolveRound, type DiceState } from '@/lib/game/dice'
import { TROPHY_ITEMS } from '@/lib/game/dungeon-loot'
import { GEAR_EFFECTS, gearPowerFor, gearText, type GearPower, type GearSlot } from '@/lib/game/gear-effects'
import { traitText, WEAPON_TRAITS } from '@/lib/game/weapon-traits'
import { loadFightGear } from '@/lib/game/world-beasts'
import { gearEffectsSql } from '../../scripts/generate-gear-effects-migration'

const HEAD = 0, CHEST = 2, LEGS = 4

/** One round with the dice fixed: p strikes `atk` into `foeGuard`, o strikes `foeAtk` into `guard`. */
function duel(o: { p?: GearPower; o?: GearPower; atk: number; foeGuard: number; foeAtk?: number; guard?: number; hpP?: number; hpO?: number; rng?: () => number }): DiceState {
  const s = createDiceState(
    { id: 'a', name: 'a', maxHp: 1000, hp: o.hpP ?? 500, hit: 100, agi: 9, gear: o.p },
    { id: 'b', name: 'b', maxHp: 1000, hp: o.hpO ?? 500, hit: 100, agi: 1, gear: o.o })
  s.roll = { p: { a: o.atk, d: o.guard ?? CHEST }, o: { a: o.foeAtk ?? HEAD, d: o.foeGuard } }
  resolveRound(s, o.rng ?? (() => 0.5), () => 0.3)
  return s
}
const see = (gear: { p?: GearPower; o?: GearPower }, face: number, guard: number) => {
  const s = createDiceState({ id: 'a', name: 'a', maxHp: 1000, hit: 1000, agi: 9, gear: gear.p }, { id: 'b', name: 'b', maxHp: 1000, hit: 1, agi: 1, gear: gear.o })
  s.roll = { p: { a: face, d: face === HEAD ? CHEST : HEAD }, o: { a: LEGS, d: guard } }
  return previewStrike(s, 'p').expected
}

describe('gear effects in a duel', () => {
  it('each zone has a piece that sharpens a hit and one that softens it, and the preview shows it', () => {
    const zones: Array<[number, number, GearSlot, GearSlot]> = [[HEAD, LEGS, 'ring', 'helmet'], [CHEST, LEGS, 'gloves', 'chest'], [LEGS, CHEST, 'boots', 'legs']]
    for (const [face, guard, edge, armour] of zones) {
      const bare = see({}, face, guard)
      expect(see({ p: { [edge]: 0.1 } }, face, guard) / bare, edge).toBeCloseTo(1.1, 2)
      expect(see({ o: { [armour]: 0.1 } }, face, guard) / bare, armour).toBeCloseTo(0.9, 2)
      for (const [, , e, a] of zones) if (e !== edge) expect(see({ p: { [e]: 0.1 }, o: { [a]: 0.1 } }, face, guard)).toBe(bare)
    }
  })
  it('a block returns part of the blow and heals', () => {
    const block = { atk: CHEST, foeGuard: CHEST, foeAtk: HEAD, guard: LEGS }
    const bare = duel(block)
    expect(bare.p.hp - duel({ ...block, o: { accessory: 0.1 } }).p.hp).toBe(14)
    expect(duel({ ...block, o: { belt: 0.02 } }).o.hp - bare.o.hp).toBe(20)
    expect(duel({ ...block, o: { belt: 0.02 }, hpO: 1000 }).o.hp).toBe(1000)
  })
  it('an amulet gets one try at a killing strike', () => {
    const kill = { atk: CHEST, foeGuard: LEGS, hpO: 50 }
    expect(duel(kill).winner).toBe('p')
    const saved = duel({ ...kill, o: { amulet: 0.6 } })
    expect([saved.finished, saved.o.hp, saved.o.setState?.saved]).toEqual([false, 1, true])
    saved.roll = { p: { a: CHEST, d: HEAD }, o: { a: CHEST, d: LEGS } }
    resolveRound(saved, () => 0.5, () => 0.3)
    expect(saved.winner).toBe('p')
    expect(duel({ ...kill, o: { amulet: 0.4 } }).winner).toBe('p')
  })
  it('a necklace heals from damage, a relic brings Focus', () => {
    const hit = { atk: CHEST, foeGuard: LEGS }
    expect(duel({ ...hit, p: { necklace: 0.1 } }).p.hp - duel(hit).p.hp).toBe(14)
    expect(duel({ ...hit, p: { relic: 0.6 } }).p.focus - duel(hit).p.focus).toBe(1)
    expect(duel({ ...hit, p: { relic: 0.4 } }).p.focus).toBe(duel(hit).p.focus)
  })
})

describe('gear effects on items', () => {
  it('rare and better only; two rings add up', () => {
    expect(gearPowerFor([{ itemType: 'helmet', rarity: 'common' }, { itemType: 'weapon', rarity: 'epic' }])).toBeNull()
    expect(gearPowerFor([{ itemType: 'ring', rarity: 'epic' }, { itemType: 'ring', rarity: 'epic' }])?.ring).toBeCloseTo(0.06)
  })
  it('a better piece is never weaker, and its text carries its number', () => {
    for (const [slot, def] of Object.entries(GEAR_EFFECTS)) {
      expect(def.power.rare, slot).toBeLessThan(def.power.epic)
      expect(def.power.epic, slot).toBeLessThan(def.power.legendary)
      expect(gearText(slot, 'epic')).toContain(`${Math.round(def.power.epic * 100)}%`)
    }
  })
  it('one query loads the set, the trait and the effects of unbroken gear', async () => {
    const findMany = vi.fn(async () => [
      { item: { catalogId: 'wpn_venom_fang', itemType: 'weapon', rarity: 'rare' } },
      { item: { catalogId: 'helm_dread_visor', itemType: 'helmet', rarity: 'epic' } },
    ])
    const got = await loadFightGear({ equipmentInventory: { findMany } } as never, 'hero')
    expect(got).toMatchObject({ set: null, trait: { key: 'poison' }, gear: { helmet: GEAR_EFFECTS.helmet.power.epic } })
    expect(findMany).toHaveBeenCalledWith(expect.objectContaining({ where: { characterId: 'hero', isEquipped: true, durability: { gt: 0 } } }))
  })
  it('rare+ trophy weapons have a trait of their rarity', () => {
    for (const t of TROPHY_ITEMS.filter((x) => x.type === 'weapon')) {
      expect(WEAPON_TRAITS[t.catalogId]?.[1], t.catalogId).toBe(['common', 'uncommon'].includes(t.rarity) ? undefined : t.rarity)
    }
  })
  it('the migration is the generated one', () => {
    expect(readFileSync(join(__dirname, '../../prisma/migrations/20261225e_gear_effects/migration.sql'), 'utf8')).toBe(gearEffectsSql)
    expect(gearEffectsSql).toContain((traitText('trophy_wraith_blade') as string).replace("'", "''"))
  })
})
