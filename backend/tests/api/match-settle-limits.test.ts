/**
 * Several finished fights sent in at the same moment: each counts its pay before
 * any of them is written. /pvp/match/complete looks at the day's limits once more
 * under the heroes' lock, and counts anew when one of them has been used up.
 */
import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

interface Args { where?: { id?: string }; data?: { gold?: { increment?: number } } }
type Row = Record<string, unknown>

const { state, prismaMock } = vi.hoisted(() => {
  const state = {
    match: {} as Record<string, unknown>,
    /** What `pvpMatch.count` answers, one question after another; the last one stays. */
    counts: [] as number[],
    /** The attacker's first win, taken by another fight after this one has read his row. */
    firstWinMeanwhile: null as Date | null,
    /** How many transactions have been refused: from then on his row is read as it is. */
    refused: 0,
    writes: [] as Array<{ model: string; method: string; args: Args }>,
  }
  const hero = (id: string, userId: string) => ({
    id, userId, characterName: id, class: 'warrior', origin: 'human', avatar: null, level: 10, maxHp: 500, currentHp: 500,
    lastHpUpdate: new Date(), currentStamina: 100, maxStamina: 180, lastStaminaUpdate: new Date(), pvpRating: 1200,
    pvpCalibrationGames: 20, pvpWins: 5, pvpLosses: 5, pvpWinStreak: 0, pvpLossStreak: 0, freePvpToday: 0, freePvpDate: null,
    firstWinToday: false, firstWinDate: null, highestPvpRank: 1200, luk: 5, cha: 5, zoneProfile: null, referralCode: id, user: {},
    currentXp: 0, equipment: [],
  })
  const own: Record<string, (args: Args) => Promise<unknown>> = {
    'pvpMatch.findUnique': async () => state.match,
    'pvpMatch.count': async () => (state.counts.length > 1 ? state.counts.shift()! : state.counts[0] ?? 0),
    'character.findUnique': async ({ where }) => (where?.id === 'me'
      ? { ...hero('me', 'my-user'), firstWinDate: state.refused ? state.firstWinMeanwhile : null, firstWinToday: state.refused > 0 && !!state.firstWinMeanwhile }
      : hero('foe', 'foe-user')),
    'user.findUnique': async () => ({ gold: 0, gems: 0 }),
  }
  const answer = (model: string, method: string) => async (args: Args) => {
    const special = own[`${model}.${method}`]
    if (special) return special(args)
    if (/^(update|create|upsert|delete)/.test(method)) state.writes.push({ model, method, args })
    if (/Many$/.test(method)) return method === 'findMany' ? [] : { count: 1 }
    if (method === 'count') return 0
    return /^(update|create|upsert)/.test(method) ? { ...hero('me', 'my-user'), gold: 0, gems: 0 } : null
  }
  const prismaMock: Row = new Proxy({}, {
    get: (_t, model: string) => {
      if (model === 'then') return undefined
      if (model === '$queryRaw') return async () => [{ id: 'me', first_win_date: state.firstWinMeanwhile }, { id: 'foe', first_win_date: null }]
      if (model === '$queryRawUnsafe') return async () => []
      if (model === '$executeRaw') return async () => 1
      if (model === '$transaction') {
        // What a refused transaction wrote is not written.
        return async (run: (tx: Row) => Promise<unknown>) => {
          const before = state.writes.length
          try { return await run(prismaMock) } catch (error) { state.writes.length = before; state.refused++; throw error }
        }
      }
      return new Proxy({}, { get: (_m, method: string) => answer(model, method) })
    },
  })
  return { state, prismaMock }
})

vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))
vi.mock('@/lib/auth', () => ({ getAuthUser: vi.fn(async () => ({ id: 'my-user' })) }))
vi.mock('@/lib/rate-limit', () => ({ rateLimit: vi.fn(async () => true) }))
vi.mock('@/lib/cache', () => ({ cacheGet: vi.fn(async () => null), cacheSet: vi.fn(), cacheDelete: vi.fn(), cacheDeletePrefix: vi.fn() }))
vi.mock('@/lib/after-response', () => ({ afterResponse: vi.fn() }))
vi.mock('@/lib/game/config', () => ({
  getGameConfigs: vi.fn(async (d: Record<string, unknown>) => d),
  getGameConfig: vi.fn(async (_k: string, d: unknown) => d),
}))
vi.mock('@/lib/game/progression', async (original) => ({ ...(await original<object>()), applyLevelUp: vi.fn(async () => null) }))

import { POST as complete } from '@/app/api/pvp/match/complete/route'
import { CHALLENGES_PAID_PER_DAY } from '@/lib/game/pvp-match-kind'

const settle = async (over: Record<string, unknown>) => {
  state.match = {
    id: 'm1', status: 'in_progress', opponentType: 'pvp', matchType: 'ranked', isRevenge: false, player1Id: 'me', player2Id: 'foe',
    player1RatingBefore: 1200, player2RatingBefore: 1200, opponentSnapshot: null, dungeonRunId: null, playedAt: new Date(),
    interactiveActives: { dice: { finished: true, winner: 'p' } },
    interactiveChoices: [{
      idx: 1, player_atk: 'head', player_def: 'chest', opp_atk: 'legs', opp_def: 'chest', player_strike: {}, opp_strike: {},
      attacker_hp_after: 200, defender_hp_after: 0,
    }],
    ...over,
  }
  const res = await complete(makeNextRequest('http://t/api', { method: 'POST', body: JSON.stringify({ match_id: 'm1' }) }) as never)
  return { status: res.status, body: await res.json() }
}
const goldTo = (userId: string) => state.writes
  .filter((w) => w.model === 'user' && w.args.where?.id === userId)
  .reduce((sum, w) => sum + (w.args.data?.gold?.increment ?? 0), 0)

beforeEach(() => {
  Object.assign(state, { counts: [0], firstWinMeanwhile: null, writes: [], refused: 0 })
})

describe('the first win of the day', () => {
  it('pays double once, however many fights end together', async () => {
    const first = await settle({})
    expect(first.body.result.first_win_bonus).toBe(true)
    const doubled = goldTo('my-user')

    Object.assign(state, { writes: [], firstWinMeanwhile: new Date() })
    const second = await settle({})
    expect(second.status).toBe(200)
    expect(state.refused).toBe(1)
    expect(second.body.result.first_win_bonus).toBe(false)
    expect(goldTo('my-user')).toBeGreaterThan(0)
    expect(goldTo('my-user')).toBeLessThan(doubled)
  })
})

describe('the paid challenges of the day', () => {
  it('are paid to both while there are any', async () => {
    const { status, body } = await settle({ matchType: 'challenge' })
    expect(status).toBe(200)
    expect(body.result.gold_reward).toBeGreaterThan(0)
    expect(goldTo('foe-user')).toBeGreaterThan(0)
  })

  it('are not overdrawn by fights that end together', async () => {
    // Before the lock nine were settled for each; under it there are eleven, this one among them; then ten without it.
    state.counts = [CHALLENGES_PAID_PER_DAY - 1, CHALLENGES_PAID_PER_DAY - 1, CHALLENGES_PAID_PER_DAY + 1, CHALLENGES_PAID_PER_DAY]
    const { status, body } = await settle({ matchType: 'challenge' })
    expect(status).toBe(200)
    expect(body.result).toMatchObject({ is_win: true, gold_reward: 0, xp_reward: 0 })
    expect(goldTo('my-user') + goldTo('foe-user')).toBe(0)
  })
})
