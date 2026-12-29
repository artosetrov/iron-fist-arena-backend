import { beforeEach, describe, expect, it, vi } from 'vitest'

const { findUnique } = vi.hoisted(() => ({ findUnique: vi.fn() }))
vi.mock('@/lib/prisma', () => ({ prisma: { character: { findUnique, update: vi.fn() } } }))
vi.mock('../../src/lib/game/config', () => ({
  getGameConfig: async (_k: string, fallback: unknown) => fallback,
  getGameConfigs: async (defaults: Record<string, unknown>) => defaults,
}))

import { diceHitProfile } from '@/lib/game/combat'
import { loadCombatCharacter } from '@/lib/game/combat-loader'

const piece = (baseStats: Record<string, number>, over: Record<string, unknown> = {}) =>
  ({ upgradeLevel: 0, rolledStats: null, durability: 100, item: { baseStats }, ...over })
const hero = (over: Record<string, unknown> = {}) => ({
  id: 'h', characterName: 'Bloodtooth', class: 'warrior', level: 12, prestigeLevel: 0,
  str: 43, agi: 10, vit: 17, end: 13, int: 9, wis: 10, luk: 10, cha: 10,
  maxHp: 572, currentHp: 572, lastHpUpdate: new Date(), armor: 132, magicResist: 24,
  avatar: null, combatStance: null, zoneProfile: null, characterSkills: [], characterPassives: [], equipment: [],
  ...over,
})
const load = (over: Record<string, unknown> = {}) => {
  findUnique.mockResolvedValue(hero(over))
  return loadCombatCharacter('h')
}

describe('what a hero fights with', () => {
  beforeEach(() => findUnique.mockReset())

  it('a weapon adds its attributes to the fight, with its roll and its sharpening', async () => {
    const armed = await load({ equipment: [piece({ str: 16, agi: 8 }, { rolledStats: { str: 2 }, upgradeLevel: 3 })] })
    expect([armed.str, armed.agi]).toEqual([43 + 16 + 2 + 3, 10 + 8 + 3])
  })

  it('and so it hits harder', async () => {
    const bare = await load()
    const armed = await load({ equipment: [piece({ str: 16 })] })
    const hit = async (h: typeof bare) => (await diceHitProfile(h, bare)).hit
    // 1.9 a point of STR, 24 for the level: 105.7 bare, 136.1 with the sword.
    expect((await hit(armed)) / (await hit(bare))).toBeCloseTo(136.1 / 105.7, 1)
  })

  it('a broken thing adds nothing; a thing in the bag is never asked for', async () => {
    expect((await load({ equipment: [piece({ str: 16 }, { durability: 0 })] })).str).toBe(43)
    expect(findUnique.mock.calls[0][0].select.equipment.where).toEqual({ isEquipped: true })
  })

  it('health, armor and resist are taken as stored: the gear is in them already', async () => {
    const armed = await load({ equipment: [piece({ vit: 12, end: 6 })] })
    expect([armed.vit, armed.maxHp, armed.armor]).toEqual([29, 572, 132])
  })
})
