import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

const { prismaMock, made, flag } = vi.hoisted(() => {
  const made: { data: Record<string, unknown> | null } = { data: null }
  const tx = {
    $queryRawUnsafe: vi.fn(async () => [{
      id: 'me', current_hp: 900, max_hp: 900, current_stamina: 180, max_stamina: 180,
      last_stamina_update: new Date(), free_pvp_today: 0, free_pvp_date: null,
    }]),
    character: { update: vi.fn(async () => ({})) },
    revengeQueue: { updateMany: vi.fn(async () => ({ count: 1 })) },
    challenge: { updateMany: vi.fn(async () => ({ count: 1 })), update: vi.fn(async () => ({})) },
    pvpMatch: { create: vi.fn(async ({ data }: { data: Record<string, unknown> }) => { made.data = data; return { id: data.id } }) },
  }
  const soon = () => new Date(Date.now() + 3_600_000)
  return {
    made,
    flag: { open: true },
    prismaMock: {
      character: { findFirst: vi.fn(async () => ({ id: 'me' })), findUnique: vi.fn() },
      equipmentInventory: { findMany: vi.fn(async () => []) },
      pvpMatch: { findMany: vi.fn(async () => []), findFirst: vi.fn(async () => null) },
      revengeQueue: { findUnique: vi.fn(async () => ({ victimId: 'me', attackerId: 'him', isUsed: false, expiresAt: soon() })) },
      challenge: { findUnique: vi.fn(async () => ({ challengerId: 'him', defenderId: 'me', status: 'pending', expiresAt: soon() })) },
      $transaction: vi.fn(async (run: (t: typeof tx) => unknown) => run(tx)),
    },
  }
})
vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))
vi.mock('@/lib/auth', () => ({ getAuthUser: vi.fn(async () => ({ id: 'u-me' })) }))
vi.mock('@/lib/rate-limit', () => ({ rateLimit: vi.fn(async () => true) }))
vi.mock('@/lib/game/feature-flags', () => ({
  isKillSwitchOn: vi.fn(async () => true),
  isFeatureOpen: vi.fn(async (key: string) => key === 'courage' && flag.open),
}))
vi.mock('@/lib/game/guest-bind', () => ({ refuseWalledGuest: vi.fn(async () => null) }))
vi.mock('@/lib/game/pvp-forfeit', () => ({ forfeitAbandonedMatches: vi.fn() }))
vi.mock('@/lib/after-response', () => ({ afterResponse: vi.fn() }))
vi.mock('@/lib/game/config', () => ({
  getGameConfigs: vi.fn(async (d: Record<string, unknown>) => d),
  getGameConfig: vi.fn(async (_k: string, d: unknown) => d),
}))
vi.mock('@/lib/game/dice-loadout', async (original) => {
  const actual = await original<typeof import('@/lib/game/dice-loadout')>()
  return { ...actual, loadDiceLoadout: vi.fn(async () => actual.emptyLoadout()) }
})
const power: Record<string, number> = {}
const stats = (id: string) => {
  const k = power[id]
  return {
    id, name: id, class: 'warrior', level: 20, str: 90 * k, agi: 30, vit: 80, end: 40, int: 10, wis: 10, luk: 15, cha: 10,
    maxHp: Math.round(900 * k), armor: 130, magicResist: 25, combatStance: { attack: 'chest', defense: 'chest' },
  }
}
vi.mock('@/lib/game/combat-loader', () => ({ loadCombatCharacter: vi.fn(async (id: string) => stats(id)) }))

import { POST } from '@/app/api/pvp/match/start/route'
import { diceHitProfile } from '@/lib/game/combat'

interface Dice { p: { hit: number }; o: { hit: number }; courage?: { hero_blow: number; foe_blow: number } }
const stored = (): Dice => (made.data as unknown as { interactiveActives: { dice: Dice } }).interactiveActives.dice
const start = async (extra: object = {}) => {
  const res = await POST(makeNextRequest('http://t/api/pvp/match/start', {
    method: 'POST', body: JSON.stringify({ character_id: 'me', opponent_id: 'him', opponent_type: 'pvp', ...extra }),
  }))
  const body = await res.json()
  expect(res.status, JSON.stringify(body)).toBe(200)
  return { body, dice: stored() }
}
const plain = async () => {
  const [me, him] = [stats('me') as never, stats('him') as never]
  return { me: (await diceHitProfile(me, him)).hit, him: (await diceHitProfile(him, me)).hit }
}

describe('POST /api/pvp/match/start: a stronger hero called out', () => {
  beforeEach(() => {
    flag.open = true
    Object.assign(power, { me: 1, him: 1.4 })
    prismaMock.character.findUnique.mockImplementation(async ({ where }: { where: { id: string } }) => ({
      id: where.id, userId: `u-${where.id}`, characterName: where.id, class: 'warrior', origin: 'orc', level: 20, maxHp: stats(where.id).maxHp,
      currentHp: 900, lastHpUpdate: new Date(), currentStamina: 180, maxStamina: 180, lastStaminaUpdate: new Date(), freePvpToday: 0,
      freePvpDate: null, pvpRating: 1000, pvpWins: 9, pvpLosses: 9, avatar: null, portraitFrame: null, heroHall: null, diceNest: null, user: {},
    }))
  })

  it('his blows land harder, the rival\u2019s weaker, and it is told and kept with the duel', async () => {
    const { body, dice } = await start()
    const raw = await plain()
    const told = body.dice.courage
    expect(told.hero_blow).toBeGreaterThan(5)
    expect(told.foe_blow).toBeLessThan(-5)
    expect(dice.p.hit).toBe(Math.round(raw.me * (1 + told.hero_blow / 100)))
    expect(dice.o.hit).toBe(Math.round(raw.him / (1 + told.hero_blow / 100)))
    expect(dice.courage).toEqual(told)
  })

  it('a revenge counts too, a challenge he only accepts does not', async () => {
    expect((await start({ revenge_id: 'r1' })).body.dice.courage).not.toBeNull()
    expect((await start({ challenge_id: 'ch1' })).body.dice.courage).toBeNull()
  })

  it('nothing changes with the flag shut, or against an equal or weaker hero', async () => {
    const same = async () => {
      const { body, dice } = await start(), raw = await plain()
      expect(body.dice.courage).toBeNull()
      expect([dice.p.hit, dice.o.hit]).toEqual([raw.me, raw.him])
    }
    flag.open = false
    await same()
    flag.open = true
    for (const him of [1, 0.7]) { power.him = him; await same() }
  })
})
