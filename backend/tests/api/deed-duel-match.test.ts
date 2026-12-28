/**
 * The Crossroads' fight on the dice board: /pvp/match/start with a go of the
 * place, and /pvp/match/complete settling that go (lib/game/deed-duel.ts).
 */
import { beforeEach, describe, expect, it, vi } from 'vitest'
import { markTable } from '../helpers/account-marks'
import { makeNextRequest } from '../helpers/next-request'

const { state, prismaMock, tx, open, grant } = vi.hoisted(() => {
  const state: {
    go: Record<string, unknown> | null
    match: Record<string, unknown> | null
    hero: Record<string, unknown>
    closes: number
  } = { go: null, match: null, hero: {}, closes: 1 }
  const tx = {
    $queryRawUnsafe: vi.fn(async () => [{ id: 'row' }]),
    minigameSession: {
      findFirst: vi.fn(async () => state.go),
      findMany: vi.fn(async () => []),
      update: vi.fn(async () => ({})),
    },
    milestoneClaim: {} as ReturnType<typeof markTable>,
    pvpMatch: { updateMany: vi.fn(async () => ({ count: state.closes })) },
    character: { update: vi.fn(async () => ({})) },
  }
  const rival = {
    id: 'rival', userId: 'somebody', characterName: 'Mora', class: 'rogue', origin: 'orc', avatar: 'orc-rogue-1',
    level: 29, maxHp: 1400, currentHp: 1400, pvpRating: 1500, pvpCalibrationGames: 20, pvpWins: 9, pvpLosses: 3,
    highestPvpRank: null, referralCode: 'MORA', user: {},
  }
  const prismaMock = {
    character: {
      findFirst: vi.fn(async () => ({ id: 'hero' })),
      findUnique: vi.fn(async (args: { where: { id: string } }) => (args.where.id === 'hero' ? state.hero : rival)),
      update: vi.fn(async () => ({})),
    },
    minigameSession: { findUnique: vi.fn(async () => state.go) },
    pvpMatch: { findUnique: vi.fn(async () => state.match), updateMany: vi.fn(async () => ({ count: 1 })) },
    $transaction: vi.fn(async (run: (t: unknown) => unknown) => run(tx)),
  }
  return { state, prismaMock, tx, open: vi.fn(), grant: vi.fn() }
})

vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))
vi.mock('@/lib/auth', () => ({ getAuthUser: vi.fn(async () => ({ id: 'me' })) }))
vi.mock('@/lib/rate-limit', () => ({ rateLimit: vi.fn(async () => true) }))
vi.mock('@/lib/game/feature-flags', () => ({ isKillSwitchOn: vi.fn(async () => true), isFeatureOpen: open }))
vi.mock('@/lib/game/pvp-forfeit', () => ({ forfeitAbandonedMatches: vi.fn() }))
vi.mock('@/lib/game/config', () => ({
  getGameConfigs: vi.fn(async (d: Record<string, unknown>) => d),
  getGameConfig: vi.fn(async (_k: string, d: unknown) => d),
}))
vi.mock('@/lib/game/reward-grants', () => ({ grantRewardEntries: grant }))
// The first thing after the HP and stamina gates: reaching it means they let the hero by.
vi.mock('@/lib/game/combat-loader', () => ({
  loadCombatCharacter: vi.fn(async () => { throw new Error('PAST_THE_GATES') }),
  invalidateSkillCache: vi.fn(),
  invalidatePassiveCache: vi.fn(),
}))

import { POST as start } from '@/app/api/pvp/match/start/route'
import { POST as complete } from '@/app/api/pvp/match/complete/route'
import { deedPaidMark } from '@/lib/game/account-day'
import { loadCombatCharacter } from '@/lib/game/combat-loader'
import { OUTLINE_ID } from '@/lib/game/deed-duel'
import { deedPay, worldDeed } from '@/lib/game/world-deeds'

const crossroads = worldDeed('cross')!
const soon = () => new Date(Date.now() + 600_000)

