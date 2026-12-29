/**
 * Several finished fights sent in at the same moment: each counts its pay before
 * any of them is written. /pvp/match/complete looks at the day's limits once more
 * under the heroes' lock, and counts anew when one of them has been used up.
 * And what a fight leaves alone once the day's rated ones with this rival are over.
 */
import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

interface Args { where?: { id?: string; playedAt?: unknown }; data?: Record<string, unknown> & { gold?: { increment?: number } } }
type Row = Record<string, unknown>

const { state, prismaMock } = vi.hoisted(() => {
  const state = {
    match: {} as Record<string, unknown>,
    /** What `pvpMatch.count` answers, one question after another; the last one stays. */
    counts: [] as number[],
    /** Fights opened against this rival earlier today (lib/game/rated-fights.ts). */
    openedBefore: 0,
    /** The attacker's rating, moved by another fight after this one has read his row. */
    ratingMeanwhile: null as number | null,
    /** The attacker's first win, taken by another fight after this one has read his row. */
    firstWinMeanwhile: null as Date | null,
    /** How many transactions have been refused: from then on his row is read as it is. */
    refused: 0,
    /** The steps of the door with a face, as each reading of its row finds them; the last one stays. */
    door: [] as string[],
    writes: [] as Array<{ model: string; method: string; args: Args }>,
    /** The hero's open dungeon run, when the fight is with a dungeon boss. */
    run: null as Record<string, unknown> | null,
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
    'pvpMatch.count': async ({ where }) => (where?.playedAt ? state.openedBefore
      : state.counts.length > 1 ? state.counts.shift()! : state.counts[0] ?? 0),
    'character.findUnique': async ({ where }) => (where?.id === 'me'
      ? {
          ...hero('me', 'my-user'), firstWinDate: state.refused ? state.firstWinMeanwhile : null, firstWinToday: state.refused > 0 && !!state.firstWinMeanwhile,
          ...(state.refused && state.ratingMeanwhile ? { pvpRating: state.ratingMeanwhile } : {}),
        }
      : hero('foe', 'foe-user')),
    'minigameSession.findUnique': async () => {
      const step = state.door.length > 1 ? state.door.shift() : state.door[0]
      return step ? { secretData: { step } } : null
    },
    'user.findUnique': async () => ({ gold: 0, gems: 0 }),
    'dungeonRun.findFirst': async () => state.run,
    'dungeonRun.findUnique': async () => state.run,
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
      if (model === '$queryRaw') {
        return async () => [
          { id: 'me', first_win_date: state.firstWinMeanwhile, pvp_rating: state.ratingMeanwhile ?? 1200 },
          { id: 'foe', first_win_date: null, pvp_rating: 1200 },
        ]
      }
      // The lock of an open dungeon run (lib/game/dungeon-run-lock.ts) finds it; any other lock finds nothing to say.
      if (model === '$queryRawUnsafe') return async (query: string) => (state.run && /FROM dungeon_runs/.test(query) ? [state.run] : [])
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
import { getAuthUser } from '@/lib/auth'
import { CHALLENGES_PAID_PER_DAY } from '@/lib/game/pvp-match-kind'
import { chaGoldBonus } from '@/lib/game/balance'
import { beastPay, bossPay } from '@/lib/game/dungeon-pay'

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
const written = (model: string, id: string) => Object.assign({}, ...state.writes
  .filter((w) => w.model === model && w.args.where?.id === id).map((w) => w.args.data)) as Record<string, unknown>
const goldTo = (userId: string) => state.writes
  .filter((w) => w.model === 'user' && w.args.where?.id === userId)
  .reduce((sum, w) => sum + (w.args.data?.gold?.increment ?? 0), 0)

beforeEach(() => {
  Object.assign(state, { counts: [0], openedBefore: 0, firstWinMeanwhile: null, ratingMeanwhile: null, writes: [], refused: 0, door: [], run: null })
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

describe('the rating of a rival met again and again', () => {
  it('moves for both while the day\u2019s rated fights last', async () => {
    state.openedBefore = 2
    const { body } = await settle({})
    expect(body.result).toMatchObject({ is_win: true, rating_change: 16, rating_before: 1200, rating_after: 1216, rating_rests: false })
    expect(written('character', 'me')).toMatchObject({ pvpRating: 1216, pvpCalibrationGames: { increment: 1 } })
    expect(written('character', 'foe')).toMatchObject({ pvpCalibrationGames: { increment: 1 } })
    expect(written('pvpMatch', 'm1')).toMatchObject({ player1RatingAfter: 1216, player2RatingAfter: 1184 })
  })

  it.each([['won', 'p'], ['lost', 'o']])('rests after them in a fight %s, and nothing else does', async (_how, winner) => {
    state.openedBefore = 3
    const lost = winner === 'o'
    const { body } = await settle({
      interactiveActives: { dice: { finished: true, winner } },
      ...(lost ? { interactiveChoices: [{
        idx: 1, player_atk: 'head', player_def: 'chest', opp_atk: 'legs', opp_def: 'chest', player_strike: {}, opp_strike: {},
        attacker_hp_after: 0, defender_hp_after: 200,
      }] } : {}),
    })
    expect(body.result).toMatchObject({ is_win: !lost, rating_change: 0, rating_before: 1200, rating_after: 1200, rating_rests: true })
    expect(body.result.gold_reward).toBeGreaterThan(0)
    for (const hero of ['me', 'foe']) {
      expect(written('character', hero)).not.toHaveProperty('pvpRating')
      expect(written('character', hero)).not.toHaveProperty('pvpCalibrationGames')
    }
    expect(written('character', 'me')).toHaveProperty(lost ? 'pvpLosses' : 'pvpWins')
    expect(written('character', 'foe')).toHaveProperty(lost ? 'pvpWins' : 'pvpLosses')
    expect(written('pvpMatch', 'm1')).toMatchObject({ status: 'completed' })
    expect(written('pvpMatch', 'm1')).not.toHaveProperty('player1RatingAfter')
    expect(written('pvpMatch', 'm1')).not.toHaveProperty('player2RatingAfter')
  })

  it('goes the same way with the arena\u2019s bots', async () => {
    const bot = { opponentType: 'bot', matchType: 'bot', player2Id: null, opponentSnapshot: { kind: 'bot', id: 'npc_x', character_name: 'Bot', class: 'mage', level: 10, avatar: null, max_hp: 300 } }
    expect((await settle(bot)).body.result).toMatchObject({ rating_change: 10, rating_rests: false })
    state.openedBefore = 3
    expect((await settle(bot)).body.result).toMatchObject({ rating_change: 0, rating_rests: true })
  })

  it('is counted from where it stands when another fight has just moved it', async () => {
    state.ratingMeanwhile = 1150
    const { status, body } = await settle({})
    expect(status).toBe(200)
    expect(state.refused).toBe(1)
    expect(body.result.rating_before).toBe(1150)
    expect(written('character', 'me').pvpRating).toBe(body.result.rating_after)
  })
})

describe('the Knot, the boss of the door with a face', () => {
  const knot = (over: Record<string, unknown> = {}) => settle({
    opponentType: 'quest_boss', matchType: 'quest_boss', player2Id: null, bossKey: 'the_knot',
    opponentSnapshot: { kind: 'quest_boss', id: 'the_knot', character_name: 'The Knot', class: 'warrior', level: 4, avatar: null, max_hp: 300 },
    ...over,
  })
  const doorWrites = () => state.writes.filter((w) => w.model === 'minigameSession')

  it('pays XP and its bone, no gold and no loot, and leaves the arena alone', async () => {
    state.door = ['taken']
    const { status, body } = await knot()
    expect(status).toBe(200)
    expect(body).toMatchObject({ loot: [], opponent_type: 'quest_boss', result: { is_win: true, gold_reward: 0, xp_reward: 60, rating_change: 0 } })
    expect(goldTo('my-user')).toBe(0)
    expect(doorWrites()).toHaveLength(1)
    expect(doorWrites()[0].args).toMatchObject({ update: { secretData: { step: 'knot_slain' } } })
    for (const field of ['pvpRating', 'pvpWins', 'firstWinDate']) expect(written('character', 'me')).not.toHaveProperty(field)
  })

  it('keeps its bone when it wins', async () => {
    state.door = ['taken']
    const { body } = await knot({
      interactiveActives: { dice: { finished: true, winner: 'o' } },
      interactiveChoices: [{ idx: 1, player_atk: 'head', player_def: 'chest', opp_atk: 'legs', opp_def: 'chest', player_strike: {}, opp_strike: {}, attacker_hp_after: 0, defender_hp_after: 90 }],
    })
    expect(body.result).toMatchObject({ is_win: false, gold_reward: 0, xp_reward: 0 })
    expect(doorWrites()).toHaveLength(0)
  })

  it('pays once when two fights with it are won side by side', async () => {
    // Alive when the pay was counted, dead under the lock: counted anew, for nothing.
    state.door = ['taken', 'knot_slain']
    const { status, body } = await knot()
    expect(status).toBe(200)
    expect(state.refused).toBe(1)
    expect(body.result).toMatchObject({ is_win: true, xp_reward: 0 })
    expect(doorWrites()).toHaveLength(0)
  })
})

describe('what a monster pays (lib/game/dungeon-pay.ts)', () => {
  it('a world beast pays a whole arena win of its own level, not of the hero\u2019s', async () => {
    const { status, body } = await settle({
      opponentType: 'world_beast', matchType: 'world_beast', player2Id: null, bossKey: 'beast_rootmother',
      opponentSnapshot: { kind: 'world_beast', id: 'beast_rootmother', character_name: 'The Rootmother', class: 'warrior', level: 30, avatar: null, max_hp: 2790 },
    })
    expect(status, JSON.stringify(body)).toBe(200)
    const pay = beastPay(30)
    expect(pay).toEqual({ gold: 324, xp: 324 })
    expect(body.result).toMatchObject({ is_win: true, gold_reward: Math.floor(chaGoldBonus(pay.gold, 5)), xp_reward: pay.xp, rating_change: 0 })
  })

  it('a dungeon boss pays by his level and his floor: the Lich King an arena win of level 20', async () => {
    state.run = {
      id: 'r1', characterId: 'me', dungeonId: 'desecrated_catacombs', currentFloor: 10, difficulty: 'normal',
      state: { enemies: [{ id: 'b10', name: 'Lich King Verath', level: 20, maxHp: 1720, str: 188, agi: 44, armor: 46, magicResist: 14, isBoss: true }], isBoss: true, floorsCleared: 9, totalGoldEarned: 0, totalXpEarned: 0 },
    }
    const { status, body } = await settle({
      opponentType: 'dungeon_boss', matchType: 'dungeon_boss', player2Id: null, bossKey: 'b10', dungeonRunId: 'r1',
      opponentSnapshot: { kind: 'dungeon_boss', id: 'b10', character_name: 'Lich King Verath', class: 'warrior', level: 20, avatar: null, max_hp: 1720 },
    })
    expect(status, JSON.stringify(body)).toBe(200)
    const pay = bossPay({ level: 20, floor: 10 })
    expect(pay).toEqual({ gold: 264, xp: 264 })
    const paid = (gold: number) => Math.floor(chaGoldBonus(gold, 5))
    // The grave and the sack are his gold; an empty chest adds a fifth of it.
    expect([paid(pay.gold), paid(pay.gold) + paid(pay.gold * 0.2)]).toContain(body.result.gold_reward)
    expect(body.result.xp_reward).toBe(pay.xp)
    const room = body.dungeon.room
    expect(room.grave.gold + (room.sack?.gold ?? 0)).toBe(paid(pay.gold))
    // Nothing in the fake catalog: the chest held a shard or nothing, and the gold lies there instead.
    expect(room.chest.items.every((i: { type: string }) => i.type === 'shard')).toBe(true)
    expect(room.chest.gold).toBe(paid(pay.gold * 0.2))
    expect(body.dungeon.training_dr.xp_raw).toBe(pay.xp)
  })
})

describe('a live duel, settled from the far seat', () => {
  // Two fighters see it end at once, and either app may be the one still there (lib/game/live-duel.ts).
  const live = {
    matchType: 'challenge',
    interactiveActives: { dice: { finished: true, winner: 'p', live: { v: 1 } } },
    player1: { userId: 'my-user' }, player2: { userId: 'foe-user' },
  }
  const seatedAs = (id: string) => vi.mocked(getAuthUser).mockResolvedValue({ id } as never)

  it('is settled in the owner\u2019s name, for the same pay, and his result is not the guest\u2019s to read', async () => {
    seatedAs('foe-user')
    const { status, body } = await settle(live)
    expect(status, JSON.stringify(body)).toBe(200)
    expect(body).toEqual({ settled: true })
    expect(written('pvpMatch', 'm1')).toMatchObject({ status: 'completed', winnerId: 'me', loserId: 'foe' })
    expect(goldTo('my-user')).toBeGreaterThan(0)
    expect(goldTo('foe-user')).toBeGreaterThan(0)
  })

  it('pays what the owner\u2019s own settling pays', async () => {
    const mine = await settle(live)
    const [owner, guest] = [goldTo('my-user'), goldTo('foe-user')]
    expect(mine.body.result.gold_reward).toBe(owner)
    state.writes = []
    seatedAs('foe-user')
    await settle(live)
    expect([goldTo('my-user'), goldTo('foe-user')]).toEqual([owner, guest])
  })

  it('stays shut to a stranger, and to the far seat of a duel fought alone', async () => {
    seatedAs('somebody')
    expect((await settle(live)).status).toBe(403)
    seatedAs('foe-user')
    expect((await settle({ ...live, interactiveActives: { dice: { finished: true, winner: 'p' } } })).status).toBe(403)
    expect(state.writes).toEqual([])
  })

  it('cannot be settled before it is over', async () => {
    seatedAs('foe-user')
    const early = await settle({ ...live, interactiveActives: { dice: { finished: false, winner: null, live: { v: 1 } } } })
    expect(early.status).toBe(409)
    expect(state.writes).toEqual([])
  })
})
