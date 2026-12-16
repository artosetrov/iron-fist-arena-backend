import { describe, expect, it, vi } from 'vitest'
import { ACCOUNT_ONCE, claimAccountOnce, questAccountOnceKey } from '@/lib/game/account-once'
import { MILESTONES } from '@/lib/game/milestones'
import { TUTORIAL_QUESTS } from '@/lib/game/tutorial'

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

  it('has a marker for every starter quest', () => {
    for (const quest of TUTORIAL_QUESTS) {
      expect(questAccountOnceKey(quest.id)).not.toBeNull()
    }
  })
})
