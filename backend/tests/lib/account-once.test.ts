import { describe, expect, it, vi } from 'vitest'
import { ACCOUNT_ONCE, claimAccountOnce, crystalMark, findMark, friendMark, questAccountOnceKey } from '@/lib/game/account-once'
import { MILESTONES } from '@/lib/game/milestones'
import { REFERRAL_BONUS, TUTORIAL_QUESTS } from '@/lib/game/tutorial'

describe('account-once rewards', () => {
  it('pays the first claim of an account and refuses the next one', async () => {
    const createMany = vi.fn()
      .mockResolvedValueOnce({ count: 1 })
      .mockResolvedValueOnce({ count: 0 })
    const tx = { milestoneClaim: { createMany } } as never

    expect(await claimAccountOnce(tx, 'user-1', 'welcomeGold', 'char-1')).toBe(true)
    expect(await claimAccountOnce(tx, 'user-1', 'welcomeGold', 'char-2')).toBe(false)
    expect(createMany).toHaveBeenCalledWith({
      data: [{ userId: 'user-1', characterId: 'char-2', milestoneLevel: ACCOUNT_ONCE.welcomeGold }],
      skipDuplicates: true,
    })
  })

  it('never collides with a real milestone level', () => {
    const milestoneLevels = new Set(MILESTONES.map((m) => m.level))
    const markers = Object.values(ACCOUNT_ONCE)
    expect(new Set(markers).size).toBe(markers.length)
    for (const level of markers) {
      expect(level).toBeLessThan(0)
      expect(milestoneLevels.has(level)).toBe(false)
    }
  })

  it('gives every crystal, find and friend a number of its own', () => {
    const upTo = (n: number) => Array.from({ length: n }, (_, i) => i + 1)
    const dungeons = [
      'training_camp', 'desecrated_catacombs', 'volcanic_forge', 'fungal_grotto', 'scorched_mines', 'frozen_abyss',
      'realm_of_light', 'shadow_realm', 'clockwork_citadel', 'abyssal_depths', 'infernal_throne',
    ]
    const marks = [
      ...Object.values(ACCOUNT_ONCE),
      ...dungeons.flatMap((d) => upTo(10).flatMap((n) => [crystalMark(d, n)!, findMark(d, n)!])),
      ...upTo(REFERRAL_BONUS.maxReferrals).map(friendMark),
    ]
    expect(new Set(marks).size).toBe(marks.length)
    expect(Math.max(...marks)).toBeLessThan(0)
  })

  it('has a marker for every starter quest', () => {
    for (const quest of TUTORIAL_QUESTS) {
      expect(questAccountOnceKey(quest.id)).not.toBeNull()
    }
  })
})
