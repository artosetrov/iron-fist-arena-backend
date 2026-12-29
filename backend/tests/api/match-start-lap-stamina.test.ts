import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

const { prismaMock, laps } = vi.hoisted(() => ({
  laps: { row: { lap: 2 } as { lap: number } | null },
  prismaMock: {
    character: { findFirst: vi.fn(), findUnique: vi.fn() },
    dungeonRun: { findFirst: vi.fn() },
    dungeonProgress: { findUnique: vi.fn() },
    $transaction: vi.fn(),
  },
}))
vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))
vi.mock('@/lib/auth', () => ({ getAuthUser: vi.fn(async () => ({ id: 'u1' })) }))
vi.mock('@/lib/rate-limit', () => ({ rateLimit: vi.fn(async () => true) }))
vi.mock('@/lib/game/feature-flags', () => ({ isKillSwitchOn: vi.fn(async () => true), isFeatureOpen: vi.fn(async () => false) }))
vi.mock('@/lib/game/pvp-forfeit', () => ({ forfeitAbandonedMatches: vi.fn() }))
vi.mock('@/lib/game/config', () => ({
  getGameConfigs: vi.fn(async (d: Record<string, unknown>) => d),
  getGameConfig: vi.fn(async (_k: string, d: unknown) => d),
}))
// The first thing after the stamina gate: reaching it means the gate let us by.
vi.mock('@/lib/game/combat-loader', () => ({ loadCombatCharacter: vi.fn(async () => { throw new Error('PAST_THE_GATE') }) }))

import { POST } from '@/app/api/pvp/match/start/route'

const start = (stamina: number) => {
  prismaMock.character.findUnique.mockResolvedValue({
    id: 'c1', userId: 'u1', class: 'warrior', level: 50, maxHp: 500, currentHp: 500, lastHpUpdate: new Date(),
    currentStamina: stamina, maxStamina: 180, lastStaminaUpdate: new Date(), freePvpToday: 0, freePvpDate: null, user: {},
  })
  return POST(makeNextRequest('http://t/api/pvp/match/start', {
    method: 'POST',
    body: JSON.stringify({ character_id: 'c1', opponent_id: 'b1', opponent_type: 'dungeon_boss', dungeon_run_id: 'r1' }),
  }))
}

describe('stamina of a dungeon boss', () => {
  beforeEach(() => {
    prismaMock.character.findFirst.mockResolvedValue({ id: 'c1' })
    prismaMock.dungeonRun.findFirst.mockResolvedValue({
      id: 'r1', dungeonId: 'training_camp', currentFloor: 1, difficulty: 'normal',
      state: { enemies: [{ id: 'b1', name: 'Dummy', level: 1, maxHp: 10, str: 1, agi: 1, armor: 0, magicResist: 0, isBoss: true }] },
    })
    prismaMock.dungeonProgress.findUnique.mockImplementation(async () => laps.row)
  })

  it('a second lap needs 10 a boss, and an unused free arena fight does not pay for it', async () => {
    laps.row = { lap: 2 }
    const res = await start(9)
    expect(res.status).toBe(400)
    expect(await res.json()).toMatchObject({ error: 'Not enough stamina', required: 10 })
    expect((await start(10)).status).toBe(500) // past the gate
  })

  it('the first lap is paid by the entry', async () => {
    for (const row of [null, { lap: 1 }]) {
      laps.row = row
      expect((await start(0)).status).toBe(500)
    }
  })
})
