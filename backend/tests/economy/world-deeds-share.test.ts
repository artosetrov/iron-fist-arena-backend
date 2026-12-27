// =============================================================================
// world-deeds-share.test.ts — ECONOMY_RULES R20
// =============================================================================
//
// A deed is a mini-game the app plays and reports, so the server cannot tell a
// played win from a claimed one. What holds the economy is the day's sum: every
// place pays once a day, and the sums below are the most anybody can take. If a
// number in world-deeds.ts moves, these move with it or the change is wrong.

import { describe, expect, it } from 'vitest'
import { GOLD_REWARDS, STAMINA, levelScaledReward, xpToNextLevel } from '@/lib/game/balance'
import { DAILY_BONUS_REWARD } from '@/lib/game/daily-quests'
import {
  ACTIVE_ARCHETYPE, DEFAULT_ARCHETYPES, runEconomySimulation, simulateDayIncome,
} from '@/lib/game/economy-simulator'
import { DEED_MIN_SHARE, DEED_NOTCHES, DEED_NOTCH_GOLD, DEED_XP_PART, WORLD_DEEDS, deedPay, deedRound } from '@/lib/game/world-deeds'

const sum = (pick: (d: (typeof WORLD_DEEDS)[number]) => number, of = WORLD_DEEDS) => of.reduce((s, d) => s + pick(d), 0)

describe('ECONOMY_RULES R20: the deeds beyond the wall', () => {
  const round = deedRound(ACTIVE_ARCHETYPE.level)

  it('a full clean round stays under 25% of an active player\'s daily gold', () => {
    const days = 2000
    let income = DAILY_BONUS_REWARD.gold
    for (let i = 0; i < days; i++) income += simulateDayIncome(ACTIVE_ARCHETYPE, Math.random) / days
    expect(round.gold / (income + round.gold)).toBeLessThan(0.25)
    // The stricter reading too: a quarter of what the day pays without the deeds.
    expect(round.gold / income).toBeLessThan(0.25)
  })

  it('leaves the active player\'s sink ratio above its floor (R4, sink-ratio.test.ts)', () => {
    const sim = runEconomySimulation(DEFAULT_ARCHETYPES, { seed: 20260410, days: 30, playersPerArchetype: 100 })
    const active = sim.archetypes.find((a) => a.name === 'active')!
    expect(active.avg_gold_out_per_day / (active.avg_gold_in_per_day + round.gold)).toBeGreaterThanOrEqual(0.45)
  })

  it('the whole map is worth no more than 4.25 arena wins of gold a day', () => {
    expect(sum((d) => d.gold)).toBeLessThanOrEqual(4.25)
    for (const level of [1, 10, 20, 30, 40, 50]) {
      expect(deedRound(level).gold).toBeLessThanOrEqual(4.25 * levelScaledReward(GOLD_REWARDS.PVP_WIN_BASE, level))
    }
  })

  it('a paid place never beats half an arena win per stamina', () => {
    for (const deed of WORLD_DEEDS.filter((d) => d.stamina > 0)) {
      expect(deed.gold / deed.stamina, deed.id).toBeLessThanOrEqual(0.5 / STAMINA.PVP_COST)
    }
  })

  it('the free places together pay no more than 1.25 arena wins', () => {
    expect(sum((d) => d.gold, WORLD_DEEDS.filter((d) => d.stamina === 0))).toBeLessThanOrEqual(1.25)
  })

  it('a full round takes no more than half the stamina bar', () => {
    expect(sum((d) => d.stamina)).toBeLessThanOrEqual(STAMINA.MAX / 2)
  })

  it('a full round a day never teaches more than 15% of the hero\'s level', () => {
    expect(DEED_XP_PART).toBeLessThanOrEqual(0.5)
    for (let level = 1; level < 50; level++) {
      expect(deedRound(level).xp / xpToNextLevel(level), `level ${level}`).toBeLessThanOrEqual(0.15)
    }
  })

  it('pays gold and XP only, and a banked win no less than a tenth', () => {
    for (const deed of WORLD_DEEDS) {
      expect(Object.keys(deedPay(deed, 30)).sort()).toEqual(['gold', 'xp'])
      expect(deedPay(deed, 30, 0).gold).toBeLessThanOrEqual(deedPay(deed, 30).gold)
    }
    expect(DEED_MIN_SHARE).toBe(0.1)
  })

  // The sums above are on the first notch, where everybody begins. The notches may
  // add at most a fifth to a place, at most one a day, and never past the quarter
  // of a day or the sink's floor.
  it('the tenth notch everywhere adds under a fifth and stays under a quarter of the day', () => {
    expect(DEED_NOTCH_GOLD * (DEED_NOTCHES - 1)).toBeLessThanOrEqual(0.2)
    const top = deedRound(ACTIVE_ARCHETYPE.level, DEED_NOTCHES)
    const days = 2000
    let income = DAILY_BONUS_REWARD.gold
    for (let i = 0; i < days; i++) income += simulateDayIncome(ACTIVE_ARCHETYPE, Math.random) / days
    console.log(`R20: a round pays ${round.gold} on the first notch, ${top.gold} on the tenth; the day without deeds ${Math.round(income)}`)
    expect(top.gold / (income + top.gold)).toBeLessThan(0.25)
    const sim = runEconomySimulation(DEFAULT_ARCHETYPES, { seed: 20260410, days: 30, playersPerArchetype: 100 })
    const active = sim.archetypes.find((a) => a.name === 'active')!
    expect(active.avg_gold_out_per_day / (active.avg_gold_in_per_day + top.gold)).toBeGreaterThanOrEqual(0.45)
  })

  it('a notch never pays less than the one under it, and no more XP', () => {
    for (const deed of WORLD_DEEDS) {
      for (let notch = 2; notch <= DEED_NOTCHES; notch++) {
        expect(deedPay(deed, 30, 1, notch).gold).toBeGreaterThanOrEqual(deedPay(deed, 30, 1, notch - 1).gold)
        expect(deedPay(deed, 30, 1, notch).xp).toBe(deedPay(deed, 30).xp)
      }
    }
  })
})
