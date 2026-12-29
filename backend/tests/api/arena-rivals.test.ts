/**
 * Whom the arena offers, and whom it lets a hero fight: rivals who can still move
 * the rating today come first, and a bot answers only those it is put before.
 */
import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

type Card = Record<string, unknown> & { id: string; userId: string; level: number }

const { state, prismaMock } = vi.hoisted(() => {
  const state = {
    me: {} as Record<string, unknown>,
    others: [] as Array<Record<string, unknown>>,
    /** Today's fights this account has opened, by the rival's account. */
    foughtToday: [] as string[],
  }
  return {
    state,
    prismaMock: {
      character: {
        findFirst: async () => ({ id: 'me' }),
        findUnique: async () => state.me,
        // As Postgres answers it: the band, the order, then the first `take`.
        findMany: async ({ where, orderBy, take }: {
          where: { level?: { gte?: number; lte?: number; gt?: number; lt?: number } }
          orderBy?: { level: 'asc' | 'desc' }
          take: number
        }) => {
          const { gte = -Infinity, lte = Infinity, gt = -Infinity, lt = Infinity } = where.level ?? {}
          const band = state.others.filter(({ level }) => {
            const l = level as number
            return l >= gte && l <= lte && l > gt && l < lt
          })
          if (orderBy) band.sort((a, b) => ((a.level as number) - (b.level as number)) * (orderBy.level === 'asc' ? 1 : -1))
          return band.slice(0, take)
        },
      },
      pvpMatch: { findMany: async () => state.foughtToday.map((userId) => ({ player2: { userId } })) },
    },
  }
})
vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))
vi.mock('@/lib/auth', () => ({ getAuthUser: vi.fn(async () => ({ id: 'my-user' })) }))
vi.mock('@/lib/rate-limit', () => ({ rateLimit: vi.fn(async () => true) }))
vi.mock('@/lib/game/feature-flags', () => ({ isKillSwitchOn: vi.fn(async () => true), isFeatureOpen: vi.fn(async () => false) }))
vi.mock('@/lib/game/guest-bind', () => ({ refuseWalledGuest: vi.fn(async () => null) }))
vi.mock('@/lib/game/pvp-forfeit', () => ({ forfeitAbandonedMatches: vi.fn() }))
vi.mock('@/lib/game/config', () => ({
  getGameConfigs: vi.fn(async (d: Record<string, unknown>) => d),
  getGameConfig: vi.fn(async (_k: string, d: unknown) => d),
}))
// The first thing after the gates: reaching it means they let us by.
vi.mock('@/lib/game/combat-loader', () => ({ loadCombatCharacter: vi.fn(async () => { throw new Error('PAST_THE_GATE') }) }))

import { GET as opponents } from '@/app/api/pvp/opponents/route'
import { POST as start } from '@/app/api/pvp/match/start/route'
import { loadCombatCharacter } from '@/lib/game/combat-loader'
import type { CharacterStats } from '@/lib/game/combat'

const hero = (id: string, level: number, userId = `${id}-user`): Card => ({
  id, userId, level, characterName: id, class: 'warrior', origin: 'human', pvpRating: 1000, gearScore: 0, heroHall: null, portraitFrame: null,
})
const list = async () => {
  const res = await opponents(makeNextRequest('http://t/api/pvp/opponents?character_id=me'))
  return (await res.json()).opponents as Card[]
}

beforeEach(() => {
  Object.assign(state, {
    me: {
      ...hero('me', 10, 'my-user'), pvpWins: 20, pvpLosses: 10, maxHp: 200, currentHp: 200, lastHpUpdate: new Date(),
      currentStamina: 180, maxStamina: 180, lastStaminaUpdate: new Date(), freePvpToday: 0, freePvpDate: null, user: {},
    },
    others: [], foughtToday: [],
  })
})

