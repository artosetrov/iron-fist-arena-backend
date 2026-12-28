/** The quest that opens the Descent, at the routes (lib/game/face-door.ts). */
import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

const { state, prismaMock, tx } = vi.hoisted(() => {
  const state = { level: 4, owner: 'me', stamina: 0, quest: null as unknown, marks: new Set<number>() }
  const tx = {
    $queryRawUnsafe: vi.fn(async () => [{
      id: 'hero', user_id: state.owner, level: state.level, cha: 5,
      current_stamina: state.stamina, max_stamina: 100, last_stamina_update: new Date(),
    }]),
    minigameSession: {
      findUnique: vi.fn(async () => (state.quest ? { secretData: state.quest } : null)),
      upsert: vi.fn(async (a: { update: { secretData: unknown } }) => { state.quest = a.update.secretData }),
    },
    milestoneClaim: {
      createMany: vi.fn(async (a: { data: Array<{ milestoneLevel: number }> }) => {
        const m = a.data[0].milestoneLevel
        if (state.marks.has(m)) return { count: 0 }
        state.marks.add(m)
        return { count: 1 }
      }),
      findMany: vi.fn(async () => [...state.marks].map((milestoneLevel) => ({ milestoneLevel }))),
    },
    user: { update: vi.fn(async () => ({ gold: 777 })), findUnique: vi.fn(async () => ({})) },
    character: { update: vi.fn(async () => ({})) },
    dungeonRun: { findFirst: vi.fn(async () => null), create: vi.fn(async () => ({ id: 'run' })), delete: vi.fn() },
  }
  const prismaMock = {
    ...tx,
    character: {
      findFirst: vi.fn(async () => (state.owner === 'me' ? { id: 'hero', level: state.level } : null)),
      findUnique: vi.fn(async () => ({
        id: 'hero', userId: state.owner, characterName: 'V', class: 'warrior', level: state.level, maxHp: 300, currentHp: 300,
        currentStamina: 0, maxStamina: 100, lastStaminaUpdate: new Date(), pvpWins: 0, pvpLosses: 0, freePvpToday: 0, freePvpDate: null, user: {},
      })),
    },
    $transaction: vi.fn(async (run: (t: unknown) => unknown) => run(tx)),
  }
  return { state, prismaMock, tx }
})

vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))
vi.mock('@/lib/auth', () => ({ getAuthUser: vi.fn(async () => ({ id: 'me' })) }))
vi.mock('@/lib/rate-limit', () => ({ rateLimit: vi.fn(async () => true) }))
vi.mock('@/lib/game/guest-bind', () => ({ refuseWalledGuest: vi.fn(async () => null) }))
vi.mock('@/lib/game/feature-flags', () => ({ isKillSwitchOn: vi.fn(async () => true), isFeatureOpen: vi.fn(async () => true) }))
vi.mock('@/lib/game/pvp-forfeit', () => ({ forfeitAbandonedMatches: vi.fn() }))
vi.mock('@/lib/game/config', () => ({
  getGameConfigs: vi.fn(async (d: Record<string, unknown>) => d),
  getGameConfig: vi.fn(async (_k: string, d: unknown) => d),
}))
// Reaching the fighters' stats means every gate has let the hero by.
vi.mock('@/lib/game/combat-loader', () => ({
  loadCombatCharacter: vi.fn(async () => { throw new Error('PAST_THE_GATES') }),
  invalidateSkillCache: vi.fn(), invalidatePassiveCache: vi.fn(),
}))

import { GET, POST } from '@/app/api/quests/face-door/route'
import { POST as descend } from '@/app/api/dungeon-rush/v2/start/route'
import { POST as fight } from '@/app/api/pvp/match/start/route'

const post = async (route: (req: never) => Promise<Response>, body: object) => {
  const res = await route(makeNextRequest('http://t/api', { method: 'POST', body: JSON.stringify({ character_id: 'hero', ...body }) }) as never)
  return { status: res.status, body: await res.json() }
}
const at = (step: string, freeDescent = false) => { state.quest = { step, freeDescent } }

beforeEach(() => {
  vi.clearAllMocks()
  Object.assign(state, { level: 4, owner: 'me', stamina: 0, quest: null, marks: new Set<number>() })
})

describe('/api/quests/face-door', () => {
  it('tells where the hero stands', async () => {
    const res = await GET(makeNextRequest('http://t/api?character_id=hero') as never)
    expect((await res.json()).quest).toMatchObject({ stage: 'offered', shards: [false, false], purses: [false, false], boss: { id: 'the_knot' } })
  })

  it('takes the quest from level 4, and is for the hero\'s owner only', async () => {
    expect((await post(POST, { action: 'take' })).body.quest.stage).toBe('taken')
    state.quest = null
    state.level = 3
    expect((await post(POST, { action: 'take' })).status).toBe(409)
    Object.assign(state, { level: 4, owner: 'somebody' })
    expect((await post(POST, { action: 'take' })).status).toBe(404)
  })

  it('cannot be told that the Knot is dead', async () => {
    at('taken')
    for (const action of ['shard', 'open']) expect((await post(POST, { action })).body.code).toBe('NOT_YET')
    for (const action of ['knot_slain', 'slay', 'toString', 5]) expect((await post(POST, { action })).status).toBe(400)
    expect(state.quest).toEqual({ step: 'taken', freeDescent: false })
  })

  it('pays a purse once and answers the second try with nothing', async () => {
    at('knot_slain')
    const first = await post(POST, { action: 'purse', place: 0 })
    expect(first.body).toMatchObject({ gold: 777, quest: { purses: [true, false] } })
    expect(first.body.paid).toBeGreaterThan(0)
    expect((await post(POST, { action: 'purse', place: 0 })).body.paid).toBe(0)
    expect(tx.user.update).toHaveBeenCalledTimes(1)
    for (const place of [-1, 2, 0.5, '0', undefined]) expect((await post(POST, { action: 'purse', place })).status).toBe(400)
  })
})

describe('the Descent behind the door', () => {
  it('is shut till the jaw is in, for an app that shows the door', async () => {
    at('jaw_whole')
    const r = await post(descend, { door: true })
    expect(r).toMatchObject({ status: 409, body: { code: 'DOOR_SHUT' } })
    expect(tx.dungeonRun.create).not.toHaveBeenCalled()
  })

  it('is free the first time, even with no stamina, and has its price after', async () => {
    at('open', true)
    expect(await post(descend, { door: true })).toMatchObject({ status: 201, body: { stamina_cost: 0, current_stamina: 0 } })
    expect(await post(descend, { door: true })).toMatchObject({ status: 400, body: { code: 'NO_STAMINA' } })
  })

  it('stands open for an older app', async () => {
    state.stamina = 30
    expect(await post(descend, {})).toMatchObject({ status: 201, body: { stamina_cost: 30 } })
  })
})

describe('the fight with the Knot', () => {
  const knot = () => post(fight, { opponent_id: 'the_knot', opponent_type: 'quest_boss' })
  it('needs the quest, costs no stamina, and is over once the Knot is dead', async () => {
    expect((await knot()).status).toBe(409)
    at('taken')
    expect((await knot()).body.detail).toBe('PAST_THE_GATES')
    at('knot_slain')
    expect((await knot()).status).toBe(409)
  })
})
