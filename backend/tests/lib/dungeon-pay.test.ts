import { describe, expect, it } from 'vitest'
import { DUNGEON_PAY, GOLD_REWARDS, XP_REWARDS, levelScaledReward } from '@/lib/game/balance'
import { beastPay, bossPay, bossPayShare } from '@/lib/game/dungeon-pay'

const arena = (level: number) => levelScaledReward(GOLD_REWARDS.PVP_WIN_BASE, level)

describe('what a dungeon boss pays', () => {
  it('two fifths of an arena win for the first boss, a whole one for the last, a straight line between', () => {
    expect(DUNGEON_PAY).toEqual({ FIRST_FLOOR: 0.4, LAST_FLOOR: 1 })
    expect(bossPayShare(1)).toBe(0.4)
    expect(bossPayShare(10)).toBe(1)
    expect(bossPayShare(5.9)).toBeCloseTo(0.4 + 0.6 * 4 / 9, 6)
    expect([0, -3, 99].map((f) => bossPayShare(f))).toEqual([0.4, 0.4, 1])
    for (let f = 2; f <= 10; f++) expect(bossPayShare(f)).toBeGreaterThan(bossPayShare(f - 1))
    expect(bossPayShare(1, 1)).toBe(1)
  })
  it('the win is the arena win at the boss level, not the hero level', () => {
    expect(bossPay({ level: 20, floor: 1 })).toEqual({ gold: Math.round(arena(20) * 0.4), xp: Math.round(levelScaledReward(XP_REWARDS.PVP_WIN_XP, 20) * 0.4) })
    expect(bossPay({ level: 20, floor: 10 }).gold).toBe(arena(20))
    expect(bossPay({ level: 50, floor: 10 }).gold).toBe(arena(50))
    expect(beastPay(40)).toEqual(bossPay({ level: 40, floor: 10 }))
  })
  it('no boss pays less than the old table did, and the Lava Crawler pays more than the repair after him', () => {
    const levels: Record<string, number[]> = { training_camp: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10], desecrated_catacombs: [10, 11, 12, 13, 14, 15, 16, 17, 18, 20], volcanic_forge: [20, 21, 22, 23, 24, 25, 26, 27, 28, 30] }
    for (const [slug, ls] of Object.entries(levels)) ls.forEach((level, i) => {
      const pay = bossPay({ level, floor: i + 1 })
      expect(pay.gold, `${slug} ${i + 1} gold`).toBeGreaterThanOrEqual(30 + (i + 1) * 10)
      expect(pay.xp, `${slug} ${i + 1} xp`).toBeGreaterThanOrEqual(20 + (i + 1) * 8)
    })
    expect(bossPay({ level: 20, floor: 1 }).gold).toBe(106)
  })
  it('difficulty and a number from the admin', () => {
    expect(bossPay({ level: 20, floor: 10 }, 'hard').gold).toBe(Math.round(arena(20) * 1.5))
    expect(bossPay({ level: 20, floor: 10 }, 'easy').gold).toBe(Math.round(arena(20) * 0.7))
    expect(bossPay({ level: 20, floor: 10 }, 'unknown').gold).toBe(arena(20))
    expect(bossPay({ level: 20, floor: 1 }, 'normal', { FIRST_FLOOR: 0, LAST_FLOOR: 0 })).toEqual({ gold: 0, xp: 0 })
    expect(bossPay({ level: 0, floor: 1 }).gold).toBe(Math.round(arena(1) * 0.4))
  })
})
