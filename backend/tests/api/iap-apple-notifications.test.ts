import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

const { prismaMock, verifierMock, mockGetSignedDataVerifier, mockSandboxCounts } = vi.hoisted(() => {
  // The route must verify Apple's JWS signature before reading anything.
  // In tests the verifier is stubbed to decode the unsigned test payloads,
  // which keeps the fixtures readable while still exercising the real
  // "verify first, then trust" control flow.
  const decode = (jws: string) =>
    JSON.parse(Buffer.from(jws.split('.')[1], 'base64url').toString('utf8'))

  const verifierMock = {
    verifyAndDecodeNotification: vi.fn(async (jws: string) => decode(jws)),
    verifyAndDecodeTransaction: vi.fn(async (jws: string) => decode(jws)),
    verifyAndDecodeRenewalInfo: vi.fn(async (jws: string) => decode(jws)),
  }

  return {
    prismaMock: {
      premiumSubscription: {
        findFirst: vi.fn(),
        update: vi.fn(),
      },
      iapTransaction: {
        findUnique: vi.fn(),
        createMany: vi.fn(),
        updateMany: vi.fn(),
      },
      user: {
        update: vi.fn(),
      },
      $transaction: vi.fn(),
      $executeRawUnsafe: vi.fn(),
      $queryRawUnsafe: vi.fn(),
    },
    verifierMock,
    mockSandboxCounts: vi.fn(async (_userId: string) => true),
    mockGetSignedDataVerifier: vi.fn<() => typeof verifierMock | null>(() => verifierMock),
  }
})

vi.mock('@/lib/prisma', () => ({
  prisma: prismaMock,
}))

vi.mock('@/lib/apple-jws', () => ({
  isSignedDataVerificationConfigured: () => mockGetSignedDataVerifier() !== null,
  signedDataVerifierError: () => 'test: verifier unavailable',
  describeVerificationError: (error: unknown) => String(error),
  verifyWithAnyEnvironment: async (decode: (v: typeof verifierMock) => Promise<unknown>) => {
    const verifier = mockGetSignedDataVerifier()
    if (!verifier) throw new Error('not configured')
    return decode(verifier)
  },
}))

vi.mock('@/lib/iap-sandbox', () => ({ sandboxPurchaseCounts: mockSandboxCounts }))

import { POST } from '@/app/api/iap/apple-notifications/route'

function makeSignedPayload(payload: unknown): string {
  return `header.${Buffer.from(JSON.stringify(payload), 'utf8').toString('base64url')}.signature`
}


function notification(notificationType: string, tx: Record<string, unknown>, environment: 'Production' | 'Sandbox' = 'Production') {
  return POST(
    makeNextRequest('http://localhost/api/iap/apple-notifications', {
      method: 'POST',
      body: JSON.stringify({
        signedPayload: makeSignedPayload({
          notificationType,
          notificationUUID: `notif-${notificationType}`,
          version: '2.0',
          signedDate: Date.parse('2026-04-15T12:00:00.000Z'),
          data: {
            bundleId: 'com.hexbound.app',
            environment,
            signedTransactionInfo: makeSignedPayload({
              purchaseDate: Date.parse('2026-04-15T12:00:00.000Z'),
              ...tx,
            }),
          },
        }),
      }),
    }),
  )
}

const renewalTx = {
  transactionId: 'tx-renew-3',
  originalTransactionId: 'orig-sub',
  productId: 'com.hexbound.premium_pass_monthly',
  expiresDate: Date.parse('2026-05-15T12:00:00.000Z'),
  type: 'Auto-Renewable Subscription',
}

