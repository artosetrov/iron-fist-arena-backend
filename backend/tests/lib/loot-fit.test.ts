import { describe, expect, it, vi } from 'vitest'

vi.mock('@/lib/prisma', () => ({ prisma: {} }))
vi.mock('@/lib/game/config', () => ({
  getGameConfig: async (_k: string, fallback: unknown) => fallback,
  getGameConfigs: async (defaults: Record<string, unknown>) => defaults,
}))

import { ITEM_TYPE_TO_SLOTS, rivalSlots } from '@/lib/game/equip-slots'
import { getClassDamageFormula } from '@/lib/game/item-balance'
import {
  CLASS_ATTACK_STAT, LOOT_LEVEL_BAND, classStats, fitsWorn, lootLevelWindow, pityRarity, rivalPower, wornPowerBySlot,
} from '@/lib/game/loot-fit'
import { lootTable } from '../../scripts/simulate-loot'

describe('which slot a piece goes to', () => {
  it('twelve kinds of gear, eleven slots', () => {
    expect(Object.keys(ITEM_TYPE_TO_SLOTS)).toHaveLength(12)
    expect(new Set(Object.values(ITEM_TYPE_TO_SLOTS).flat()).size).toBe(11)
  })
  it('a found weapon is weighed against the main hand alone', () => {
    expect(rivalSlots('weapon')).toEqual(['weapon'])
    expect(rivalSlots('necklace')).toEqual(['amulet'])
    expect(rivalSlots('accessory')).toEqual(['relic'])
    expect(rivalSlots('ring')).toEqual(['ring', 'ring2'])
  })
})

describe('does a found piece fit the hero', () => {
  it('a hero in a necklace has an amulet slot that is taken', () => {
    const worn = wornPowerBySlot([{ slot: 'amulet', itemType: 'necklace', power: 80 }, { slot: 'relic', itemType: 'weapon', power: 60 }])
    expect(rivalPower(worn, 'amulet')).toBe(80)
    expect(rivalPower(worn, 'necklace')).toBe(80)
    expect(rivalPower(worn, 'accessory')).toBe(60)
    expect(rivalPower(worn, 'relic')).toBe(60)
    expect(fitsWorn(10, rivalPower(worn, 'amulet'))).toBe(false)
    expect(fitsWorn(72, rivalPower(worn, 'amulet'))).toBe(true)
  })
  it('an empty slot takes anything; of two rings the weaker one is the one to beat', () => {
    expect(rivalPower(wornPowerBySlot([{ slot: 'ring', itemType: 'ring', power: 50 }]), 'ring')).toBe(0)
    const two = wornPowerBySlot([{ slot: 'ring', itemType: 'ring', power: 50 }, { slot: 'ring2', itemType: 'ring', power: 20 }])
    expect(rivalPower(two, 'ring')).toBe(20)
    expect(rivalPower({}, 'helmet')).toBe(0)
    // A row from before slots were written sits where its kind goes first.
    expect(wornPowerBySlot([{ slot: null, itemType: 'necklace', power: 33 }])).toEqual({ amulet: 33 })
  })
  it('a two-handed hero is not handed every dagger for his empty off-hand', () => {
    const worn = wornPowerBySlot([{ slot: 'weapon', itemType: 'weapon', power: 120 }])
    expect(rivalPower(worn, 'weapon')).toBe(120)
  })
  it('another class\'s attack stat counts for a quarter, and the table matches the damage formulas', async () => {
    expect(classStats({ int: 20, vit: 8 }, 'warrior')).toEqual({ int: 5, vit: 8 })
    expect(classStats({ str: 20, agi: 8, wis: 4 }, 'mage')).toEqual({ str: 5, agi: 2, wis: 4 })
    expect(classStats({ agi: 20 }, 'rogue')).toEqual({ agi: 20 })
    expect(classStats({ str: 7 }, 'nobody')).toEqual({ str: 7 })
    for (const [cls, stat] of Object.entries(CLASS_ATTACK_STAT)) expect((await getClassDamageFormula(cls)).stat, cls).toBe(stat)
  })
  it('a drop comes from the levels around the hero and what he beat', () => {
    expect(LOOT_LEVEL_BAND).toBe(6)
    expect(lootLevelWindow(20)).toEqual({ min: 14, max: 22 })
    expect(lootLevelWindow(14, 20)).toEqual({ min: 8, max: 16 })     // a boss above him: what he can soon wear
    expect(lootLevelWindow(30, 20)).toEqual({ min: 14, max: 22 })    // a boss far under him: that boss's gear
    expect(lootLevelWindow(3)).toEqual({ min: 1, max: 5 })
    expect(lootLevelWindow(20, 0)).toEqual(lootLevelWindow(20))
    expect(lootLevelWindow(20, null)).toEqual(lootLevelWindow(20))
  })
  it('a run of empty drops lifts the next one to epic at most', () => {
    expect(pityRarity('common', 0)).toBe('common')
    expect(pityRarity('common', 1)).toBe('uncommon')
    expect(pityRarity('common', 2)).toBe('rare')
    expect(pityRarity('uncommon', 2)).toBe('epic')
    expect(pityRarity('rare', 2)).toBe('epic')
    expect(pityRarity('epic', 2)).toBe('epic')
    expect(pityRarity('legendary', 2)).toBe('legendary')
  })
})

describe('what a drop turns into (scripts/simulate-loot.ts)', () => {
  it('before: nearly every drop was a piece far under the hero; now: none is', () => {
    for (const [cls, level] of [['warrior', 14], ['mage', 20], ['rogue', 30], ['tank', 40]] as const) {
      const [before, now] = [lootTable(cls, level, level, 'before', 3000), lootTable(cls, level, level, 'now', 3000)]
      expect(before.farBelow, `${cls} ${level} before`).toBeGreaterThan(0.85)
      expect(now.farBelow, `${cls} ${level} now`).toBe(0)
      expect(now.fills, `${cls} ${level}: nothing for a slot that is taken`).toBe(0)
    }
  })
  it('a piece that drops is more often a better one, and legendaries are as rare as they were', () => {
    for (const [cls, level] of [['warrior', 14], ['warrior', 20], ['mage', 14], ['rogue', 20]] as const) {
      const [before, now] = [lootTable(cls, level, level, 'before', 4000), lootTable(cls, level, level, 'now', 4000)]
      expect(now.better, `${cls} ${level}`).toBeGreaterThan(before.better)
    }
    for (const level of [14, 20, 30, 40, 50]) {
      const [before, now] = [lootTable('warrior', level, level, 'before', 6000), lootTable('warrior', level, level, 'now', 6000)]
      expect(now.byRarity.legendary, `L${level}`).toBeLessThan(before.byRarity.legendary + 0.01)
      expect(now.byRarity.legendary, `L${level}`).toBeLessThan(0.05)
    }
  })
})