const goRow = (over: Record<string, unknown> = {}, go: Record<string, unknown> = {}) => ({
  id: 'go', characterId: 'hero', gameType: 'world_deed', status: 'pending', expiresAt: soon(),
  secretData: { deed: 'cross', pays: true, level: 30, stamina: 10, rival: 'rival', ...go }, ...over,
})

const post = (route: (req: never) => Promise<Response>, body: unknown) =>
  route(makeNextRequest('http://t/api', { method: 'POST', body: JSON.stringify(body) }) as never)

beforeEach(() => {
  vi.clearAllMocks()
  open.mockResolvedValue(true)
  grant.mockResolvedValue({ levelUpResult: null })
  tx.milestoneClaim = markTable()
  state.closes = 1
  state.go = goRow()
  state.match = null
  // Worn down and out of breath: an arena fight would turn him away twice.
  state.hero = {
    id: 'hero', userId: 'me', characterName: 'Varga', class: 'warrior', origin: 'human', avatar: 'human-warrior-1',
    level: 30, maxHp: 1500, currentHp: 10, lastHpUpdate: new Date(), currentStamina: 0, maxStamina: 180,
    lastStaminaUpdate: new Date(), pvpRating: 1200, pvpCalibrationGames: 20, pvpWins: 5, pvpLosses: 5,
    pvpWinStreak: 2, pvpLossStreak: 0, freePvpToday: 0, freePvpDate: null, firstWinToday: false, firstWinDate: null,
    highestPvpRank: null, luk: 5, cha: 5, zoneProfile: null, referralCode: 'VARGA', user: {},
  }
})

describe('POST /api/pvp/match/start with a go of the Crossroads', () => {
  const open = (over: Record<string, unknown> = {}) =>
    post(start, { character_id: 'hero', opponent_id: 'rival', opponent_type: 'pvp', deed_session_id: 'go', ...over })

  it('asks for neither health nor stamina: the go has paid for the fight', async () => {
    const response = await open()
    expect(response.status).toBe(500) // past both gates, at the mocked loader
    expect((await response.json()).detail).toBe('PAST_THE_GATES')
  })

  it('without a go the arena does not turn the same hero away for his health either', async () => {
    const response = await open({ deed_session_id: undefined })
    // Past the gate (Art, 2026-12-28: a duel starts at full HP).
    expect((await response.json()).error).not.toMatch(/health/i)
  })

  it('refuses a go against anybody but the hero it named', async () => {
    state.go = goRow({}, { rival: 'somebody-else' })
    expect((await open()).status).toBe(400)
  })

  it('refuses a go that was fought, is over, or is not the hero\'s', async () => {
    state.go = goRow({}, { match: 'an-earlier-fight' })
    expect((await open()).status).toBe(409)
    state.go = goRow({ status: 'claimed' })
    expect((await open()).status).toBe(409)
    state.go = goRow({ characterId: 'someone' })
    expect((await open()).status).toBe(409)
    state.go = null
    expect((await open()).status).toBe(409)
  })

  it('refuses a go of a place that is no fight', async () => {
    state.go = goRow({}, { deed: 'camp' })
    expect((await open()).status).toBe(409)
  })

  it('is one kind of duel at a time, and only against a player', async () => {
    expect((await open({ revenge_id: 'r1' })).status).toBe(400)
    expect((await open({ opponent_type: 'bot', opponent_id: 'npc_1' })).status).toBe(400)
  })
})