describe('POST /api/iap/apple-notifications', () => {
  beforeEach(() => {
    vi.clearAllMocks()

    mockGetSignedDataVerifier.mockReturnValue(verifierMock)
    const decode = (jws: string) =>
      JSON.parse(Buffer.from(jws.split('.')[1], 'base64url').toString('utf8'))
    verifierMock.verifyAndDecodeNotification.mockImplementation(async (jws: string) => decode(jws))
    verifierMock.verifyAndDecodeTransaction.mockImplementation(async (jws: string) => decode(jws))
    verifierMock.verifyAndDecodeRenewalInfo.mockImplementation(async (jws: string) => decode(jws))

    prismaMock.premiumSubscription.findFirst.mockResolvedValue({
      id: 'sub-1',
      originalTransactionId: 'orig-sub',
    })
    prismaMock.premiumSubscription.update.mockResolvedValue({
      id: 'sub-1',
    })
    // Interactive transactions run against the same mock client.
    prismaMock.$transaction.mockImplementation(async (fn: (tx: typeof prismaMock) => unknown) => fn(prismaMock))
    prismaMock.iapTransaction.findUnique.mockResolvedValue(null)
    prismaMock.iapTransaction.createMany.mockResolvedValue({ count: 1 })
    prismaMock.iapTransaction.updateMany.mockResolvedValue({ count: 1 })
    prismaMock.user.update.mockResolvedValue({})
    prismaMock.$executeRawUnsafe.mockResolvedValue(1)
    prismaMock.$queryRawUnsafe.mockResolvedValue([{ gems: 1000, gold: 0 }])
  })

  it('acknowledges DID_RENEW and updates the subscription state from Apple payloads', async () => {
    const response = await POST(
      makeNextRequest('http://localhost/api/iap/apple-notifications', {
        method: 'POST',
        body: JSON.stringify({
          signedPayload: makeSignedPayload({
            notificationType: 'DID_RENEW',
            notificationUUID: 'notif-1',
            version: '2.0',
            signedDate: Date.parse('2026-04-15T12:00:00.000Z'),
            data: {
              bundleId: 'com.hexbound.app',
              environment: 'Sandbox',
              signedTransactionInfo: makeSignedPayload({
                transactionId: 'tx-renew-2',
                originalTransactionId: 'orig-sub',
                productId: 'com.hexbound.premium_pass_monthly',
                purchaseDate: Date.parse('2026-04-15T12:00:00.000Z'),
                expiresDate: Date.parse('2026-05-15T12:00:00.000Z'),
                type: 'Auto-Renewable Subscription',
              }),
              signedRenewalInfo: makeSignedPayload({
                originalTransactionId: 'orig-sub',
                autoRenewStatus: 1,
                productId: 'com.hexbound.premium_pass_monthly',
              }),
            },
          }),
        }),
      }),
    )

    expect(response.status).toBe(200)
    await expect(response.json()).resolves.toMatchObject({ ok: true })
    expect(prismaMock.premiumSubscription.findFirst).toHaveBeenCalledWith({
      where: { originalTransactionId: 'orig-sub' },
    })
    expect(prismaMock.premiumSubscription.update).toHaveBeenCalledWith({
      where: { id: 'sub-1' },
      data: {
        expiresAt: new Date('2026-05-15T12:00:00.000Z'),
        latestTransactionId: 'tx-renew-2',
        status: 'active',
      },
    })
  })

  it('returns 200 without updating when the webhook arrives before any local subscription row exists', async () => {
    prismaMock.premiumSubscription.findFirst.mockResolvedValue(null)

    const response = await POST(
      makeNextRequest('http://localhost/api/iap/apple-notifications', {
        method: 'POST',
        body: JSON.stringify({
          signedPayload: makeSignedPayload({
            notificationType: 'EXPIRED',
            notificationUUID: 'notif-2',
            version: '2.0',
            signedDate: Date.parse('2026-04-15T12:00:00.000Z'),
            data: {
              bundleId: 'com.hexbound.app',
              environment: 'Sandbox',
              signedTransactionInfo: makeSignedPayload({
                transactionId: 'tx-expired',
                originalTransactionId: 'orig-missing',
                productId: 'com.hexbound.premium_pass_monthly',
                purchaseDate: Date.parse('2026-04-15T12:00:00.000Z'),
                expiresDate: Date.parse('2026-05-15T12:00:00.000Z'),
                type: 'Auto-Renewable Subscription',
              }),
            },
          }),
        }),
      }),
    )

    expect(response.status).toBe(200)
    await expect(response.json()).resolves.toMatchObject({ ok: true })
    expect(prismaMock.premiumSubscription.update).not.toHaveBeenCalled()
  })

  it('rejects a payload whose signature does not verify and changes nothing', async () => {
    verifierMock.verifyAndDecodeNotification.mockRejectedValue(new Error('Invalid signature'))

    const response = await POST(
      makeNextRequest('http://localhost/api/iap/apple-notifications', {
        method: 'POST',
        body: JSON.stringify({
          signedPayload: makeSignedPayload({
            notificationType: 'DID_RENEW',
            notificationUUID: 'notif-forged',
            version: '2.0',
            signedDate: Date.now(),
            data: {
              bundleId: 'com.hexbound.app',
              environment: 'Production',
              signedTransactionInfo: makeSignedPayload({
                transactionId: 'tx-forged',
                originalTransactionId: 'orig-sub',
                productId: 'com.hexbound.premium_pass_monthly',
                purchaseDate: Date.now(),
                expiresDate: Date.parse('2099-01-01T00:00:00.000Z'),
                type: 'Auto-Renewable Subscription',
              }),
            },
          }),
        }),
      }),
    )

    expect(response.status).toBe(401)
    expect(prismaMock.premiumSubscription.update).not.toHaveBeenCalled()
    expect(prismaMock.premiumSubscription.findFirst).not.toHaveBeenCalled()
  })

  it('refuses to process notifications when verification is not configured', async () => {
    mockGetSignedDataVerifier.mockReturnValue(null)

    const response = await POST(
      makeNextRequest('http://localhost/api/iap/apple-notifications', {
        method: 'POST',
        body: JSON.stringify({ signedPayload: makeSignedPayload({ notificationType: 'DID_RENEW' }) }),
      }),
    )

    expect(response.status).toBe(503)
    expect(prismaMock.premiumSubscription.update).not.toHaveBeenCalled()
  })

  describe('renewal gems', () => {
    beforeEach(() => {
      prismaMock.premiumSubscription.findFirst.mockResolvedValue({
        id: 'sub-1',
        userId: 'user-1',
        productId: 'premium_pass_monthly',
        originalTransactionId: 'orig-sub',
        latestTransactionId: 'tx-renew-2',
      })
    })

    it('credits a renewal once, keyed by the Apple transaction id', async () => {
      const response = await notification('DID_RENEW', renewalTx)

      expect(response.status).toBe(200)
      expect(prismaMock.iapTransaction.createMany).toHaveBeenCalledWith({
        data: [expect.objectContaining({ userId: 'user-1', transactionId: 'tx-renew-3', status: 'verified' })],
        skipDuplicates: true,
      })
      expect(prismaMock.user.update).toHaveBeenCalledWith({
        where: { id: 'user-1' },
        data: { gems: { increment: expect.any(Number) }, walletReason: 'iap', walletCharacterId: null },
      })
    })

    it('does not credit a renewal the app already redeemed through /verify-receipt', async () => {
      prismaMock.iapTransaction.createMany.mockResolvedValue({ count: 0 })

      const response = await notification('DID_RENEW', renewalTx)

      expect(response.status).toBe(200)
      expect(prismaMock.premiumSubscription.update).toHaveBeenCalled()
      expect(prismaMock.user.update).not.toHaveBeenCalled()
    })

    it('asks Apple to redeliver when the database fails, so the renewal is not lost', async () => {
      prismaMock.$transaction.mockRejectedValue(new Error('connection reset'))
      const err = vi.spyOn(console, 'error').mockImplementation(() => {})

      const response = await notification('DID_RENEW', renewalTx)

      expect(response.status).toBe(500)
      err.mockRestore()
    })
  })

  it('treats CONSUMPTION_REQUEST as a question, not a refund', async () => {
    const response = await notification('CONSUMPTION_REQUEST', renewalTx)

    expect(response.status).toBe(200)
    expect(prismaMock.premiumSubscription.update).not.toHaveBeenCalled()
    expect(prismaMock.iapTransaction.updateMany).not.toHaveBeenCalled()
  })

  it('claws back the gems of a refunded gem pack, never below zero', async () => {
    prismaMock.iapTransaction.findUnique.mockResolvedValue({
      id: 'iap-1', userId: 'user-1', productId: 'gems_small', gemsAwarded: 100, status: 'verified',
    })
    prismaMock.$queryRawUnsafe.mockResolvedValue([{ gems: 40, gold: 0 }])
    const warn = vi.spyOn(console, 'warn').mockImplementation(() => {})

    const response = await notification('REFUND', {
      transactionId: 'tx-pack', originalTransactionId: 'tx-pack', productId: 'com.hexbound.gems_small', type: 'Consumable',
    })

    expect(response.status).toBe(200)
    expect(prismaMock.iapTransaction.updateMany).toHaveBeenCalledWith({
      where: { id: 'iap-1', status: { not: 'refunded' } },
      data: { status: 'refunded' },
    })
    expect(prismaMock.user.update).toHaveBeenCalledWith({
      where: { id: 'user-1' },
      data: { gems: { decrement: 40 }, gold: { decrement: 0 }, walletReason: 'iap_refund', walletCharacterId: null },
    })
    expect(prismaMock.premiumSubscription.findFirst).not.toHaveBeenCalled()
    warn.mockRestore()
  })

  it('does not claw back a refund twice', async () => {
    prismaMock.iapTransaction.findUnique.mockResolvedValue({
      id: 'iap-1', userId: 'user-1', productId: 'gems_small', gemsAwarded: 100, status: 'refunded',
    })

    const response = await notification('REFUND', {
      transactionId: 'tx-pack', originalTransactionId: 'tx-pack', productId: 'com.hexbound.gems_small', type: 'Consumable',
    })

    expect(response.status).toBe(200)
    expect(prismaMock.user.update).not.toHaveBeenCalled()
  })

  describe('a subscription bought in the sandbox', () => {
    beforeEach(() => {
      vi.spyOn(console, 'warn').mockImplementation(() => {})
      prismaMock.premiumSubscription.findFirst.mockResolvedValue({
        id: 'sub-1', userId: 'user-1', productId: 'premium_pass_monthly', originalTransactionId: 'orig-sub',
      })
      mockSandboxCounts.mockResolvedValue(false)
    })

    it('is not renewed or paid for once test purchases are closed', async () => {
      const response = await notification('DID_RENEW', renewalTx, 'Sandbox')
      expect(response.status).toBe(200)
      expect(mockSandboxCounts).toHaveBeenCalledWith('user-1')
      expect(prismaMock.premiumSubscription.update).not.toHaveBeenCalled()
      expect(prismaMock.user.update).not.toHaveBeenCalled()
    })

    it('still ends when Apple says so', async () => {
      await notification('EXPIRED', renewalTx, 'Sandbox')
      expect(prismaMock.premiumSubscription.update).toHaveBeenCalledWith({ where: { id: 'sub-1' }, data: { status: 'expired' } })
    })

    it('leaves a real renewal alone', async () => {
      await notification('DID_RENEW', renewalTx)
      expect(mockSandboxCounts).not.toHaveBeenCalled()
      expect(prismaMock.user.update).toHaveBeenCalled()
    })
  })
})
