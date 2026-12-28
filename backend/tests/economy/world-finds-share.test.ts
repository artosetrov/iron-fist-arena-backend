// ECONOMY_RULES R23: what lies about beyond the wall is a treat, not an income.

import { describe, expect, it } from 'vitest'
import { DAILY_BONUS_REWARD } from '@/lib/game/daily-quests'
import { ACTIVE_ARCHETYPE, DEFAULT_ARCHETYPES, runEconomySimulation, simulateDayIncome } from '@/lib/game/economy-simulator'
import { deedRound } from '@/lib/game/world-deeds'
import { FIND_KINDS, FINDS_A_DAY, PAYING_WALKERS, dealFinds, findKind, findPay, payingToday, weekStart } from '@/lib/game/world-finds'

const gold = (id: string, level: number) => {
  const pay = findPay(id, level, false)
  return pay.kind === 'gold' ? pay.amount : 0
}
/** The dearest day there can be: eight finds that all pay, and every walker. */
const richest = (level: number) => FINDS_A_DAY * gold('hand-0', level) + PAYING_WALKERS.reduce((sum, id) => sum + gold(id, level), 0)

describe('ECONOMY_RULES R23: the finds', () => {
  it('the richest day stays within 3% of an active player\'s gold', () => {
    const days = 2000
    let income = DAILY_BONUS_REWARD.gold
    for (let i = 0; i < days; i++) income += simulateDayIncome(ACTIVE_ARCHETYPE, Math.random) / days
    expect(richest(ACTIVE_ARCHETYPE.level) / income).toBeLessThanOrEqual(0.03)
  })

  it('with a full round of deeds on top the sinks still hold (R4)', () => {
    const sim = runEconomySimulation(DEFAULT_ARCHETYPES, { seed: 20260410, days: 30, playersPerArchetype: 100 })
    const active = sim.archetypes.find((a) => a.name === 'active')!
    const extra = deedRound(ACTIVE_ARCHETYPE.level).gold + richest(ACTIVE_ARCHETYPE.level)
    expect(active.avg_gold_out_per_day / (active.avg_gold_in_per_day + extra)).toBeGreaterThanOrEqual(0.45)
  })

  it('pays one gem a week at most, and never gold with it', () => {
    expect(findPay('nest-1', 30, true)).toEqual({ kind: 'gem', amount: 1 })
    expect(findPay('nest-1', 30, false).kind).toBe('gold')
    expect(findPay('hand-0', 30, true).kind).toBe('gold')
    expect(findPay('ears-0', 30, true)).toEqual({ kind: 'rumour' })
    expect(weekStart(new Date('2026-12-28T00:00:00Z')).toISOString()).toBe('2026-12-28T00:00:00.000Z')
    expect(weekStart(new Date('2027-01-03T23:59:00Z')).toISOString()).toBe('2026-12-28T00:00:00.000Z')
  })

  it('pays something at every level', () => {
    for (let level = 1; level <= 50; level++) for (const id of ['hand-0', 'crow']) expect(gold(id, level)).toBeGreaterThan(0)
  })
})

describe('the deal of a day', () => {
  const now = new Date('2026-12-28T12:00:00Z')

  it('is eight different kinds, the same all day, and another on another day', () => {
    const deals = Array.from({ length: 300 }, (_, i) => dealFinds(`user-${i}`, now))
    for (const deal of deals) {
      expect(deal).toHaveLength(FINDS_A_DAY)
      expect(new Set(deal.map((id) => findKind(id)!.id)).size).toBe(FINDS_A_DAY)
      for (const id of deal) expect(Number(id.split('-')[1])).toBeLessThan(findKind(id)!.places)
    }
    expect(dealFinds('user-1', new Date('2026-12-28T23:59:59Z'))).toEqual(deals[1])
    expect(dealFinds('user-1', new Date('2026-12-29T00:00:00Z'))).not.toEqual(deals[1])
  })

  it('reaches every place there is', () => {
    const seen = new Set(Array.from({ length: 400 }, (_, i) => dealFinds(`user-${i}`, now)).flat())
    expect(seen.size).toBe(FIND_KINDS.reduce((sum, kind) => sum + kind.places, 0))
  })

  it('counts the walkers in', () => {
    expect(payingToday('me', now).slice(-3)).toEqual(['stump', 'beetle', 'crow'])
  })
})
