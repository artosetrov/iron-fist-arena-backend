import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

const {
  mockGetAuthUser,
  mockRateLimit,
  mockCalculateCurrentStamina,
  mockGetStaminaConfig,
  mockGetGemCostsConfig,
  prismaMock,
} = vi.hoisted(() => ({
  mockGetAuthUser: vi.fn(),
  mockRateLimit: vi.fn(() => true),
  mockCalculateCurrentStamina: vi.fn(),
  mockGetStaminaConfig: vi.fn(),
  mockGetGemCostsConfig: vi.fn(),
  prismaMock: {
    user: {
      update: vi.fn(),
    },
    character: {
      update: vi.fn(),
      findFirst: vi.fn(),
    },
    walletLedger: { findFirst: vi.fn() },
    $transaction: vi.fn(),
  },
}))

vi.mock('@/lib/auth', () => ({
  getAuthUser: mockGetAuthUser,
}))

vi.mock('@/lib/prisma', () => ({
  prisma: prismaMock,
}))

vi.mock('@/lib/rate-limit', () => ({
  rateLimit: mockRateLimit,
}))

vi.mock('@/lib/game/stamina', () => ({
  calculateCurrentStamina: mockCalculateCurrentStamina,
}))

vi.mock('@/lib/game/live-config', () => ({
  getStaminaConfig: mockGetStaminaConfig,
  getGemCostsConfig: mockGetGemCostsConfig,
  // Live DR config (AUDIT-2026-10-13 H7) — defaults mirror balance.ts.
  getStaminaRefillDRConfig: vi.fn(async () => ({ DAILY_CAP: 4, COST_MULTIPLIERS: [1, 1.6, 2.8, 4.8] })),
}))

import { GET, POST } from '@/app/api/stamina/refill/route'

type StaminaRefillTx = {
  walletLedger?: typeof prismaMock.walletLedger
  $queryRawUnsafe: ReturnType<typeof vi.fn>
  user?: {
    update: ReturnType<typeof vi.fn>
  }
  character?: {
    update: ReturnType<typeof vi.fn>
  }
}