describe('POST /api/pvp/match/complete for the Crossroads', () => {
  const fought = (won: boolean, go: Record<string, unknown> | null = goRow({}, { match: 'm1' })) => {
    state.go = go
    state.match = {
      id: 'm1', status: 'in_progress', opponentType: 'pvp', matchType: 'deed', isRevenge: false,
      player1Id: 'hero', player2Id: 'rival', opponentSnapshot: null, dungeonRunId: null,
      interactiveActives: { dice: { finished: true, winner: won ? 'p' : 'o' } },
      interactiveChoices: [{
        idx: 0, player_atk: 'head', player_def: 'chest', opp_atk: 'legs', opp_def: 'chest',
        player_strike: { attackerId: 'hero', defenderId: 'rival', damage: 400, isCrit: false },
        opp_strike: { attackerId: 'rival', defenderId: 'hero', damage: 200, isCrit: false },
        attacker_hp_after: won ? 900 : 0, defender_hp_after: won ? 0 : 700,
      }],
    }
    return post(complete, { match_id: 'm1' })
  }

  it('a win pays what the place pays, and closes it for the day', async () => {
    const pay = deedPay(crossroads, 30)
    const response = await fought(true)
    const body = await response.json()
    expect(response.status).toBe(200)
    expect(body).toMatchObject({
      source: 'deed', match_kind: 'deed', loot: [], durability_changes: [],
      result: {
        is_win: true, winner_id: 'hero', gold_reward: pay.gold, xp_reward: pay.xp,
        rating_change: 0, rating_before: 1200, rating_after: 1200, first_win_bonus: false, leveled_up: false,
      },
      rewards: pay,
      enemy: { id: 'rival', character_name: 'Mora' },
    })
    expect(grant).toHaveBeenCalledWith(tx, {
      userId: 'me', characterId: 'hero',
      reason: 'world_deed',
      rewards: [{ type: 'gold', quantity: pay.gold }, { type: 'xp', quantity: pay.xp }],
    })
    expect(tx.minigameSession.update.mock.calls[0][0]).toMatchObject({
      where: { id: 'go' }, data: { status: 'claimed', claimedGold: pay.gold },
    })
    expect(tx.pvpMatch.updateMany.mock.calls[0][0]).toMatchObject({
      where: { id: 'm1', status: 'in_progress' },
      data: { status: 'completed', winnerId: 'hero', loserId: 'rival', goldReward: pay.gold, xpReward: pay.xp },
    })
  })

  it('moves nothing of the arena and costs no health: the hero walks away as he came', async () => {
    const body = await (await fought(true)).json()
    // No rating, record, streak, HP or wear is written for either side.
    expect(prismaMock.character.update).not.toHaveBeenCalled()
    expect(tx.character.update).not.toHaveBeenCalled()
    expect(body.post_combat_hp.player).toBe(10)
    expect(body.player.current_hp).toBe(10)
  })

  it('a loss pays nothing and ends the go', async () => {
    const body = await (await fought(false)).json()
    expect(body.result).toMatchObject({ is_win: false, winner_id: 'rival', gold_reward: 0, xp_reward: 0, rating_change: 0 })
    expect(grant).not.toHaveBeenCalled()
    expect(tx.minigameSession.update.mock.calls[0][0].data.status).toBe('lost')
    expect(tx.pvpMatch.updateMany.mock.calls[0][0].data).toMatchObject({ winnerId: 'rival', loserId: 'hero', goldReward: 0 })
  })

  it('pays once a day: a second win at the place is for nothing', async () => {
    tx.milestoneClaim = markTable([{ userId: 'me', milestoneLevel: deedPaidMark(worldDeed('cross')!.mark), claimedAt: new Date() }])
    const body = await (await fought(true)).json()
    expect(body.result).toMatchObject({ is_win: true, gold_reward: 0, xp_reward: 0 })
    expect(grant).not.toHaveBeenCalled()
    expect(tx.minigameSession.update.mock.calls[0][0].data.status).toBe('played')
  })

  it('pays nothing for a go opened for nothing, or while the flag is shut', async () => {
    const free = goRow({}, { match: 'm1', pays: false, stamina: 0 })
    expect((await (await fought(true, free)).json()).result.gold_reward).toBe(0)
    open.mockResolvedValue(false)
    expect((await (await fought(true)).json()).result.gold_reward).toBe(0)
    expect(grant).not.toHaveBeenCalled()
  })

  it('pays nothing when the go was closed meanwhile, and still ends the fight', async () => {
    const body = await (await fought(true, goRow({ status: 'expired' }, { match: 'm1' }))).json()
    expect(body.result).toMatchObject({ is_win: true, gold_reward: 0 })
    expect(tx.minigameSession.update).not.toHaveBeenCalled()
    expect(tx.pvpMatch.updateMany).toHaveBeenCalled()
    // A fight with no go at all (it cannot be opened so, but the row could be gone) ends the same way.
    expect((await (await fought(true, null)).json()).result.gold_reward).toBe(0)
  })

  it('answers 409 when the fight was settled a moment ago', async () => {
    state.closes = 0
    expect((await fought(true)).status).toBe(409)
  })

  it('tells of a level gained', async () => {
    grant.mockResolvedValue({ levelUpResult: { leveledUp: true, newLevel: 31, statPointsAwarded: 3, passivePointsAwarded: 1 } })
    expect((await (await fought(true)).json()).result).toMatchObject({
      leveled_up: true, new_level: 31, stat_points_awarded: 3, passive_points_awarded: 1,
    })
  })
})

