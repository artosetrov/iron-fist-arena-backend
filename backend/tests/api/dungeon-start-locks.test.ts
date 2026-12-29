/**
 * POST /api/dungeons/start — nothing waits for a second connection while the
 * hero's row is locked (tech audit 2026-12-22, T4).
 */
import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

const { prismaMock, mockBossCount, mockFloor, gate, state } = vi.hoisted(() => ({
  prismaMock: { $transaction: vi.fn(), dungeonProgress: { findUnique: vi.fn() } },
  mockBossCount: vi.fn(),
  mockFloor: vi.fn(),
  gate: vi.fn(),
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
vi.mock('@/lib/game/dungeon-access', () => ({ dungeonGate: gate }))

import { POST } from '@/app/api/dungeons/start/route'

function setup({ before, locked, stamina = 100 }: { before: number | null; locked: number | null; stamina?: number }) {
  const progress = (i: number | null) => (i === null ? null : { bossIndex: i, lap: 1, lapIndex: i, lapMask: 0 })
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
    gate.mockResolvedValue('open')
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

  it('begins nothing in a dungeon that is not there or not open yet, and charges nothing', async () => {
    setup({ before: null, locked: null })
    for (const [answer, status] of [['unknown', 404], ['locked', 403]] as const) {
      gate.mockResolvedValue(answer)
      expect((await start()).status).toBe(status)
    }
    expect(gate).toHaveBeenCalledWith(prismaMock, 'char-1', 'training_camp')
    expect(prismaMock.$transaction).not.toHaveBeenCalled()
  })

  it('knows one difficulty, whatever the body asks for', async () => {
    const tx = setup({ before: null, locked: null })
    expect((await start()).status).toBe(201)
    expect(mockFloor).toHaveBeenCalledWith(1, 'normal', 'training_camp')
    expect(tx.dungeonRun.create).toHaveBeenCalledWith({ data: expect.objectContaining({ difficulty: 'normal' }) })
    expect(tx.character.update).toHaveBeenCalledWith(expect.objectContaining({ data: expect.objectContaining({ currentStamina: 85 }) }))
  })

  it('trusts the locked progress when it moved in between', async () => {
    const tx = setup({ before: 3, locked: 4 })
    await expect((await start()).json()).resolves.toMatchObject({ current_floor: 5 })
    const { data } = (tx.dungeonRun.create.mock.calls as unknown as Array<[{ data: { currentFloor: number; state: { enemies: Array<{ name: string }> } } }]>)[0][0]
    expect(data.currentFloor).toBe(5)
    expect(data.state.enemies[0].name).toBe('boss-5')
  })

  describe('a repeated lap', () => {
    const lap = (mask: number) => ({ bossIndex: 10, lap: 2, lapIndex: mask.toString(2).replaceAll('0', '').length, lapMask: mask })
    const pick = (floor: unknown) =>
      POST(makeNextRequest('http://localhost/api/dungeons/start', {
        method: 'POST',
        body: JSON.stringify({ character_id: 'char-1', difficulty: 'easy', dungeon_id: 'training_camp', floor }),
      }))
    function open(mask: number, run: unknown = null) {
      const tx = setup({ before: null, locked: null })
      prismaMock.dungeonProgress.findUnique.mockResolvedValue(lap(mask))
      tx.dungeonProgress.findUnique.mockResolvedValue(lap(mask) as never)
      tx.dungeonRun.findFirst.mockResolvedValue(run as never)
      return Object.assign(tx, { dungeonRun: Object.assign(tx.dungeonRun, { update: vi.fn() }) })
    }
    const run = (floor: number) =>
      ({ id: 'run-7', currentFloor: floor, state: { enemies: [{ name: `boss-${floor}` }], totalGoldEarned: 5 } })

    it('opens on the boss the hero picked', async () => {
      open(0)
      await expect((await pick(7)).json()).resolves.toMatchObject({ run_id: 'run-1', current_floor: 7 })
    })

    it('an app that asks for nobody gets the first one alive', async () => {
      open(0b11)
      await expect((await pick(undefined)).json()).resolves.toMatchObject({ current_floor: 3 })
    })

    it('refuses the slain and what is no floor, and charges nothing', async () => {
      const tx = open(0b1000000)
      expect((await pick(7)).status).toBe(400)
      expect((await pick(0)).status).toBe(400)
      expect((await pick('7')).status).toBe(400)
      expect(tx.character.update).not.toHaveBeenCalled()
    })

    it('turns an open run to another boss for nothing', async () => {
      const tx = open(0b1, run(2))
      await expect((await pick(9)).json()).resolves.toMatchObject({ run_id: 'run-7', current_floor: 9 })
      expect(tx.dungeonRun.update).toHaveBeenCalledWith({
        where: { id: 'run-7' },
        data: { currentFloor: 9, state: expect.objectContaining({ enemies: [{ name: 'boss-9' }], totalGoldEarned: 5 }) },
      })
      expect(tx.character.update).not.toHaveBeenCalled()
    })

    it('hands the run back as it stands when the same boss is asked for', async () => {
      const tx = open(0b1, run(2))
      await expect((await pick(2)).json()).resolves.toMatchObject({ run_id: 'run-7', current_floor: 2 })
      expect(tx.dungeonRun.update).not.toHaveBeenCalled()
      expect(tx.character.update).not.toHaveBeenCalled()
    })
  })

  it('a run open in another dungeon does not stand in the way, and is left alone', async () => {
    const tx = setup({ before: null, locked: null })
    await expect((await start()).json()).resolves.toMatchObject({ run_id: 'run-1', current_floor: 1 })
    expect(tx.dungeonRun.findFirst).toHaveBeenCalledWith(
      expect.objectContaining({ where: { characterId: 'char-1', dungeonId: 'training_camp', difficulty: 'normal' } }),
    )
  })

  it('an app that lost its run on the first lap gets it back for nothing', async () => {
    const tx = setup({ before: 3, locked: 3, stamina: 0 })
    tx.dungeonRun.findFirst.mockResolvedValue({ id: 'run-7', currentFloor: 4, state: { enemies: [{ name: 'boss-4' }] } } as never)
    const response = await start()
    expect(response.status).toBe(201)
    await expect(response.json()).resolves.toMatchObject({ run_id: 'run-7', current_floor: 4 })
    expect(tx.dungeonRun.create).not.toHaveBeenCalled()
    expect(tx.character.update).not.toHaveBeenCalled()
  })

  it('the first lap goes in order, whatever floor is asked for', async () => {
    setup({ before: 3, locked: 3 })
    const response = await POST(makeNextRequest('http://localhost/api/dungeons/start', {
      method: 'POST',
      body: JSON.stringify({ character_id: 'char-1', difficulty: 'easy', dungeon_id: 'training_camp', floor: 10 }),
    }))
    await expect(response.json()).resolves.toMatchObject({ current_floor: 4 })
  })

  it('still refuses without stamina, and charges nothing', async () => {
    const tx = setup({ before: null, locked: null, stamina: 5 })
    expect((await start()).status).toBe(400)
    expect(tx.character.update).not.toHaveBeenCalled()
  })
})
