import { describe, expect, it } from 'vitest'
import { ACTIVE_ARCHETYPE, simulateDayIncome } from '@/lib/game/economy-simulator'
import { DAILY_BONUS_REWARD } from '@/lib/game/daily-quests'
import {
  RIDE_MAX_GOLD,
  RIDES_PER_DAY,
  rideDay,
  SECRET_CHEST_GOLD_MAX,
  SECRET_CHEST_GOLD_MIN,
  SECRET_WALL_CHANCE,
} from '@/lib/game/runaway-cart'

/** Three tunnels emptied three times a day: 70 gold a cart, a 150 chest per 5 carts. */
const CARTS_GOLD = 9 * (70 + 150 / 5)

describe('ECONOMY_RULES R13: the Gold Mine stays under 25% of an active player\'s gold', () => {
  const days = 2000
  let income = 0
  for (let i = 0; i < days; i++) income += simulateDayIncome(ACTIVE_ARCHETYPE, Math.random) / days
  income += DAILY_BONUS_REWARD.gold

  it('holds even when every ride of the day fills the cap', () => {
    const chest = SECRET_WALL_CHANCE * ((SECRET_CHEST_GOLD_MIN + SECRET_CHEST_GOLD_MAX) / 2)
    const mine = CARTS_GOLD + RIDES_PER_DAY * (RIDE_MAX_GOLD + chest)
    expect(mine / (income + mine)).toBeLessThan(0.25)
  })

  it('would not hold with a ride on every cart', () => {
    const mine = CARTS_GOLD + 9 * RIDE_MAX_GOLD
    expect(mine / (income + mine)).toBeGreaterThan(0.25)
  })
})

it('a ride day is a UTC day', () => {
  const day = rideDay(new Date('2026-12-24T23:59:59Z'))
  expect(day.start.toISOString()).toBe('2026-12-24T00:00:00.000Z')
  expect(day.end.toISOString()).toBe('2026-12-25T00:00:00.000Z')
})
