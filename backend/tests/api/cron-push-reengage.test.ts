/**
 * GET /api/cron/push-reengage: off until the live-config switch is on, and
 * then one message per away player, chosen by what is waiting for them.
 */
import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

const { prismaMock, mockConfig, mockSend } = vi.hoisted(() => ({
  prismaMock: {
    user: { findMany: vi.fn() },
    goldMineSession: { findMany: vi.fn() },
    pushLog: { findMany: vi.fn() },
  },
  mockConfig: vi.fn(),
  mockSend: vi.fn(),
}))

vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))
vi.mock('@/lib/game/config', () => ({ getGameConfig: mockConfig }))
vi.mock('@/lib/game/live-config', () => ({
  getStaminaConfig: vi.fn(async () => ({ MAX: 180, REGEN_RATE: 1, REGEN_INTERVAL_MINUTES: 8 })),
}))
vi.mock('@/lib/push/send', () => ({ sendPushToUsers: mockSend }))

import { GET } from '@/app/api/cron/push-reengage/route'
import { REENGAGE_MESSAGES } from '@/lib/push/reengage'

const hoursAgo = (hours: number) => new Date(Date.now() - hours * 3_600_000)

function call(secret?: string) {
  return GET(
    makeNextRequest(
      'http://localhost/api/cron/push-reengage',
      secret ? { headers: { authorization: `Bearer ${secret}` } } : undefined,
    ),
  )
}

function player(id: string, accountAgeHours: number, awayHours: number) {
  return {
    id,
    createdAt: hoursAgo(accountAgeHours),
    characters: [
      {
        id: `${id}-hero`,
        lastActiveAt: hoursAgo(awayHours),
        currentStamina: 100,
        maxStamina: 180,
        lastStaminaUpdate: hoursAgo(awayHours),
      },
    ],
  }
}

describe('GET /api/cron/push-reengage', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    process.env.CRON_SECRET = 'test-secret'
    mockSend.mockResolvedValue({ sent: 1, failed: 0, errors: [] })
    prismaMock.goldMineSession.findMany.mockResolvedValue([])
    prismaMock.pushLog.findMany.mockResolvedValue([])
  })

  it('rejects a call without the cron secret', async () => {
    const res = await call()
    expect(res.status).toBe(401)
    expect(mockConfig).not.toHaveBeenCalled()
  })

  it('is off by default and reads no player', async () => {
    mockConfig.mockImplementation(async (_key: string, fallback: unknown) => fallback)
    const res = await call('test-secret')
    expect(await res.json()).toEqual({ enabled: false, sent: 0 })
    expect(prismaMock.user.findMany).not.toHaveBeenCalled()
    expect(mockSend).not.toHaveBeenCalled()
  })

  it('sends each away player one message, picked by what is waiting', async () => {
    mockConfig.mockResolvedValue(true)
    prismaMock.user.findMany.mockResolvedValue([
      player('newcomer', 22, 21),
      player('miner', 24 * 30, 30),
      player('fighter', 24 * 30, 25),
      player('just-played', 24 * 30, 2),
      player('pushed-today', 24 * 30, 30),
    ])
    prismaMock.goldMineSession.findMany.mockResolvedValue([{ characterId: 'miner-hero' }])
    prismaMock.pushLog.findMany.mockResolvedValue([{ userId: 'pushed-today', createdAt: hoursAgo(5) }])

    const res = await call('test-secret')
    const body = await res.json()

    expect(body.byKind).toEqual({ day_two: 1, mine_ready: 1, stamina_full: 1 })
    expect(mockSend).toHaveBeenCalledTimes(3)
    expect(mockSend).toHaveBeenCalledWith(['newcomer'], expect.objectContaining({ body: REENGAGE_MESSAGES.day_two.body }))
    expect(mockSend).toHaveBeenCalledWith(['miner'], expect.objectContaining({ body: REENGAGE_MESSAGES.mine_ready.body }))
    expect(mockSend).toHaveBeenCalledWith(['fighter'], expect.objectContaining({ body: REENGAGE_MESSAGES.stamina_full.body }))
  })
})
