import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

const { prismaMock } = vi.hoisted(() => ({
  prismaMock: {
    character: { findFirst: vi.fn(), findUnique: vi.fn() },
    pvpMatch: { findUnique: vi.fn(), findFirst: vi.fn() },
    $transaction: vi.fn(),
  },
}))
vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))
vi.mock('@/lib/auth', () => ({ getAuthUser: vi.fn(async () => ({ id: 'u1' })) }))
vi.mock('@/lib/rate-limit', () => ({ rateLimit: vi.fn(async () => true) }))
vi.mock('@/lib/game/feature-flags', () => ({ isKillSwitchOn: vi.fn(async () => true), isFeatureOpen: vi.fn(async () => false) }))
vi.mock('@/lib/game/guest-bind', () => ({ refuseWalledGuest: vi.fn(async () => null) }))
vi.mock('@/lib/game/pvp-forfeit', () => ({ forfeitAbandonedMatches: vi.fn() }))
vi.mock('@/lib/game/config', () => ({
  getGameConfigs: vi.fn(async (d: Record<string, unknown>) => d),
  getGameConfig: vi.fn(async (_k: string, d: unknown) => d),
}))
// The first thing after the stamina gate: reaching it means the gate let us by.
vi.mock('@/lib/game/combat-loader', () => ({ loadCombatCharacter: vi.fn(async () => { throw new Error('PAST_THE_GATE') }) }))

import { POST } from '@/app/api/pvp/match/start/route'

const start = (extra: object = {}) => POST(makeNextRequest('http://t/api/pvp/match/start', {
  method: 'POST',
  body: JSON.stringify({ character_id: 'c1', opponent_id: 'npc_1', opponent_type: 'bot', ...extra }),
}))

describe('a free rematch at the stamina gate', () => {
  beforeEach(() => {
    prismaMock.character.findFirst.mockResolvedValue({ id: 'c1' })
    // No stamina, no free fights left.
    prismaMock.character.findUnique.mockResolvedValue({
      id: 'c1', userId: 'u1', class: 'warrior', level: 2, maxHp: 200, currentHp: 200, lastHpUpdate: new Date(),
      currentStamina: 0, maxStamina: 180, lastStaminaUpdate: new Date(), freePvpToday: 3, freePvpDate: new Date(), user: {},
      pvpWins: 1, pvpLosses: 1,
    })
    prismaMock.pvpMatch.findFirst.mockResolvedValue(null)
    prismaMock.pvpMatch.findUnique.mockResolvedValue({
      id: 'm1', player1Id: 'c1', player2Id: null, botKey: 'npc_1', opponentType: 'bot', matchType: 'bot', status: 'completed',
      loserId: 'c1', updatedAt: new Date(), interactiveActives: { dice: { finished: true, o: { hp: 4, maxHp: 199 } } },
    })
  })

  it('opens with an empty stamina bar, where a plain fight does not', async () => {
    expect((await start()).status).toBe(400)
    expect((await start({ rematch_of: 'm1' })).status).toBe(500) // past the gate
  })

  it('does not ask how much HP the hero has: a duel starts at full HP', async () => {
    const hero = await prismaMock.character.findUnique()
    prismaMock.character.findUnique.mockResolvedValue({ ...hero, currentHp: 1 })
    expect((await start({ rematch_of: 'm1' })).status).toBe(500) // past the gate
  })

  it('is refused, not charged for, once today\u2019s is spent or the rival is another', async () => {
    expect((await start({ rematch_of: 'm1', opponent_id: 'npc_2' })).status).toBe(409)
    prismaMock.pvpMatch.findFirst.mockResolvedValue({ id: 'm0' })
    const res = await start({ rematch_of: 'm1' })
    expect(res.status).toBe(409)
    expect(await res.json()).toMatchObject({ code: 'REMATCH_UNAVAILABLE' })
  })

  it('is an arena fight only', async () => {
    expect((await start({ rematch_of: 'm1', opponent_type: 'dungeon_boss', dungeon_run_id: 'r1' })).status).toBe(400)
  })
})