describe('POST /api/stamina/refill', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    mockGetAuthUser.mockResolvedValue({ id: 'user-1' })
    mockRateLimit.mockResolvedValue(true)
    mockGetStaminaConfig.mockResolvedValue({
      REGEN_RATE: 1,
      REGEN_INTERVAL_MINUTES: 8,
      MAX: 120,
    })
    mockGetGemCostsConfig.mockResolvedValue({
      STAMINA_REFILL: 50,
      STAMINA_REFILL_FIRST_EVER: 15,
    })
    // Has refilled before, unless a test says otherwise.
    prismaMock.walletLedger.findFirst.mockResolvedValue({ id: 1n })
  })

  it('returns 401 when unauthorized', async () => {
    mockGetAuthUser.mockResolvedValue(null)

    const response = await POST(
      makeNextRequest('http://localhost/api/stamina/refill', {
        method: 'POST',
        body: JSON.stringify({ character_id: 'char-1' }),
      }),
    )

    expect(response.status).toBe(401)
    await expect(response.json()).resolves.toMatchObject({
      error: 'Unauthorized',
    })
  })

  it('returns 400 when stamina is already full', async () => {
    mockCalculateCurrentStamina.mockResolvedValue({
      stamina: 120,
      updated: false,
    })

    const tx = {
      $queryRawUnsafe: vi.fn()
        .mockResolvedValueOnce([{ id: 'user-1', gems: 100 }])
        .mockResolvedValueOnce([
          {
            id: 'char-1',
            user_id: 'user-1',
            current_stamina: 120,
            max_stamina: 120,
            last_stamina_update: new Date(),
          },
        ]),
    }

    prismaMock.$transaction.mockImplementation(
      async (callback: (innerTx: StaminaRefillTx) => Promise<unknown>) => callback({ walletLedger: prismaMock.walletLedger, ...tx }),
    )

    const response = await POST(
      makeNextRequest('http://localhost/api/stamina/refill', {
        method: 'POST',
        body: JSON.stringify({ character_id: 'char-1' }),
      }),
    )

    expect(response.status).toBe(400)
    await expect(response.json()).resolves.toMatchObject({
      error: 'Stamina is already full',
    })
  })

  it('returns 400 when not enough gems', async () => {
    mockCalculateCurrentStamina.mockResolvedValue({
      stamina: 60,
      updated: true,
    })

    const tx = {
      $queryRawUnsafe: vi.fn()
        .mockResolvedValueOnce([{ id: 'user-1', gems: 20 }]) // Not enough
        .mockResolvedValueOnce([
          {
            id: 'char-1',
            user_id: 'user-1',
            current_stamina: 60,
            max_stamina: 120,
            last_stamina_update: new Date(),
          },
        ]),
    }

    prismaMock.$transaction.mockImplementation(
      async (callback: (innerTx: StaminaRefillTx) => Promise<unknown>) => callback({ walletLedger: prismaMock.walletLedger, ...tx }),
    )

    const response = await POST(
      makeNextRequest('http://localhost/api/stamina/refill', {
        method: 'POST',
        body: JSON.stringify({ character_id: 'char-1' }),
      }),
    )

    expect(response.status).toBe(400)
    const data = await response.json()
    expect(data).toMatchObject({
      error: 'Not enough gems',
      required: 50,
    })
  })

  it('returns 200 and deducts gems on successful refill', async () => {
    mockCalculateCurrentStamina.mockResolvedValue({
      stamina: 60,
      updated: true,
    })

    const tx = {
      $queryRawUnsafe: vi.fn()
        .mockResolvedValueOnce([{ id: 'user-1', gems: 100 }])
        .mockResolvedValueOnce([
          {
            id: 'char-1',
            user_id: 'user-1',
            current_stamina: 60,
            max_stamina: 120,
            last_stamina_update: new Date(),
          },
        ]),
      user: {
        update: vi.fn(async () => ({ id: 'user-1', gems: 50 })),
      },
      character: {
        update: vi.fn(async () => ({
          id: 'char-1',
          currentStamina: 120,
          lastStaminaUpdate: new Date(),
        })),
      },
    }

    prismaMock.$transaction.mockImplementation(
      async (callback: (innerTx: StaminaRefillTx) => Promise<unknown>) => callback({ walletLedger: prismaMock.walletLedger, ...tx }),
    )

    const response = await POST(
      makeNextRequest('http://localhost/api/stamina/refill', {
        method: 'POST',
        body: JSON.stringify({ character_id: 'char-1' }),
      }),
    )

    expect(response.status).toBe(200)
    const data = await response.json()
    expect(data).toMatchObject({
      stamina: {
        before: 60,
        after: 120,
        max: 120,
      },
      gems_spent: 50,
      gems_remaining: 50,
    })
    expect(tx.user.update).toHaveBeenCalledWith({
      where: { id: 'user-1' },
      data: { gems: { decrement: 50 }, walletReason: 'stamina_refill', walletCharacterId: expect.any(String) },
    })
    expect(tx.character.update).toHaveBeenCalledWith({
      where: { id: 'char-1' },
      data: {
        currentStamina: 120,
        lastStaminaUpdate: expect.any(Date),
        staminaRefillsDate: expect.any(Date),
        staminaRefillsToday: 1,
      },
    })
  })

  it('applies the escalating gem cost on the second refill of the same day', async () => {
    mockCalculateCurrentStamina.mockResolvedValue({
      stamina: 60,
      updated: true,
    })

    const today = new Date()
    const tx = {
      $queryRawUnsafe: vi.fn()
        .mockResolvedValueOnce([{ id: 'user-1', gems: 100 }])
        .mockResolvedValueOnce([
          {
            id: 'char-1',
            user_id: 'user-1',
            current_stamina: 60,
            max_stamina: 120,
            last_stamina_update: today,
            stamina_refills_today: 1,
            stamina_refills_date: today,
          },
        ]),
      user: {
        update: vi.fn(async () => ({ id: 'user-1', gems: 20 })),
      },
      character: {
        update: vi.fn(async () => ({
          id: 'char-1',
          currentStamina: 120,
          lastStaminaUpdate: today,
        })),
      },
    }

    prismaMock.$transaction.mockImplementation(
      async (callback: (innerTx: StaminaRefillTx) => Promise<unknown>) => callback({ walletLedger: prismaMock.walletLedger, ...tx }),
    )

    const response = await POST(
      makeNextRequest('http://localhost/api/stamina/refill', {
        method: 'POST',
        body: JSON.stringify({ character_id: 'char-1', expected_cost: 80 }),
      }),
    )

    expect(response.status).toBe(200)
    await expect(response.json()).resolves.toMatchObject({
      gems_spent: 80,
      gems_remaining: 20,
      refill_index: 2,
      daily_cap: 4,
    })
    expect(tx.user.update).toHaveBeenCalledWith({
      where: { id: 'user-1' },
      data: { gems: { decrement: 80 }, walletReason: 'stamina_refill', walletCharacterId: expect.any(String) },
    })
  })

  it('returns 429 when the daily refill cap is reached', async () => {
    mockCalculateCurrentStamina.mockResolvedValue({
      stamina: 60,
      updated: true,
    })

    const today = new Date()
    const tx = {
      $queryRawUnsafe: vi.fn()
        .mockResolvedValueOnce([{ id: 'user-1', gems: 1000 }])
        .mockResolvedValueOnce([
          {
            id: 'char-1',
            user_id: 'user-1',
            current_stamina: 60,
            max_stamina: 120,
            last_stamina_update: today,
            stamina_refills_today: 4,
            stamina_refills_date: today,
          },
        ]),
    }

    prismaMock.$transaction.mockImplementation(
      async (callback: (innerTx: StaminaRefillTx) => Promise<unknown>) => callback({ walletLedger: prismaMock.walletLedger, ...tx }),
    )

    const response = await POST(
      makeNextRequest('http://localhost/api/stamina/refill', {
        method: 'POST',
        body: JSON.stringify({ character_id: 'char-1' }),
      }),
    )

    expect(response.status).toBe(429)
    await expect(response.json()).resolves.toMatchObject({
      error: 'Daily refill cap reached',
      cap: 4,
    })
  })

  it('verifies character ownership before refill', async () => {
    mockCalculateCurrentStamina.mockResolvedValue({
      stamina: 60,
      updated: true,
    })

    const tx = {
      $queryRawUnsafe: vi.fn()
        .mockResolvedValueOnce([{ id: 'user-1', gems: 100 }])
        .mockResolvedValueOnce([
          {
            id: 'char-1',
            user_id: 'different-user', // Not the current user
            current_stamina: 60,
            max_stamina: 120,
            last_stamina_update: new Date(),
          },
        ]),
    }

    prismaMock.$transaction.mockImplementation(
      async (callback: (innerTx: StaminaRefillTx) => Promise<unknown>) => callback({ walletLedger: prismaMock.walletLedger, ...tx }),
    )

    const response = await POST(
      makeNextRequest('http://localhost/api/stamina/refill', {
        method: 'POST',
        body: JSON.stringify({ character_id: 'char-1' }),
      }),
    )

    expect(response.status).toBe(403)
    await expect(response.json()).resolves.toMatchObject({
      error: 'Forbidden',
    })
  })

  it('returns 404 when character not found', async () => {
    const tx = {
      $queryRawUnsafe: vi.fn()
        .mockResolvedValueOnce([{ id: 'user-1', gems: 100 }])
        .mockResolvedValueOnce([]), // Character not found
    }

    prismaMock.$transaction.mockImplementation(
      async (callback: (innerTx: StaminaRefillTx) => Promise<unknown>) => callback({ walletLedger: prismaMock.walletLedger, ...tx }),
    )

    const response = await POST(
      makeNextRequest('http://localhost/api/stamina/refill', {
        method: 'POST',
        body: JSON.stringify({ character_id: 'nonexistent-char' }),
      }),
    )

    expect(response.status).toBe(404)
    await expect(response.json()).resolves.toMatchObject({
      error: 'Character not found',
    })
  })

  /** The second refill of the day, asked for with this body. */
  async function secondRefill(body: Record<string, unknown>, usedToday = 1) {
    mockCalculateCurrentStamina.mockResolvedValue({ stamina: 60, updated: true })
    const today = new Date()
    const tx = {
      $queryRawUnsafe: vi.fn()
        .mockResolvedValueOnce([{ id: 'user-1', gems: 100 }])
        .mockResolvedValueOnce([{
          id: 'char-1', user_id: 'user-1', current_stamina: 60, max_stamina: 120,
          last_stamina_update: today, stamina_refills_today: usedToday, stamina_refills_date: today,
        }]),
      user: { update: vi.fn() },
      character: { update: vi.fn() },
    }
    prismaMock.$transaction.mockImplementation(async (run: (t: StaminaRefillTx) => Promise<unknown>) => run({ walletLedger: prismaMock.walletLedger, ...tx }))
    const response = await POST(makeNextRequest('http://localhost/api/stamina/refill', {
      method: 'POST', body: JSON.stringify({ character_id: 'char-1', ...body }),
    }))
    return { response, tx }
  }

  it('takes nothing when the app showed another price', async () => {
    const { response, tx } = await secondRefill({ expected_cost: 50 })
    expect(response.status).toBe(409)
    await expect(response.json()).resolves.toMatchObject({ code: 'PRICE_CHANGED' })
    expect(tx.user.update).not.toHaveBeenCalled()
    expect(tx.character.update).not.toHaveBeenCalled()
  })

  it('takes the first price from an app that only ever showed that one', async () => {
    const { response } = await secondRefill({})
    expect(response.status).toBe(200)
    await expect(response.json()).resolves.toMatchObject({ gems_spent: 50, refill_index: 2 })
  })

  const look = () => GET(makeNextRequest('http://localhost/api/stamina/refill?character_id=char-1'))

  it('says what the next refill costs, and the one after it', async () => {
    prismaMock.character.findFirst.mockResolvedValue({
      staminaRefillsToday: 1, staminaRefillsDate: new Date(), user: { gems: 700 },
    })
    await expect((await look()).json()).resolves.toEqual({ cost: 80, regular_cost: null, next_cost: 140, left: 3, gems: 700 })
  })

  it('has no price once the day is used up, and nothing on another\'s hero', async () => {
    prismaMock.character.findFirst.mockResolvedValue({
      staminaRefillsToday: 4, staminaRefillsDate: new Date(), user: { gems: 700 },
    })
    await expect((await look()).json()).resolves.toMatchObject({ cost: null, next_cost: null, left: 0 })
    prismaMock.character.findFirst.mockResolvedValue(null)
    expect((await look()).status).toBe(404)
  })

  describe('the account\'s first refill ever', () => {
    beforeEach(() => prismaMock.walletLedger.findFirst.mockResolvedValue(null))

    it('is shown at 15, with the usual price beside it', async () => {
      prismaMock.character.findFirst.mockResolvedValue({ staminaRefillsToday: 0, staminaRefillsDate: null, user: { gems: 20 } })
      await expect((await look()).json()).resolves.toEqual({ cost: 15, regular_cost: 50, next_cost: 80, left: 4, gems: 20 })
      expect(prismaMock.walletLedger.findFirst).toHaveBeenCalledWith(
        expect.objectContaining({ where: { userId: 'user-1', reason: 'stamina_refill' } }),
      )
    })

    it.each([[{ expected_cost: 15 }], [{}]])('takes 15, whatever the app sends: %o', async (body) => {
      const { response, tx } = await secondRefill(body, 0)
      expect(response.status).toBe(200)
      await expect(response.json()).resolves.toMatchObject({ gems_spent: 15, gems_remaining: 85, refill_index: 1 })
      expect(tx.user.update).toHaveBeenCalledWith(expect.objectContaining({ data: expect.objectContaining({ gems: { decrement: 15 } }) }))
    })

    it('is gone once taken: another hero who still shows 15 pays nothing', async () => {
      prismaMock.walletLedger.findFirst.mockResolvedValue({ id: 1n })
      const { response, tx } = await secondRefill({ expected_cost: 15 }, 0)
      expect(response.status).toBe(409)
      expect(tx.user.update).not.toHaveBeenCalled()
    })

    it('is off at 0', async () => {
      mockGetGemCostsConfig.mockResolvedValue({ STAMINA_REFILL: 50, STAMINA_REFILL_FIRST_EVER: 0 })
      prismaMock.character.findFirst.mockResolvedValue({ staminaRefillsToday: 0, staminaRefillsDate: null, user: { gems: 20 } })
      await expect((await look()).json()).resolves.toMatchObject({ cost: 50, regular_cost: null })
    })
  })
})