describe('Your Outline: a fight against the hero\'s own copy', () => {
  const outline = worldDeed('shadow')!
  const go = (over = {}) => goRow({}, { deed: 'shadow', stamina: 0, rival: OUTLINE_ID, ...over })

  it('opens with his go and is no fight with oneself, and only with a go', async () => {
    state.go = go()
    const body = { character_id: 'hero', opponent_id: OUTLINE_ID, opponent_type: 'pvp', deed_session_id: 'go' }
    expect((await (await post(start, body)).json()).detail).toBe('PAST_THE_GATES')
    expect(loadCombatCharacter).toHaveBeenCalledWith('hero')
    expect(loadCombatCharacter).not.toHaveBeenCalledWith(OUTLINE_ID)
    state.go = goRow()
    expect((await post(start, body)).status).toBe(400)
  })

  const fought = (won: boolean) => {
    state.go = go({ match: 'm2' })
    state.match = {
      id: 'm2', status: 'in_progress', opponentType: 'pvp', matchType: 'deed', isRevenge: false,
      player1Id: 'hero', player2Id: null, opponentSnapshot: { kind: 'outline', id: OUTLINE_ID }, dungeonRunId: null,
      interactiveActives: { dice: { finished: true, winner: won ? 'p' : 'o' } },
      interactiveChoices: [{
        idx: 0, player_atk: 'head', player_def: 'chest', opp_atk: 'legs', opp_def: 'chest',
        player_strike: { attackerId: 'hero', defenderId: OUTLINE_ID, damage: 400, isCrit: false },
        opp_strike: { attackerId: OUTLINE_ID, defenderId: 'hero', damage: 200, isCrit: false },
        attacker_hp_after: won ? 900 : 0, defender_hp_after: won ? 0 : 700,
      }],
    }
    return post(complete, { match_id: 'm2' })
  }

  it('a win pays, and the row names no hero who is not there', async () => {
    const pay = deedPay(outline, 30)
    const response = await fought(true)
    expect(response.status).toBe(200)
    expect(await response.json()).toMatchObject({
      source: 'deed', result: { is_win: true, winner_id: 'hero', gold_reward: pay.gold, xp_reward: pay.xp },
      enemy: { id: OUTLINE_ID, character_name: 'Your Outline', class: 'warrior', level: 30, max_hp: 1500 },
    })
    expect(tx.pvpMatch.updateMany.mock.calls[0][0].data).toMatchObject({ winnerId: 'hero', loserId: null })
  })

  it('a loss is lost: the outline is told apart from the hero', async () => {
    const body = await (await fought(false)).json()
    expect(body.result).toMatchObject({ is_win: false, winner_id: OUTLINE_ID, gold_reward: 0 })
    expect(grant).not.toHaveBeenCalled()
    expect(tx.pvpMatch.updateMany.mock.calls[0][0].data).toMatchObject({ winnerId: null, loserId: 'hero' })
  })
})
