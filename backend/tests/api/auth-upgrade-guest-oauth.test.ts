import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

const {
  mockGetAuthUser,
  mockCreateAdminClient,
  mockRateLimit,
  prismaMock,
  txMock,
  supabaseClientMock,
} = vi.hoisted(() => {
  const supabaseClientMock = {
    auth: {
      signInWithIdToken: vi.fn(),
      admin: {
        deleteUser: vi.fn(),
      },
    },
  }

  const txMock = {
    $queryRaw: vi.fn(),
    user: {
      upsert: vi.fn(),
      update: vi.fn(),
      delete: vi.fn(),
    },
    character: { updateMany: vi.fn(), count: vi.fn() },
    stashItem: { updateMany: vi.fn() },
    stashChest: { findUnique: vi.fn(), update: vi.fn() },
    itemDiscovery: { findMany: vi.fn(), createMany: vi.fn() },
    milestoneClaim: { findMany: vi.fn(), createMany: vi.fn(), updateMany: vi.fn() },
    cosmetic: { updateMany: vi.fn() },
    walletLedger: { updateMany: vi.fn() },
    supportTicket: { updateMany: vi.fn() },
    pushToken: { updateMany: vi.fn() },
    iapTransaction: { updateMany: vi.fn(), count: vi.fn() },
    dailyGemCard: {
      findUnique: vi.fn(),
      deleteMany: vi.fn(),
      update: vi.fn(),
      delete: vi.fn(),
    },
    premiumSubscription: {
      findUnique: vi.fn(),
      update: vi.fn(),
      delete: vi.fn(),
    },
  }

  return {
    mockGetAuthUser: vi.fn(),
    mockCreateAdminClient: vi.fn(() => supabaseClientMock),
    mockRateLimit: vi.fn(() => true),
    prismaMock: {
      user: {
        findUnique: vi.fn(),
      },
      character: {
        findFirst: vi.fn(),
        aggregate: vi.fn(),
      },
      $transaction: vi.fn(async (callback: (tx: typeof txMock) => Promise<void>) => callback(txMock)),
    },
    txMock,
    supabaseClientMock,
  }
})

vi.mock('@/lib/auth', () => ({
  getAuthUser: mockGetAuthUser,
}))

vi.mock('@/lib/supabase/server', () => ({
  createAdminClient: mockCreateAdminClient,
}))

vi.mock('@/lib/prisma', () => ({
  prisma: prismaMock,
}))

const { mockConfig } = vi.hoisted(() => ({ mockConfig: vi.fn() }))
vi.mock('@/lib/game/live-config', () => ({ getGuestBindConfig: mockConfig }))

vi.mock('@/lib/rate-limit', () => ({
  rateLimit: mockRateLimit,
}))

import { POST } from '@/app/api/auth/upgrade-guest-oauth/route'
import { ACCOUNT_DAY } from '@/lib/game/account-day'
import { ACCOUNT_ONCE } from '@/lib/game/account-once'
import { onceWorth } from '@/lib/game/account-transfer'

/** The guest's row as the transaction reads it, locked. */
const guestWallet = {
  id: 'guest-user', gold: 120, gems: 40,
  premiumUntil: new Date('2026-05-10T00:00:00.000Z'), premiumGemClaimDate: new Date('2026-04-17T00:00:00.000Z'),
}

