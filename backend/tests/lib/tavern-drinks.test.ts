/** Grotmund's drinks (ECONOMY_RULES R22.1): what each does in the fight, and who gets one. */
import { describe, expect, it, vi } from 'vitest'

vi.mock('@/lib/prisma', () => ({ prisma: {} }))
import {
  aiDecide, createDiceState, pourDrink, publicView, REMEMBERED, resolveRound, rollRound, validateAction,
  zoneOf, type DiceState, type SideInit,
} from '@/lib/game/dice'
import { createSeededRng } from '@/lib/game/combat'
import {
  DRINK_EFFECTS, DRINK_IDS, drinkForFight, drinkPrice, drinkRefusal, drinkWorksIn, killersOf, type DrinkId,
} from '@/lib/game/tavern-drinks'

const side = (id: string, extra: Partial<SideInit> = {}): SideInit => ({ id, name: id, maxHp: 9000, hit: 100, agi: 30, ...extra })
const fight = (drink?: DrinkId, seed = 7): DiceState => {
  const s = createDiceState(side('p'), side('o', { boss: true }))
  if (drink) pourDrink(s, DRINK_EFFECTS[drink])
  rollRound(s, createSeededRng(seed))
  return s
}
const next = (s: DiceState, n: number) => resolveRound(s, createSeededRng(100 + n), createSeededRng(200 + n))

describe('the drinks in a fight', () => {
  it('each mug gives more Focus to start with', () => {
    expect((['beer_1', 'beer_2', 'beer_3'] as const).map((d) => fight(d).p.focus)).toEqual([3, 4, 5])
  })

  it('flooded: three rounds of heads he cannot touch, then his hand is his again', () => {
    for (let seed = 1; seed < 40; seed++) {
      const s = fight('beer_3', seed)
      for (let round = 1; round <= 3; round++) {
        expect(s.round).toBe(round)
        expect(zoneOf(s.roll.p.a)).toBe('head')
        expect(publicView(s).drink).toMatchObject({ id: 'beer_3', blood_throws: true })
        expect(validateAction(s, 'p', { type: 'reroll', die: 'a' })).toBe('blood_throws')
        expect(validateAction(s, 'p', { type: 'reroll', die: 'd' })).toBeNull()
        expect(aiDecide(s, 'p')?.die).not.toBe('a')
        next(s, round)
      }
      expect(publicView(s).drink?.blood_throws).toBe(false)
      expect(validateAction(s, 'p', { type: 'reroll', die: 'a' })).toBeNull()
    }
  })

  it('flooded: the same dice are thrown as without it, and the foe hits harder', () => {
    const dry = fight(undefined, 3), wet = fight('beer_3', 3)
    expect(wet.roll.o).toEqual(dry.roll.o)
    expect(wet.roll.p.d).toBe(dry.roll.p.d)
    expect(wet.o.hit).toBe(110)
  })

  it('water: the foe misses the first round and only the first', () => {
    const s = fight('water')
    const blows = (n: number) => next(s, n).filter((e) => e.t === 'strike' && e.from === 'o' && e.out !== 'stunned').length
    expect(publicView(s).o.stunned).toBe(true)
    expect(blows(1)).toBe(0)
    expect(blows(2)).toBeGreaterThan(0)
  })

  it('blood: the first wound stays, and blows there take half', () => {
    let halved = 0
    for (let seed = 1; seed < 30; seed++) {
      const s = fight('blood', seed)
      for (let n = 1; n < 12 && !s.finished; n++) {
        const scar = s.drink?.scar
        for (const e of next(s, seed * 50 + n)) {
          if (e.t !== 'strike' || e.from !== 'o') continue
          const known = e.runes.includes(REMEMBERED)
          if (known) halved++
          if (scar && e.dmg > 0) expect(known).toBe(e.zone === scar)
        }
        if (scar) expect(s.drink?.scar).toBe(scar)
      }
    }
    expect(halved).toBeGreaterThan(20)
  })

  it('a fight without a drink says so', () => {
    expect(publicView(fight()).drink).toBeNull()
  })
})

describe('who gets one', () => {
  const o = { held: null as DrinkId | null, takenToday: false, killed: true }

  it('costs what was agreed, in wins of his level', () => {
    expect(DRINK_IDS.map((d) => drinkPrice(d, 1))).toEqual([300, 450, 750, 1500, 1200])
    expect(drinkPrice('beer_1', 50)).toBeGreaterThan(drinkPrice('beer_1', 20))
  })

  it('pours mugs in order and mixes nothing', () => {
    expect(drinkRefusal('beer_1', o)).toBeNull()
    expect(drinkRefusal('beer_2', o)).toBe('too_early')
    expect(drinkRefusal('beer_2', { ...o, held: 'beer_1' })).toBeNull()
    expect(drinkRefusal('beer_3', { ...o, held: 'beer_1' })).toBe('too_early')
    expect(drinkRefusal('beer_1', { ...o, held: 'beer_3' })).toBe('drunk')
    expect(drinkRefusal('water', { ...o, held: 'beer_1' })).toBe('no_mixing')
    expect(drinkRefusal('beer_1', { ...o, held: 'water' })).toBe('no_mixing')
    expect(drinkRefusal('water', { ...o, takenToday: true })).toBe('tomorrow')
    expect(drinkRefusal('blood', { ...o, killed: false })).toBe('nobody_killed_you')
  })

  it('works on bosses and beasts, never on a player', () => {
    expect(['pvp', 'bot', 'descent', 'dungeon_rush', 'quest_boss'].some(drinkWorksIn)).toBe(false)
    expect(drinkWorksIn('dungeon_boss') && drinkWorksIn('world_beast')).toBe(true)
  })

  const db = (drink: DrinkId | null, killers: string[]) => ({
    minigameSession: { findUnique: vi.fn(async () => (drink ? { status: 'held', secretData: { drink } } : null)) },
    pvpMatch: {
      findFirst: vi.fn(async (q: { where: { opponentSnapshot: { equals: string } } }) =>
        killers.includes(q.where.opponentSnapshot.equals) ? { id: 'm' } : null),
      findMany: vi.fn(async () => killers.map((character_name) => ({ opponentSnapshot: { character_name } }))),
    },
  }) as never

  it('keeps the blood for the one who killed him', async () => {
    expect(await drinkForFight(db('blood', ['Vorn']), 'h', 'dungeon_boss', 'Vorn')).toBe('blood')
    expect(await drinkForFight(db('blood', ['Vorn']), 'h', 'dungeon_boss', 'Other')).toBeNull()
    expect(await drinkForFight(db('beer_1', []), 'h', 'world_beast', 'Other')).toBe('beer_1')
    expect(await drinkForFight(db('beer_1', []), 'h', 'pvp', 'Other')).toBeNull()
  })

  it('names each killer once', async () => {
    expect(await killersOf(db(null, ['A', 'B', 'A', 'C', 'D']), 'h')).toEqual(['A', 'B', 'C'])
  })
})
