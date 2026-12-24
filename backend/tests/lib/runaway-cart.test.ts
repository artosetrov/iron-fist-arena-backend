import { describe, expect, it } from 'vitest'
import {
  chestOdds,
  chestOddsList,
  minRideSeconds,
  parseRideSecret,
  RIDE_CARRY_CEILING,
  RIDE_DEPTHS,
  RIDE_MAX_GOLD,
  rollChestTier,
  rollRideSecret,
  SECRET_CHEST_GOLD_MAX,
  SECRET_CHEST_GOLD_MIN,
  SECRET_CHEST_PITY,
  settleRide,
  tierWithPity,
} from '@/lib/game/runaway-cart'

const sum = (odds: Record<string, number>) => Object.values(odds).reduce((a, b) => a + b, 0)

describe('chest odds', () => {
  it('add up to 100 % at every level and to 5 % of gear', () => {
    for (const level of [1, 6, 8, 12, 13, 50]) {
      const odds = chestOdds(level)
      expect(sum(odds)).toBeCloseTo(100, 6)
      expect(odds.rare + odds.epic + odds.legendary).toBeCloseTo(5, 6)
    }
  })

  it('never promise gear the catalog does not have yet', () => {
    expect(chestOddsList(6).map((o) => o.tier)).toEqual(['gold', 'potion', 'rare'])
    expect(chestOddsList(10).map((o) => o.tier)).toEqual(['gold', 'potion', 'rare', 'epic'])
    expect(chestOddsList(20).map((o) => o.tier)).toEqual(['gold', 'potion', 'rare', 'epic', 'legendary'])
  })

  it('roll what they say', () => {
    expect(rollChestTier(20, () => 0)).toBe('gold')
    expect(rollChestTier(20, () => 0.779)).toBe('gold')
    expect(rollChestTier(20, () => 0.781)).toBe('potion')
    expect(rollChestTier(20, () => 0.951)).toBe('rare')
    expect(rollChestTier(20, () => 0.9925)).toBe('epic')
    expect(rollChestTier(20, () => 0.9995)).toBe('legendary')
    expect(rollChestTier(6, () => 0.9995)).toBe('rare')
  })
})

describe('guarantee', () => {
  it('turns the 20th chest without gear into rare gear', () => {
    expect(tierWithPity('gold', SECRET_CHEST_PITY - 2)).toBe('gold')
    expect(tierWithPity('gold', SECRET_CHEST_PITY - 1)).toBe('rare')
    expect(tierWithPity('potion', SECRET_CHEST_PITY - 1)).toBe('rare')
  })

  it('never lowers a better roll', () => {
    expect(tierWithPity('legendary', SECRET_CHEST_PITY - 1)).toBe('legendary')
  })
})

describe('ride secret', () => {
  it('keeps the gold inside the promised range', () => {
    for (const r of [0, 0.5, 0.999999]) {
      const { gold } = rollRideSecret(20, () => r)
      expect(gold).toBeGreaterThanOrEqual(SECRET_CHEST_GOLD_MIN)
      expect(gold).toBeLessThanOrEqual(SECRET_CHEST_GOLD_MAX)
    }
  })

  it('survives the JSON column and refuses anything else', () => {
    const secret = rollRideSecret(20, () => 0.1)
    expect(parseRideSecret(JSON.parse(JSON.stringify(secret)))).toEqual(secret)
    expect(parseRideSecret({ spawnCount: 160 })).toBeNull()
    expect(parseRideSecret(null)).toBeNull()
  })
})

describe('settleRide', () => {
  const ride = { depth: 1, carried: 50, tipped: false, gem: false }

  it('pays what was carried, half of it from a tipped cart', () => {
    expect(settleRide(ride).gold).toBe(50)
    expect(settleRide({ ...ride, carried: 51, tipped: true }).gold).toBe(25)
  })

  it('bounds the claim by depth and by the cap', () => {
    expect(settleRide({ ...ride, carried: 9999 }).gold).toBe(RIDE_CARRY_CEILING[0])
    expect(settleRide({ ...ride, depth: 3, carried: 9999 }).gold).toBe(RIDE_MAX_GOLD)
    expect(settleRide({ ...ride, depth: 99, carried: 9999, tipped: true }).gold).toBe(RIDE_MAX_GOLD)
    expect(settleRide({ ...ride, carried: -5 }).gold).toBe(0)
  })

  it('has its gem only in the last depth', () => {
    expect(settleRide({ ...ride, depth: 2, gem: true }).gems).toBe(0)
    expect(settleRide({ ...ride, depth: RIDE_DEPTHS, gem: true }).gems).toBe(1)
  })
})

describe('minRideSeconds', () => {
  it('asks for whole depths, and lets a tipped cart end its last one early', () => {
    expect(minRideSeconds(1, true)).toBe(0)
    expect(minRideSeconds(3, false)).toBeCloseTo(57)
    expect(minRideSeconds(3, true)).toBeCloseTo(38)
  })
})
