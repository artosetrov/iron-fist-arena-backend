import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'
import { DUNGEON_LAPS } from '@/lib/game/balance'

const { prismaMock } = vi.hoisted(() => ({ prismaMock: { $transaction: vi.fn() } }))
vi.mock('@/lib/auth', () => ({ getAuthUser: vi.fn(async () => ({ id: 'user-1' })) }))
vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))
vi.mock('@/lib/rate-limit', () => ({ rateLimit: vi.fn(async () => true) }))
vi.mock('@/lib/game/live-config', () => ({
  getDungeonLapsConfig: vi.fn(async () => ({ ...DUNGEON_LAPS })),
  getGoldRewardsConfig: vi.fn(async () => ({ PVP_WIN_BASE: 150 })),
}))
vi.mock('@/lib/game/dungeon', () => ({ getDungeonBossCountFromDB: vi.fn(async () => 10) }))

import { POST } from '@/app/api/dungeons/wake/route'

const cleared = { bossIndex: 10, lap: 1, lapIndex: 10, lapMask: 0, clearedAt: new Date(), paidWakeAt: null as Date | null }

function setup(o: { gold?: number; gems?: number; owner?: string; state?: Partial<typeof cleared> | null } = {}) {
  const row = o.state === null ? null : { ...cleared, clearedAt: new Date(), ...o.state }
  const tx = {
    $queryRaw: vi.fn()
      .mockResolvedValueOnce([{ gold: o.gold ?? 99_999, gems: o.gems ?? 999 }])
      .mockResolvedValueOnce([{ user_id: o.owner ?? 'user-1', level: 10 }]),
    user: { update: vi.fn() },
    dungeonProgress: {
      findUnique: vi.fn(async () => row),
      update: vi.fn(async () => ({ ...row, lap: 2, lapIndex: 0, lapMask: 0, clearedAt: null, paidWakeAt: new Date() })),
    },
  }
  prismaMock.$transaction.mockImplementation(async (fn: (t: typeof tx) => Promise<unknown>) => fn(tx))
  return tx
}
const wake = (pay: string) =>
  POST(makeNextRequest('http://localhost/api/dungeons/wake', {
    method: 'POST',
    body: JSON.stringify({ character_id: 'c', dungeon_id: 'training_camp', pay }),
  }))

describe('POST /api/dungeons/wake', () => {
  beforeEach(() => vi.clearAllMocks())

  it('takes 40 gems and starts the second lap', async () => {
    const tx = setup()
    const response = await wake('gems')
    expect(response.status).toBe(200)
    await expect(response.json()).resolves.toMatchObject({ lap: { lap: 2, slain: 0, is_asleep: false }, spent: { gold: 0, gems: 40 }, gems: 959 })
    expect(tx.user.update).toHaveBeenCalledTimes(1)
  })

  it('takes nothing once it wakes by itself, whatever was tapped', async () => {
    const tx = setup({ state: { clearedAt: new Date(Date.now() - 86_400_000) } })
    await expect((await wake('gold')).json()).resolves.toMatchObject({ spent: { gold: 0, gems: 0 } })
    expect(tx.user.update).not.toHaveBeenCalled()
  })

  it('a repeated lap wakes the next day with bosses left alive', async () => {
    const tx = setup({ state: { lap: 2, lapIndex: 1, lapMask: 512, clearedAt: new Date(Date.now() - 86_400_000) } })
    expect((await wake('free')).status).toBe(200)
    expect(tx.dungeonProgress.update).toHaveBeenCalledWith(expect.objectContaining({ data: expect.objectContaining({ lapIndex: 0, lapMask: 0 }) }))
  })

  it.each([
    ['too early for free', 'free', {}, 400],
    ['no gold', 'gold', { gold: 3 }, 400],
    ['no gems', 'gems', { gems: 39 }, 400],
    ['paid once today', 'gems', { state: { paidWakeAt: new Date() } }, 400],
    ['bosses still standing', 'gems', { state: { bossIndex: 4, lapIndex: 4 } }, 400],
    ['paying for a repeated lap with bosses left', 'gems', { state: { lap: 2, lapIndex: 1, lapMask: 512 } }, 400],
    ['a repeated lap where nobody fell', 'free', { state: { lap: 2, lapIndex: 0, clearedAt: null as unknown as Date } }, 400],
    ['never entered', 'gems', { state: null }, 400],
    ['another player’s hero', 'gems', { owner: 'user-2' }, 403],
    ['an unknown way to pay', 'love', {}, 400],
  ])('refuses: %s', async (_name, pay, o, status) => {
    const tx = setup(o)
    expect((await wake(pay)).status).toBe(status)
    expect(tx.user.update).not.toHaveBeenCalled()
    expect(tx.dungeonProgress.update).not.toHaveBeenCalled()
  })
})
