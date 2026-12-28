import { beforeEach, describe, expect, it, vi } from 'vitest'

const { mockLogTutorialEvent } = vi.hoisted(() => ({
  mockLogTutorialEvent: vi.fn(),
}))

vi.mock('../../src/lib/game/tutorial-analytics', () => ({
  logTutorialEvent: mockLogTutorialEvent,
}))

import { ACCOUNT_ONCE, friendMark } from '../../src/lib/game/account-once'
import {
  REFERRAL_BONUS, awardReferralQualificationIfEligible, type ReferralQualificationExecutor,
} from '../../src/lib/game/tutorial'

/**
 * Two accounts: `host` with two heroes and codes, and guests who came by them.
 * The marks behave like the table does: one row per account and number.
 */
function world() {
  const marks = new Set<string>()
  const heroes: Record<string, { id: string; userId: string; referralCode: string | null; referredBy: string | null }> = {
    'host-1': { id: 'host-1', userId: 'host', referralCode: 'FRIEND88', referredBy: null },
    'host-2': { id: 'host-2', userId: 'host', referralCode: 'FRIEND99', referredBy: null },
  }
  const pay = vi.fn(async () => ({}))
  const claims = vi.fn(async () => ({ count: 1 }))
  const tx = {
    character: {
      findUnique: vi.fn(async ({ where }: { where: { id: string } }) => heroes[where.id] ?? null),
      findFirst: vi.fn(async ({ where }: { where: { OR: Array<{ id?: string; referralCode?: string }> } }) =>
        Object.values(heroes).find((h) => where.OR.some((o) => o.id === h.id || (o.referralCode && o.referralCode === h.referralCode))) ?? null),
    },
    user: { update: pay },
    referralRewardClaim: { createMany: claims },
    milestoneClaim: {
      createMany: vi.fn(async ({ data: [row] }: { data: Array<{ userId: string; milestoneLevel: number }> }) => {
        const key = `${row.userId}:${row.milestoneLevel}`
        if (marks.has(key)) return { count: 0 }
        marks.add(key)
        return { count: 1 }
      }),
      count: vi.fn(async ({ where }: { where: { userId: string; milestoneLevel: { gte: number; lte: number } } }) =>
        [...marks].filter((key) => {
          const [userId, level] = key.split(':')
          return userId === where.userId && Number(level) >= where.milestoneLevel.gte && Number(level) <= where.milestoneLevel.lte
        }).length),
    },
  } as unknown as ReferralQualificationExecutor
  const bring = (id: string, userId: string, referredBy: string) => {
    heroes[id] = { id, userId, referralCode: null, referredBy }
    return awardReferralQualificationIfEligible(tx, id, REFERRAL_BONUS.inviteeLevelThreshold)
  }
  return { tx, marks, pay, claims, bring }
}

describe('what a friend is worth', () => {
  beforeEach(() => {
    vi.clearAllMocks()
  })

  it('is paid to the one whose code he came by, when he reaches the level', async () => {
    const w = world()
    const result = await w.bring('friend-1', 'friend', 'FRIEND88')

    expect(w.pay).toHaveBeenCalledWith({
      where: { id: 'host' },
      data: {
        gold: { increment: 500 },
        gems: { increment: 10 },
        walletReason: 'referral',
        walletCharacterId: 'host-1',
      },
    })
    expect(w.claims).toHaveBeenCalledWith({
      data: [{ referrerCharacterId: 'host-1', inviteeCharacterId: 'friend-1' }],
      skipDuplicates: true,
    })
    expect(mockLogTutorialEvent).toHaveBeenCalledWith({
      event: 'referral_qualified',
      characterId: 'friend-1',
      referrerCharacterId: 'host-1',
      referrerCode: 'FRIEND88',
      qualifiedLevel: 5,
      rewardGold: 500,
      rewardGems: 10,
    })
    expect(result).toEqual({
      referrerCharacterId: 'host-1',
      referrerReferralCode: 'FRIEND88',
      goldAwarded: 500,
      gemsAwarded: 10,
    })
  })

  it('is nothing before the level', async () => {
    const w = world()
    await w.bring('friend-1', 'friend', 'nobody')
    expect(await awardReferralQualificationIfEligible(w.tx, 'friend-1', 4)).toBeNull()
    expect(w.pay).not.toHaveBeenCalled()
  })

  it('is paid once: not on his next level, and not for his next hero', async () => {
    const w = world()
    await w.bring('friend-1', 'friend', 'host-1')
    expect(await awardReferralQualificationIfEligible(w.tx, 'friend-1', 6)).toBeNull()
    expect(await w.bring('friend-2', 'friend', 'host-1')).toBeNull()
    expect(await w.bring('friend-3', 'friend', 'host-2')).toBeNull()

    expect(w.pay).toHaveBeenCalledTimes(1)
    expect(w.marks).toContain(`friend:${ACCOUNT_ONCE.countedAsFriend}`)
  })

  it('is nothing between heroes of one account', async () => {
    const w = world()
    expect(await w.bring('host-3', 'host', 'host-1')).toBeNull()
    expect(w.pay).not.toHaveBeenCalled()
  })

  it('stops at the most friends an account is paid for, whichever hero brought them', async () => {
    const w = world()
    for (let n = 1; n <= REFERRAL_BONUS.maxReferrals; n++) {
      expect(await w.bring(`f${n}`, `friend-${n}`, n % 2 ? 'host-1' : 'host-2')).not.toBeNull()
    }
    mockLogTutorialEvent.mockClear()
    expect(await w.bring('late-1', 'late', 'host-1')).toBeNull()
    expect(await w.bring('later-1', 'later', 'host-2')).toBeNull()

    expect(w.pay).toHaveBeenCalledTimes(REFERRAL_BONUS.maxReferrals)
    expect(w.claims).toHaveBeenCalledTimes(REFERRAL_BONUS.maxReferrals)
    expect(mockLogTutorialEvent).toHaveBeenCalledWith(
      expect.objectContaining({ event: 'referral_cap_reached', referrerCharacterId: 'host-1' }),
    )
  })

  it('takes the next number when a friend at the same moment has taken this one', async () => {
    const w = world()
    // The count below is read before the other friend's row is seen.
    vi.mocked(w.tx.milestoneClaim.count).mockResolvedValueOnce(0)
    w.marks.add(`host:${friendMark(1)}`)
    expect(await w.bring('friend-1', 'friend', 'host-1')).not.toBeNull()
    expect(w.marks).toContain(`host:${friendMark(2)}`)
  })
})
