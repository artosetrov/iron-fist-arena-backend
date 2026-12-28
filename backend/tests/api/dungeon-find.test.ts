import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'
import { DUNGEON_LAPS } from '@/lib/game/balance'

const { prismaMock, gate } = vi.hoisted(() => ({ prismaMock: { $transaction: vi.fn() }, gate: vi.fn() }))
vi.mock('@/lib/auth', () => ({ getAuthUser: vi.fn(async () => ({ id: 'user-1' })) }))
vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))
vi.mock('@/lib/rate-limit', () => ({ rateLimit: vi.fn(async () => true) }))
vi.mock('@/lib/game/live-config', () => ({
  getDungeonLapsConfig: vi.fn(async () => ({ ...DUNGEON_LAPS })),
  getGoldRewardsConfig: vi.fn(async () => ({ PVP_WIN_BASE: 150 })),
}))
vi.mock('@/lib/game/dungeon-access', () => ({ dungeonGate: gate }))

import { POST } from '@/app/api/dungeons/find/route'

// Training Camp: 1 coins, 2 note, 3 coins, 4 purse, 5 coins, 6 gem …
const row = { bossIndex: 6, lap: 1, lapIndex: 6, lapMask: 0, findsLap: 0, findsEver: 0 }

function setup(o: { owner?: string; state?: Partial<typeof row> | null; isNew?: boolean } = {}) {
  const tx = {
    $queryRaw: vi.fn()
      .mockResolvedValueOnce([{ gold: 100, gems: 5 }])
      .mockResolvedValueOnce([{ user_id: o.owner ?? 'user-1', level: 10 }]),
    user: { update: vi.fn() },
    milestoneClaim: { createMany: vi.fn(async () => ({ count: o.isNew === false ? 0 : 1 })) },
    dungeonProgress: { findUnique: vi.fn(async () => (o.state === null ? null : { ...row, ...o.state })), upsert: vi.fn() },
  }
  prismaMock.$transaction.mockImplementation(async (fn: (t: typeof tx) => Promise<unknown>) => fn(tx))
  return tx
}
const find = (place: unknown, dungeon = 'training_camp') =>
  POST(makeNextRequest('http://localhost/api/dungeons/find', {
    method: 'POST',
    body: JSON.stringify({ character_id: 'c', dungeon_id: dungeon, place }),
  }))

describe('POST /api/dungeons/find', () => {
  beforeEach(() => { vi.clearAllMocks(); gate.mockResolvedValue('open') })

  it('gives nothing in a dungeon the hero has not opened', async () => {
    setup({ state: null })
    for (const answer of ['locked', 'unknown']) {
      gate.mockResolvedValue(answer)
      expect((await find(1)).status).toBe(400)
    }
    expect(prismaMock.$transaction).not.toHaveBeenCalled()
  })

  it('gives coins and marks them for this lap', async () => {
    const tx = setup()
    const body = await (await find(1)).json()
    expect(body).toMatchObject({ kind: 'coins', page: null, found: { gems: 0 } })
    expect(body.found.gold).toBeGreaterThan(0)
    expect(body.gold).toBe(100 + body.found.gold)
    expect(body.things[0]).toBeNull()
    expect(tx.dungeonProgress.upsert).toHaveBeenCalledWith(expect.objectContaining({ update: { findsLap: 1, findsEver: 0 } }))
  })

  it('gives a page, and no money for it', async () => {
    const tx = setup()
    await expect((await find(2)).json()).resolves.toMatchObject({ kind: 'note', page: { title: expect.any(String) }, gold: 100 })
    expect(tx.user.update).not.toHaveBeenCalled()
  })

  it('gives the crystal once per account; a second hero finds gold', async () => {
    setup()
    await expect((await find(6)).json()).resolves.toMatchObject({ found: { gold: 0, gems: DUNGEON_LAPS.FIND_GEMS }, gems: 5 + DUNGEON_LAPS.FIND_GEMS })
    setup({ isNew: false })
    const second = await (await find(6)).json()
    expect(second.found.gems).toBe(0)
    expect(second.found.gold).toBeGreaterThan(0)
  })

  it('the first place is open before any fight', async () => {
    setup({ state: null })
    expect((await find(1)).status).toBe(200)
  })

  it.each([
    ['taken already', 1, { state: { findsLap: 1 } }, 409],
    ['a page read already', 2, { state: { findsEver: 2 } }, 409],
    ['a place behind the next boss', 8, {}, 400],
    ['on a new lap, a place not walked to yet', 3, { state: { bossIndex: 10, lap: 2, lapIndex: 1, lapMask: 1 } }, 400],
    ['another player’s hero', 1, { owner: 'user-2' }, 403],
    ['no such place', 11, {}, 400],
  ])('refuses: %s', async (_name, place, o, status) => {
    const tx = setup(o)
    expect((await find(place)).status).toBe(status)
    expect(tx.user.update).not.toHaveBeenCalled()
    expect(tx.dungeonProgress.upsert).not.toHaveBeenCalled()
  })
})