describe('the arena\u2019s list', () => {
  it('puts a rival whose rated fights are over today behind the fresh ones of the hero\u2019s level range', async () => {
    state.others = [hero('near', 10), hero('b', 11), hero('c', 9), hero('d', 12), hero('e', 13), hero('f', 14)]
    expect((await list()).map((o) => o.id)).toEqual(['near', 'c', 'b', 'd', 'e'])
    state.foughtToday = ['near-user', 'near-user', 'near-user']
    expect((await list()).map((o) => o.id)).toEqual(['c', 'b', 'd', 'e', 'f'])
  })

  it('offers the nearest levels, not the lowest of the range', async () => {
    // QA 2026-12-28: at level 10, five of level 3, with 9, 10 and 11 standing by.
    state.me = { ...state.me, level: 10 }
    state.others = Array.from({ length: 60 }, (_, i) => hero(`r${i}`, 1 + (i % 20)))
    expect((await list()).map((o) => o.level).sort((a, b) => a - b)).toEqual([9, 9, 10, 10, 10])
  })

  it('goes outside the range for the nearest when it is empty', async () => {
    state.me = { ...state.me, level: 40 }
    state.others = Array.from({ length: 60 }, (_, i) => hero(`r${i}`, 1 + (i % 20)))
    expect(new Set((await list()).map((o) => o.level))).toEqual(new Set([19, 20]))
  })

  it('still offers him when there is nobody else near the level', async () => {
    state.others = [hero('near', 10), hero('b', 11), hero('far', 45), hero('farther', 50)]
    state.foughtToday = ['near-user', 'near-user', 'near-user']
    expect((await list()).map((o) => o.id)).toEqual(['b', 'near', 'far', 'farther'])
  })

  it('does not say whose account a rival is', async () => {
    state.others = [hero('a', 10), hero('b', 10), hero('c', 10)]
    for (const card of await list()) expect(card).not.toHaveProperty('userId')
  })
})

describe('a fight with one of the arena\u2019s bots', () => {
  const fightBot = async () => {
    const res = await start(makeNextRequest('http://t/api/pvp/match/start', {
      method: 'POST', body: JSON.stringify({ character_id: 'me', opponent_id: 'npc_mage_0_1_1' }),
    }))
    return res.status
  }
  const PAST_THE_GATE = 500

  it('opens for a newcomer, also from the list he was shown before his first fights', async () => {
    state.others = [hero('a', 10), hero('b', 10), hero('c', 10)]
    for (const fights of [0, 2, 7]) {
      Object.assign(state.me, { pvpWins: fights, pvpLosses: 0 })
      expect(await fightBot()).toBe(PAST_THE_GATE)
    }
  })

  it('does not open for a hero who has rivals to fight', async () => {
    state.others = [hero('a', 10), hero('b', 10), hero('c', 10)]
    expect(await fightBot()).toBe(409)
  })

  it('opens for anybody while there are too few rivals', async () => {
    state.others = [hero('a', 10), hero('b', 10)]
    expect(await fightBot()).toBe(PAST_THE_GATE)
  })
})

describe('bot or player', () => {
  it('says who stands behind each rival, and never whose account it is', async () => {
    state.others = [
      { ...hero('made', 10), user: { authProvider: 'bot' } },
      { ...hero('living', 10), user: { authProvider: 'email' }, lastActiveAt: new Date(), lastPlayed: null },
      { ...hero('away', 10), user: { authProvider: 'email' }, lastActiveAt: new Date(0), lastPlayed: null },
    ]
    const cards = await list()
    const by = (id: string) => cards.find((c) => c.id === id)
    expect(by('made')?.isBot).toBe(true)
    expect(by('living')?.isBot).toBe(false)
    expect(by('made')?.isOnline).toBeNull()
    expect(by('living')?.isOnline).toBe(true)
    expect(by('away')?.isOnline).toBe(false)
    for (const card of cards) {
      expect(card).not.toHaveProperty('user')
      expect(card).not.toHaveProperty('userId')
      expect(card).not.toHaveProperty('lastActiveAt')
      expect(card).not.toHaveProperty('lastPlayed')
    }
  })
})

describe('the chance on the card', () => {
  const stats = (id: string, over: Partial<CharacterStats> = {}) => ({
    id, name: id, class: 'warrior', level: 10, str: 40, agi: 10, vit: 20, end: 12, int: 10, wis: 10, luk: 10, cha: 10,
    maxHp: 400, currentHp: 400, armor: 60, magicResist: 25, combatStance: null, ...over,
  }) as CharacterStats

  it('is counted from both heroes whole, and is even against an equal', async () => {
    state.others = [hero('equal', 10), hero('strong', 10), hero('weak', 10)]
    vi.mocked(loadCombatCharacter).mockImplementation(async (id) =>
      stats(id, id === 'strong' ? { str: 60, maxHp: 600 } : id === 'weak' ? { str: 15, maxHp: 200 } : {}))
    const win = Object.fromEntries((await list()).map((c) => [c.id, (c.odds as { win: number }).win]))
    expect(win.equal).toBe(50)
    expect(win.strong).toBeLessThan(25)
    expect(win.weak).toBeGreaterThan(80)
    const { attack, yourAttack } = (await list()).find((c) => c.id === 'strong')?.odds as { attack: number; yourAttack: number }
    expect([yourAttack, attack]).toEqual([Math.floor(40 * 1.9) + 20, Math.floor(60 * 1.9) + 20])
  })

  it('is left out when a hero could not be read: the app has a guess of its own', async () => {
    state.others = [hero('a', 10), hero('b', 10), hero('c', 10)]
    expect((await list())[0]).not.toHaveProperty('odds')
  })
})