describe('POST /api/auth/upgrade-guest-oauth', () => {
  beforeEach(() => {
    vi.clearAllMocks()

    mockGetAuthUser.mockResolvedValue({ id: 'guest-user' })
    mockRateLimit.mockResolvedValue(true)

    prismaMock.user.findUnique.mockImplementation(async ({ where }: { where: { id: string } }) => {
      if (where.id === 'guest-user') {
        return {
          id: 'guest-user',
          authProvider: 'anonymous',
          createdAt: new Date('2026-04-01T00:00:00.000Z'),
        }
      }
      return null
    })

    txMock.$queryRaw.mockResolvedValue([guestWallet])
    txMock.iapTransaction.count.mockResolvedValue(0)
    prismaMock.character.findFirst.mockResolvedValue(null)
    prismaMock.character.aggregate.mockResolvedValue({ _max: { level: 3 } })
    mockConfig.mockResolvedValue({ GIFT_GOLD: 1500, GIFT_GEMS: 50, INVITE_LEVEL: 3, WALL_LEVEL: 5, WALL_FROM_DAY: 0, GRACE_DAYS: 7 })
    txMock.stashChest.findUnique.mockResolvedValue(null)
    txMock.itemDiscovery.findMany.mockResolvedValue([])
    txMock.milestoneClaim.findMany.mockResolvedValue([])
    txMock.milestoneClaim.createMany.mockResolvedValue({ count: 1 })
    prismaMock.$transaction.mockImplementation(async (callback: (tx: typeof txMock) => Promise<void>) => callback(txMock))

    supabaseClientMock.auth.signInWithIdToken.mockResolvedValue({
      data: {
        session: {
          access_token: 'access-token',
          refresh_token: 'refresh-token',
          expires_in: 3600,
        },
        user: {
          id: 'oauth-user',
          email: 'player@example.com',
          user_metadata: { full_name: 'Player One' },
        },
      },
      error: null,
    })

    supabaseClientMock.auth.admin.deleteUser.mockResolvedValue({ error: null })

    txMock.user.upsert.mockResolvedValue({})
    txMock.user.delete.mockResolvedValue({})
    txMock.character.updateMany.mockResolvedValue({ count: 1 })
    txMock.character.count.mockResolvedValue(0)
    txMock.cosmetic.updateMany.mockResolvedValue({ count: 0 })
    txMock.pushToken.updateMany.mockResolvedValue({ count: 0 })
    txMock.iapTransaction.updateMany.mockResolvedValue({ count: 0 })
    txMock.dailyGemCard.deleteMany.mockResolvedValue({ count: 0 })
    txMock.dailyGemCard.update.mockResolvedValue({})
    txMock.dailyGemCard.delete.mockResolvedValue({})
    txMock.premiumSubscription.update.mockResolvedValue({})
    txMock.premiumSubscription.delete.mockResolvedValue({})
    txMock.premiumSubscription.findUnique
      .mockResolvedValueOnce(null)
      .mockResolvedValueOnce(null)
  })

  it('merges guest and oauth wallet state instead of overwriting or dropping it', async () => {
    txMock.$queryRaw.mockResolvedValue([guestWallet, {
      id: 'oauth-user',
      gold: 80,
      gems: 15,
      premiumUntil: new Date('2026-05-20T00:00:00.000Z'),
      premiumGemClaimDate: new Date('2026-04-18T00:00:00.000Z'),
    }])
    txMock.dailyGemCard.findUnique
      .mockResolvedValueOnce(null)
      .mockResolvedValueOnce(null)

    const response = await POST(
      makeNextRequest('http://localhost/api/auth/upgrade-guest-oauth', {
        method: 'POST',
        body: JSON.stringify({
          id_token: 'oauth-token',
          provider: 'google',
        }),
      }),
    )

    expect(response.status).toBe(200)
    expect(txMock.user.upsert).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { id: 'oauth-user' },
        update: expect.objectContaining({
          gold: 200,
          gems: 55,
          premiumUntil: new Date('2026-05-20T00:00:00.000Z'),
          premiumGemClaimDate: new Date('2026-04-18T00:00:00.000Z'),
        }),
        create: expect.objectContaining({
          gold: 120,
          gems: 40,
          premiumUntil: new Date('2026-05-10T00:00:00.000Z'),
          premiumGemClaimDate: new Date('2026-04-17T00:00:00.000Z'),
        }),
      }),
    )
  })

  it('keeps the longer-lived daily gem card when both accounts already have one', async () => {
    txMock.$queryRaw.mockResolvedValue([guestWallet, {
      id: 'oauth-user', gold: 0, gems: 0, premiumUntil: null, premiumGemClaimDate: null,
    }])
    txMock.dailyGemCard.findUnique
      .mockResolvedValueOnce({
        userId: 'guest-user',
        expiresAt: new Date('2026-04-20T00:00:00.000Z'),
        daysRemaining: 3,
      })
      .mockResolvedValueOnce({
        userId: 'oauth-user',
        expiresAt: new Date('2026-04-25T00:00:00.000Z'),
        daysRemaining: 8,
      })

    const response = await POST(
      makeNextRequest('http://localhost/api/auth/upgrade-guest-oauth', {
        method: 'POST',
        body: JSON.stringify({
          id_token: 'oauth-token',
          provider: 'apple',
        }),
      }),
    )

    expect(response.status).toBe(200)
    expect(txMock.dailyGemCard.delete).toHaveBeenCalledWith({
      where: { userId: 'guest-user' },
    })
    expect(txMock.dailyGemCard.deleteMany).not.toHaveBeenCalled()
    expect(txMock.dailyGemCard.update).not.toHaveBeenCalled()
  })

  it('deletes the fresh OAuth auth user if the guest->oauth transfer transaction fails before local attach', async () => {
    prismaMock.$transaction.mockRejectedValueOnce(new Error('tx failed'))

    const response = await POST(
      makeNextRequest('http://localhost/api/auth/upgrade-guest-oauth', {
        method: 'POST',
        body: JSON.stringify({
          id_token: 'oauth-token',
          provider: 'google',
        }),
      }),
    )

    expect(response.status).toBe(500)
    await expect(response.json()).resolves.toMatchObject({
      error: 'Failed to link account. Please try again.',
    })
    expect(supabaseClientMock.auth.admin.deleteUser).toHaveBeenCalledWith('oauth-user')
  })

  const bind = () => POST(
    makeNextRequest('http://localhost/api/auth/upgrade-guest-oauth', {
      method: 'POST',
      body: JSON.stringify({ id_token: 'oauth-token', provider: 'apple' }),
    }),
  )

  it('moves the shared chest, its things, the finds and the paid-once marks before the guest is deleted', async () => {
    txMock.stashChest.findUnique.mockResolvedValueOnce({ userId: 'guest-user', tier: 2 }).mockResolvedValueOnce(null)
    txMock.itemDiscovery.findMany.mockResolvedValue([{ userId: 'guest-user', catalogId: 'helm', foundAt: new Date(0) }])
    txMock.milestoneClaim.findMany.mockResolvedValue([
      { userId: 'guest-user', characterId: 'hero', milestoneLevel: -1001, claimedAt: new Date(0) },
    ])

    expect((await bind()).status).toBe(200)

    expect(txMock.stashItem.updateMany).toHaveBeenCalledWith({ where: { userId: 'guest-user' }, data: { userId: 'oauth-user' } })
    expect(txMock.stashChest.update).toHaveBeenCalledWith({ where: { userId: 'guest-user' }, data: { userId: 'oauth-user' } })
    expect(txMock.itemDiscovery.createMany.mock.calls[0][0].data[0]).toMatchObject({ userId: 'oauth-user', catalogId: 'helm' })
    expect(txMock.milestoneClaim.createMany.mock.calls.flatMap(([call]) => call.data))
      .toContainEqual(expect.objectContaining({ userId: 'oauth-user', characterId: 'hero', milestoneLevel: -1001 }))
    expect(txMock.stashItem.updateMany.mock.invocationCallOrder[0]).toBeLessThan(txMock.user.delete.mock.invocationCallOrder[0])
    expect(txMock.milestoneClaim.createMany.mock.invocationCallOrder[1]).toBeLessThan(txMock.user.delete.mock.invocationCallOrder[0])
  })

  describe('the purse', () => {
    const { welcomeGold, 'quest:win_3_pvp': wins } = ACCOUNT_ONCE
    const { guestJoined } = ACCOUNT_DAY
    /** Joins a guest with 2 000 gold and 90 gems to an account with 10 and 1. */
    async function join(o: { his: number[]; theirs: number[]; purchases?: number }) {
      const marks: Record<string, number[]> = { 'guest-user': o.his, 'oauth-user': o.theirs }
      txMock.$queryRaw.mockResolvedValue([
        { ...guestWallet, gold: 2000, gems: 90 },
        { id: 'oauth-user', gold: 10, gems: 1, premiumUntil: null, premiumGemClaimDate: null },
      ])
      txMock.iapTransaction.count.mockResolvedValue(o.purchases ?? 0)
      txMock.milestoneClaim.findMany.mockImplementation(async ({ where }: { where: { userId: string } }) =>
        marks[where.userId].map((milestoneLevel) => ({ milestoneLevel, characterId: null, claimedAt: new Date(0) })))
      expect((await bind()).status).toBe(200)
      const { gold, gems } = txMock.user.upsert.mock.calls[0][0].update
      return { gold: gold - 10, gems: gems - 1 }
    }
    const crystal = -2003

    it('of the first guest comes whole', async () => {
      expect(await join({ his: [welcomeGold, 10], theirs: [welcomeGold, 10] })).toEqual({ gold: 2000, gems: 90 })
      expect(txMock.milestoneClaim.createMany).toHaveBeenCalledWith(expect.objectContaining({
        data: [expect.objectContaining({ userId: 'oauth-user', milestoneLevel: guestJoined })],
      }))
    })

    it('of the next one comes without what the account has had already', async () => {
      const both = [welcomeGold, wins, 10, crystal]
      const had = both.map(onceWorth).reduce((a, b) => ({ gold: a.gold + b.gold, gems: a.gems + b.gems }))
      expect(had).toEqual({ gold: 500 + 300 + 1000, gems: 20 + 1 })
      expect(await join({ his: [...both, 12], theirs: [...both, guestJoined] })).toEqual({ gold: 2000 - had.gold, gems: 90 - had.gems })
    })

    it('never goes below nothing, and one who has bought something keeps all he has', async () => {
      const many = [welcomeGold, wins, 10, 15, 20]
      expect(await join({ his: many, theirs: [...many, guestJoined] })).toEqual({ gold: 0, gems: 90 - 85 })
      vi.clearAllMocks()
      txMock.milestoneClaim.createMany.mockResolvedValue({ count: 1 })
      expect(await join({ his: many, theirs: [...many, guestJoined], purchases: 1 })).toEqual({ gold: 2000, gems: 90 })
    })
  })

  it('of two taps the one that comes second leaves the account of the first alone', async () => {
    // It looks before the first has written, and works after it: the guest is gone.
    txMock.$queryRaw.mockResolvedValue([{ id: 'oauth-user', gold: 0, gems: 0, premiumUntil: null, premiumGemClaimDate: null }])
    const guest = prismaMock.user.findUnique.getMockImplementation()!
    let seen = 0
    prismaMock.user.findUnique.mockImplementation(async (args: { where: { id: string } }) =>
      args.where.id === 'oauth-user' ? (seen++ ? { id: 'oauth-user' } : null) : guest(args))

    expect((await bind()).status).toBe(500)
    expect(txMock.user.upsert).not.toHaveBeenCalled()
    expect(supabaseClientMock.auth.admin.deleteUser).not.toHaveBeenCalled()
  })

  it('does not join an account that got a hero while Apple was answering', async () => {
    txMock.character.count.mockResolvedValue(1)
    expect((await bind()).status).toBe(409)
    expect(txMock.character.updateMany).not.toHaveBeenCalled()
    expect(txMock.user.delete).not.toHaveBeenCalled()
  })

  it('joins one guest a day to an account', async () => {
    // He was joined today: neither a first mark nor an older one to renew.
    txMock.milestoneClaim.createMany.mockResolvedValue({ count: 0 })
    txMock.milestoneClaim.updateMany.mockResolvedValue({ count: 0 })
    const refused = await bind()
    expect(refused.status).toBe(409)
    expect((await refused.json()).error).toContain('tomorrow')
    expect(txMock.character.updateMany).not.toHaveBeenCalled()
    expect(txMock.user.delete).not.toHaveBeenCalled()

    // Yesterday's mark is renewed.
    txMock.milestoneClaim.updateMany.mockResolvedValue({ count: 1 })
    expect((await bind()).status).toBe(200)
  })

  it('counts what the guest has now, not what he had before Apple answered', async () => {
    txMock.$queryRaw.mockResolvedValue([{ ...guestWallet, gold: 5 }])
    expect((await bind()).status).toBe(200)
    expect(txMock.user.upsert.mock.calls[0][0].create.gold).toBe(5)
  })

  it('keeps the bigger chest when both accounts have one', async () => {
    txMock.stashChest.findUnique.mockResolvedValueOnce({ tier: 1 }).mockResolvedValueOnce({ tier: 3 })
    expect((await bind()).status).toBe(200)
    expect(txMock.stashChest.update).not.toHaveBeenCalled()
  })

  it('pays the gift to the new account and says so', async () => {
    const response = await bind()
    await expect(response.json()).resolves.toMatchObject({ bind_gift: { gold: 1500, gems: 50 } })
    expect(txMock.user.update).toHaveBeenCalledWith({
      where: { id: 'oauth-user' },
      data: expect.objectContaining({ gold: { increment: 1500 }, gems: { increment: 50 }, walletReason: 'bind_gift' }),
    })
  })

  it('does not pay an account that already had the gift', async () => {
    txMock.milestoneClaim.createMany.mockResolvedValue({ count: 0 })
    txMock.milestoneClaim.updateMany.mockResolvedValue({ count: 1 })
    await expect((await bind()).json()).resolves.toMatchObject({ bind_gift: null })
    expect(txMock.user.update).not.toHaveBeenCalled()
  })

  it('pays nothing behind the wall', async () => {
    prismaMock.character.aggregate.mockResolvedValue({ _max: { level: 5 } })
    mockConfig.mockResolvedValue({ GIFT_GOLD: 1500, GIFT_GEMS: 50, INVITE_LEVEL: 3, WALL_LEVEL: 5, WALL_FROM_DAY: 20260101, GRACE_DAYS: 7 })
    await expect((await bind()).json()).resolves.toMatchObject({ bind_gift: null })
  })

  it('names the hero of an account that already has one', async () => {
    prismaMock.character.findFirst.mockResolvedValue({ id: 'x', characterName: 'Grimna', level: 12 })
    const response = await bind()
    expect(response.status).toBe(409)
    await expect(response.json()).resolves.toMatchObject({ code: 'ACCOUNT_HAS_HERO', hero: { name: 'Grimna', level: 12 } })
  })
})
