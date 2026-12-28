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
    user: {
      findUnique: vi.fn(),
      upsert: vi.fn(),
      update: vi.fn(),
      delete: vi.fn(),
    },
    character: { updateMany: vi.fn() },
    stashItem: { updateMany: vi.fn() },
    stashChest: { findUnique: vi.fn(), update: vi.fn() },
    itemDiscovery: { findMany: vi.fn(), createMany: vi.fn() },
    milestoneClaim: { findMany: vi.fn(), createMany: vi.fn() },
    cosmetic: { updateMany: vi.fn() },
    walletLedger: { updateMany: vi.fn() },
    pushToken: { updateMany: vi.fn() },
    iapTransaction: { updateMany: vi.fn() },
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
          gold: 120,
          gems: 40,
          createdAt: new Date('2026-04-01T00:00:00.000Z'),
          premiumUntil: new Date('2026-05-10T00:00:00.000Z'),
          premiumGemClaimDate: new Date('2026-04-17T00:00:00.000Z'),
        }
      }
      return null
    })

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
    txMock.user.findUnique.mockResolvedValue({
      gold: 80,
      gems: 15,
      premiumUntil: new Date('2026-05-20T00:00:00.000Z'),
      premiumGemClaimDate: new Date('2026-04-18T00:00:00.000Z'),
    })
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
    txMock.user.findUnique.mockResolvedValue({
      gold: 0,
      gems: 0,
      premiumUntil: null,
      premiumGemClaimDate: null,
    })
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
    expect(txMock.milestoneClaim.createMany.mock.calls[0][0].data[0]).toMatchObject({ userId: 'oauth-user', milestoneLevel: -1001 })
    expect(txMock.stashItem.updateMany.mock.invocationCallOrder[0]).toBeLessThan(txMock.user.delete.mock.invocationCallOrder[0])
    expect(txMock.milestoneClaim.createMany.mock.invocationCallOrder[0]).toBeLessThan(txMock.user.delete.mock.invocationCallOrder[0])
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
