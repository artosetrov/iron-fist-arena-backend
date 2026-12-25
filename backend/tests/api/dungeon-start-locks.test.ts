/**
 * POST /api/dungeons/start — nothing waits for a second connection while the
 * hero's row is locked (tech audit 2026-12-22, T4).
 */
import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

const { prismaMock, mockBossCount, mockFloor, state } = vi.hoisted(() => ({
  prismaMock: { $transaction: vi.fn(), dungeonProgress: { findUnique: vi.fn() } },
  mockBossCount: vi.fn(),
  mockFloor: vi.fn(),
  state: { locked: false, readsWhileLocked: 0 },
}))

vi.mock('@/lib/auth', () => ({ getAuthUser: vi.fn(async () => ({ id: 'user-1' })) }))
vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))
vi.mock('@/lib/rate-limit', () => ({ rateLimit: vi.fn(async () => true) }))
vi.mock('@/lib/game/live-config', () => ({
  getStaminaConfig: vi.fn(async () => ({ DUNGEON_EASY: 10, DUNGEON_NORMAL: 15, DUNGEON_HARD: 20 })),
}))
vi.mock('@/lib/game/stamina', () => ({ calculateCurrentStamina: vi.fn(async (s: number) => ({ stamina: s, updated: false })) }))
vi.mock('@/lib/game/dungeon', () => ({ getDungeonBossCountFromDB: mockBossCount, generateDungeonFloorFromDB: mockFloor }))

import { POST } from '@/app/api/dungeons/start/route'

function setup({ before, locked, stamina = 100 }: { before: number | null; locked: number | null; stamina?: number }) {
  const progress = (i: number | null) => (i === null ? null : { bossIndex: i, lap: 1, lapIndex: i })
  prismaMock.dungeonProgress.findUnique.mockResolvedValue(progress(before))
  const tx = {
    $queryRawUnsafe: vi.fn(async () => [
      { id: 'char-1', user_id: 'user-1', current_stamina: stamina, max_stamina: 100, last_stamina_update: null },
    ]),
    dungeonRun: { findFirst: vi.fn(async () => null), create: vi.fn(async () => ({ id: 'run-1' })) },
    dungeonProgress: { findUnique: vi.fn(async () => progress(locked)) },
    character: { update: vi.fn() },
  }
  prismaMock.$transaction.mockImplementation(async (fn: (t: typeof tx) => Promise<unknown>) => {
    state.locked = true
    try { return await fn(tx) } finally { state.locked = false }
  })
  return tx
}

const start = () =>
  POST(makeNextRequest('http://localhost/api/dungeons/start', {
    method: 'POST',
    body: JSON.stringify({ character_id: 'char-1', difficulty: 'easy', dungeon_id: 'training_camp' }),
  }))

describe('POST /api/dungeons/start', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    state.locked = false
    state.readsWhileLocked = 0
    const read = <T,>(value: T) => { if (state.locked) state.readsWhileLocked++; return value }
    mockBossCount.mockImplementation(async () => read(10))
    mockFloor.mockImplementation(async (floor: number) => read({ enemies: [{ name: `boss-${floor}` }], isBoss: true }))
  })

  it('reads the floor before the lock', async () => {
    const tx = setup({ before: 3, locked: 3 })
    const response = await start()
    expect(response.status).toBe(201)
    await expect(response.json()).resolves.toMatchObject({ run_id: 'run-1', current_floor: 4 })
    expect(state.readsWhileLocked).toBe(0)
    expect(mockFloor).toHaveBeenCalledTimes(1)
    expect(tx.character.update).toHaveBeenCalledTimes(1)
  })

  it('opens floor 1 for a first visit, and keeps a cleared dungeon shut until it is woken', async () => {
    setup({ before: null, locked: null })
    await expect((await start()).json()).resolves.toMatchObject({ current_floor: 1 })
    const tx = setup({ before: 10, locked: 10 })
    expect((await start()).status).toBe(400)
    expect(tx.character.update).not.toHaveBeenCalled()
  })

  it('trusts the locked progress when it moved in between', async () => {
    const tx = setup({ before: 3, locked: 4 })
    await expect((await start()).json()).resolves.toMatchObject({ current_floor: 5 })
    const { data } = (tx.dungeonRun.create.mock.calls as unknown as Array<[{ data: { currentFloor: number; state: { enemies: Array<{ name: string }> } } }]>)[0][0]
    expect(data.currentFloor).toBe(5)
    expect(data.state.enemies[0].name).toBe('boss-5')
  })

  it('still refuses without stamina, and charges nothing', async () => {
    const tx = setup({ before: null, locked: null, stamina: 5 })
    expect((await start()).status).toBe(400)
    expect(tx.character.update).not.toHaveBeenCalled()
  })
})
