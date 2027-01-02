/**
 * A live duel through its routes (/api/pvp/live/*): the call, the chair, hidden
 * changes, FIGHT from both sides, the clock, leaving, and how it is read at the
 * end. The rules themselves are pinned in tests/lib/live-duel.test.ts.
 */
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

const { db, prismaMock, auth, forfeit, flag } = vi.hoisted(() => {
  const db: {
    match: Record<string, unknown> | null
    heroes: Record<string, Record<string, unknown>>
    challenges: Array<Record<string, unknown>>
    letter: Record<string, unknown> | null
    gear: Record<string, Array<Record<string, unknown>>>
    conflicts: number
    writes: number
  } = { match: null, heroes: {}, challenges: [], letter: null, gear: {}, conflicts: 0, writes: 0 }
  const owners: Record<string, string> = { hero: 'u1', rival: 'u2' }
  const withSeats = (match: Record<string, unknown>) => ({
    ...structuredClone(match),
    player1: { ...db.heroes.hero, userId: owners.hero },
    player2: { ...db.heroes.rival, userId: owners.rival },
  })
  const prismaMock = {
    pvpMatch: {
      findUnique: vi.fn(async () => (db.match ? withSeats(db.match) : null)),
      findFirst: vi.fn(async () => (db.match ? withSeats(db.match) : null)),
      findMany: vi.fn(async () => (db.match && db.match.status === 'in_progress' ? [withSeats(db.match)] : [])),
      update: vi.fn(async (args: { where: { updatedAt: Date; status: string }; data: Record<string, unknown> }) => {
        const row = db.match as Record<string, unknown>
        const stale = (row.updatedAt as Date).getTime() !== args.where.updatedAt.getTime()
        if (db.conflicts > 0 || stale || row.status !== args.where.status) {
          db.conflicts = Math.max(0, db.conflicts - 1)
          throw Object.assign(new Error('gone'), { code: 'P2025' })
        }
        Object.assign(row, structuredClone(args.data), { updatedAt: new Date((row.updatedAt as Date).getTime() + 1) })
        db.writes += 1
        return { id: row.id }
      }),
    },
    character: {
      findUnique: vi.fn(async (args: { where: { id: string } }) => db.heroes[args.where.id] ?? null),
      findFirst: vi.fn(async () => ({ userId: 'u1' })),
      findMany: vi.fn(async () => Object.values(db.heroes)),
      update: vi.fn(async () => ({})),
    },
    challenge: {
      findMany: vi.fn(async () => db.challenges.filter((c) => c.challenger)),
      findUnique: vi.fn(async (args: { where: { id: string } }) => db.challenges.find((c) => c.id === args.where.id) ?? null),
    },
    mailMessage: { findFirst: vi.fn(async () => db.letter) },
    equipmentInventory: { findMany: vi.fn(async (args: { where: { characterId: string } }) => db.gear[args.where.characterId] ?? []) },
  }
  /** The players live duels are open for (the `live_duel` flag, live-flag.ts). */
  const flag = { open: new Set<string>(['u1', 'u2', 'u3']) }
  return { db, prismaMock, auth: { user: 'u1' }, forfeit: vi.fn(), flag }
})

vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))
vi.mock('@/lib/auth', () => ({ getAuthUser: vi.fn(async () => ({ id: auth.user })) }))
vi.mock('@/lib/rate-limit', () => ({ rateLimit: vi.fn(async () => true) }))
vi.mock('@/lib/game/pvp-forfeit', () => ({ forfeitMatchNow: forfeit }))
vi.mock('@/lib/game/feature-flags', () => ({
  isFeatureOpen: vi.fn(async (key: string, userId: string) => key === 'live_duel' && flag.open.has(userId)),
}))

import { POST as presence } from '@/app/api/pvp/live/presence/route'
import { POST as join } from '@/app/api/pvp/live/join/route'
import { POST as decline } from '@/app/api/pvp/live/decline/route'
import { POST as solo } from '@/app/api/pvp/live/solo/route'
import { GET as tableState } from '@/app/api/pvp/live/state/route'
import { POST as act } from '@/app/api/pvp/live/act/route'
import { POST as lock } from '@/app/api/pvp/live/lock/route'
import { GET as roundState } from '@/app/api/pvp/live/round/route'
import { POST as leave } from '@/app/api/pvp/live/leave/route'
import { POST as ready } from '@/app/api/pvp/live/ready/route'
import { POST as forfeitRoute } from '@/app/api/pvp/match/forfeit/route'
import { POST as result } from '@/app/api/pvp/live/result/route'
import { POST as resolveAlone } from '@/app/api/pvp/dice/resolve/route'
import { createDiceState, rollRound, type DiceState } from '@/lib/game/dice'
import { createSeededRng } from '@/lib/game/combat'
import { deriveCombatSeed } from '@/lib/game/combat-seed'
import {
  FIRST_ROUND_MS, JOIN_MS, openLive, PRESENCE_EVERY_MS, PRESENCE_SHUT_EVERY_MS, READY_MS, ROUND_MS, SHORT_ROUND_MS,
} from '@/lib/game/live-duel'
import { flushAfterResponse } from '@/lib/after-response'

const MATCH = 'live-match'
/** What an app that has the hall sends to sit down. */
const SIT = { match_id: MATCH, hall: true }
const T0 = new Date('2026-12-29T12:00:00Z').getTime()

const as = (user: 'u1' | 'u2' | 'u3') => { auth.user = user }
const post = async (route: (req: never) => Promise<Response>, body: unknown) => {
  const response = await route(makeNextRequest('http://t/api', { method: 'POST', body: JSON.stringify(body) }) as never)
  return { status: response.status, body: await response.json() }
}
const get = async (route: (req: never) => Promise<Response>, query: Record<string, string | number>) => {
  const url = `http://t/api?${new URLSearchParams(Object.entries(query).map(([k, v]) => [k, String(v)]))}`
  const response = await route(makeNextRequest(url) as never)
  return { status: response.status, body: await response.json() }
}
const dice = (): DiceState => ((db.match as Record<string, unknown>).interactiveActives as { dice: DiceState }).dice

/** The rival sits down and both say Ready at once: the fight is on, the owner is the caller again. */
async function sitDown() {
  as('u2')
  expect((await post(join, SIT)).status).toBe(200)
  expect((await post(ready, { match_id: MATCH })).body).toMatchObject({ ready: true, live: { ready: true, rival_ready: false } })
  as('u1')
  expect((await post(ready, { match_id: MATCH })).body).toMatchObject({ ready: true, live: { ready_ms: null, round_ms: FIRST_ROUND_MS } })
}

function openTable(matchType = 'friendly', hall = true) {
  const state = createDiceState(
    { id: 'hero', name: 'Varga', maxHp: 900, hit: 100, agi: 30 },
    { id: 'rival', name: 'Mora', maxHp: 900, hit: 100, agi: 30 },
  )
  rollRound(state, createSeededRng(deriveCombatSeed(MATCH, 1, 'roll')))
  openLive(state, T0, hall)
  db.match = {
    id: MATCH, player1Id: 'hero', player2Id: 'rival', status: 'in_progress', matchType, isRevenge: false,
    playedAt: new Date(T0), updatedAt: new Date(T0), interactiveTimeoutAt: new Date(T0 + 20 * 60_000),
    interactiveChoices: [], interactiveActives: { dice: state },
    winnerId: null, loserId: null, combatLog: [], turnsTaken: 0, goldReward: 0, xpReward: 0,
    player1RatingBefore: 1200, player1RatingAfter: 1200, player2RatingBefore: 1500, player2RatingAfter: 1500,
  }
}

beforeEach(() => {
  vi.clearAllMocks()
  vi.useFakeTimers()
  vi.setSystemTime(T0 + 1_000)
  db.conflicts = 0
  db.writes = 0
  db.challenges = []
  db.letter = null
  flag.open = new Set(['u1', 'u2', 'u3'])
  db.gear = {}
  db.heroes = {
    hero: {
      id: 'hero', userId: 'u1', characterName: 'Varga', class: 'warrior', origin: 'human', gender: 'male', level: 12, avatar: 'human-warrior-1',
      portraitFrame: null, heroHall: null, diceNest: null, currentHp: 700, pvpRating: 1200, lastActiveAt: new Date(T0),
    },
    rival: {
      id: 'rival', userId: 'u2', characterName: 'Mora', class: 'rogue', origin: 'orc', gender: 'female', level: 9, avatar: 'orc-rogue-1',
      portraitFrame: null, heroHall: null, diceNest: null, currentHp: 650, pvpRating: 1500, lastActiveAt: new Date(T0),
    },
  }
  openTable()
  as('u1')
})

afterEach(async () => {
  await flushAfterResponse()
  vi.useRealTimers()
})

describe('the call', () => {
  it('rings for the one whose chair is kept, until he sits down', async () => {
    as('u2')
    const ringing = await post(presence, { character_id: 'rival' })
    expect(ringing.status).toBe(200)
    expect(ringing.body.every_ms).toBeGreaterThanOrEqual(3_000)
    expect(ringing.body.calls).toEqual([expect.objectContaining({
      id: MATCH, type: 'table', kind: 'friendly', match_id: MATCH,
      from: expect.objectContaining({ id: 'hero', character_name: 'Varga', class: 'warrior', level: 12 }),
      ms_left: JOIN_MS - 1_000,
    })])

    expect((await post(join, SIT)).status).toBe(200)
    expect((await post(presence, { character_id: 'rival' })).body.calls).toEqual([])
  })

  it('rings for a fresh challenge while its sender is still in the game', async () => {
    db.match = null
    db.challenges = [{
      id: 'c1', status: 'pending', createdAt: new Date(T0 - 5_000), expiresAt: new Date(T0 + 3_600_000),
      challenger: { ...db.heroes.hero }, challengerId: 'hero', matchId: null, defender: { lastActiveAt: new Date(T0) },
    }]
    as('u2')
    const here = await post(presence, { character_id: 'rival' })
    expect(here.body.calls).toEqual([expect.objectContaining({
      id: 'c1', type: 'challenge', kind: 'challenge', challenge_id: 'c1', from: expect.objectContaining({ id: 'hero' }),
    })])
    // The sender has left the game: the challenge is a letter now, not a call.
    ;(db.challenges[0].challenger as Record<string, unknown>).lastActiveAt = new Date(T0 - 60_000)
    expect((await post(presence, { character_id: 'rival' })).body.calls).toEqual([])
  })

  it('tells the sender what became of the challenge he waits on', async () => {
    db.match = null
    db.challenges = [{ id: 'c1', challengerId: 'hero', status: 'accepted', matchId: MATCH, defender: { lastActiveAt: new Date(T0) } }]
    const mine = await post(presence, { character_id: 'hero', watch_challenge: 'c1' })
    expect(mine.body.watch).toEqual({ status: 'accepted', match_id: MATCH, rival_online: true })
    // Somebody else's challenge is nobody's business.
    as('u2')
    expect((await post(presence, { character_id: 'rival', watch_challenge: 'c1' })).body.watch).toBeNull()
  })

  it('rings for nobody while live duels are shut for him: nothing is read, and the app is told to ask rarely', async () => {
    flag.open = new Set(['u1'])
    as('u2')
    const shut = await post(presence, { character_id: 'rival' })
    expect(shut.status).toBe(200)
    expect(shut.body).toEqual({ calls: [], watch: null, every_ms: PRESENCE_SHUT_EVERY_MS })
    expect(PRESENCE_SHUT_EVERY_MS).toBeGreaterThan(PRESENCE_EVERY_MS)
    await flushAfterResponse()
    expect(prismaMock.character.findUnique).not.toHaveBeenCalled()
    expect(prismaMock.pvpMatch.findMany).not.toHaveBeenCalled()
    expect(prismaMock.character.update).not.toHaveBeenCalled()
    // Open for him: the same call rings, at the usual beat.
    flag.open = new Set(['u1', 'u2'])
    const open = await post(presence, { character_id: 'rival' })
    expect(open.body.calls).toHaveLength(1)
    expect(open.body.every_ms).toBe(PRESENCE_EVERY_MS)
  })

  it('does not ring for a challenge whose sender live duels are shut for: he gets his answer by letter', async () => {
    db.match = null
    db.challenges = [{
      id: 'c1', status: 'pending', createdAt: new Date(T0 - 5_000), expiresAt: new Date(T0 + 3_600_000),
      challenger: { ...db.heroes.hero }, challengerId: 'hero', matchId: null, defender: { lastActiveAt: new Date(T0) },
    }]
    flag.open = new Set(['u2'])
    as('u2')
    expect((await post(presence, { character_id: 'rival' })).body.calls).toEqual([])
    flag.open = new Set(['u1', 'u2'])
    expect((await post(presence, { character_id: 'rival' })).body.calls).toHaveLength(1)
  })

  it('marks the hero online, and not on every call', async () => {
    db.heroes.hero.lastActiveAt = new Date(T0 - 60_000)
    await post(presence, { character_id: 'hero' })
    await flushAfterResponse()
    expect(prismaMock.character.update).toHaveBeenCalledTimes(1)
    db.heroes.hero.lastActiveAt = new Date(T0)
    await post(presence, { character_id: 'hero' })
    await flushAfterResponse()
    expect(prismaMock.character.update).toHaveBeenCalledTimes(1)
  })

  it("is nobody else's to answer", async () => {
    as('u3')
    expect((await post(presence, { character_id: 'hero' })).status).toBe(403)
    expect((await post(join, SIT)).status).toBe(403)
    expect((await get(tableState, { match_id: MATCH })).status).toBe(403)
    expect((await post(lock, { match_id: MATCH, round: 1 })).status).toBe(403)
  })
})

describe('the chair', () => {
  it('seats the rival and shows each fighter the table from his own side', async () => {
    as('u1')
    expect((await post(join, SIT)).status).toBe(409)
    as('u2')
    const seated = await post(join, SIT)
    expect(seated.body).toMatchObject({
      match_id: MATCH, match_kind: 'friendly',
      attacker: { id: 'rival', character_name: 'Mora' },
      defender: { id: 'hero', character_name: 'Varga' },
      // Both stand in the hall: nothing is timed but the time to say Ready.
      live: { seat: 'o', joined: true, shadow: null, gone: null, round_ms: null, ready_ms: READY_MS, ready: false, over: null },
    })
    expect(seated.body.dice.p.id).toBe('rival')
    as('u1')
    const mine = await get(tableState, { match_id: MATCH })
    expect(mine.body).toMatchObject({ attacker: { id: 'hero' }, defender: { id: 'rival' }, live: { seat: 'p', joined: true } })
    expect(mine.body.dice.roll.p).toEqual({ a: seated.body.dice.roll.o.a, d: seated.body.dice.roll.o.d })
  })

  it('shows the one who sits down what both of them strike and guard with', async () => {
    const worn = (itemType: string, itemName: string, rarity = 'common') => ({
      equippedSlot: itemType, upgradeLevel: 0,
      item: { itemType, itemName, rarity, itemLevel: 1, imageKey: `key-${itemName}`, imageUrl: null },
    })
    db.gear = {
      hero: [worn('weapon', 'Steel Longsword', 'uncommon'), worn('helmet', 'Iron Helm')],
      rival: [worn('weapon', 'Shiv'), worn('weapon', 'Nightreapers', 'legendary')],
    }
    as('u2')
    const { attacker, defender } = (await post(join, SIT)).body
    expect(attacker).toMatchObject({ id: 'rival', gender: 'female', worn: { weapon: { name: 'Nightreapers', rarity: 'legendary' }, head: null } })
    expect(defender).toMatchObject({
      id: 'hero', gender: 'male',
      worn: { weapon: { name: 'Steel Longsword' }, head: { name: 'Iron Helm', image_key: 'key-Iron Helm' }, chest: null, legs: null },
    })
  })

  it('reads no gear for the owner who waits: he asks every second and has it already', async () => {
    as('u1')
    const { attacker } = (await get(tableState, { match_id: MATCH })).body
    expect(prismaMock.equipmentInventory.findMany).not.toHaveBeenCalled()
    expect(attacker).not.toHaveProperty('worn')
    expect(attacker.gender).toBe('male')
  })

  it('goes to his shadow when he says no, and the owner fights at once', async () => {
    as('u2')
    expect((await post(decline, { match_id: MATCH })).body).toEqual({ declined: true })
    expect((await post(join, SIT)).body.code).toBe('LIVE_GONE')
    as('u1')
    expect((await get(tableState, { match_id: MATCH })).body.live).toMatchObject({ shadow: 'declined', join_ms: null })
    const fought = await post(lock, { match_id: MATCH, round: 1 })
    expect(fought.body).toMatchObject({ resolved: true, round: 1, resync: false })
    expect(dice().round).toBe(2)
  })

  it('goes to his shadow when the owner stops waiting, or when nobody comes', async () => {
    expect((await post(solo, { match_id: MATCH })).body.live).toMatchObject({ shadow: 'absent' })
    openTable()
    vi.setSystemTime(T0 + JOIN_MS + 1)
    expect((await get(tableState, { match_id: MATCH })).body.live).toMatchObject({ shadow: 'absent', joined: false })
    expect(dice().live?.shadow).toBe('absent')
    as('u2')
    expect((await post(join, SIT)).status).toBe(409)
  })
})

describe('the hall', () => {
  it('is skipped for an app that does not know it: the fight begins as he sits down', async () => {
    as('u2')
    const seated = await post(join, { match_id: MATCH })
    expect(seated.body.live).toMatchObject({ joined: true, ready_ms: null, round_ms: FIRST_ROUND_MS })
    expect((await post(lock, { match_id: MATCH, round: 1 })).body).toMatchObject({ resolved: false })
    // The same when it is the owner's app that is the older one.
    openTable('friendly', false)
    expect((await post(join, SIT)).body.live).toMatchObject({ joined: true, ready_ms: null, round_ms: FIRST_ROUND_MS })
    expect((await post(ready, { match_id: MATCH })).body).toMatchObject({ ready: true, live: { ready_ms: null } })
  })

  it('cannot be answered before the rival has sat down', async () => {
    const early = await post(ready, { match_id: MATCH })
    expect(early.status).toBe(409)
    expect(early.body).toMatchObject({ code: 'LIVE_EARLY', live: { joined: false } })
    as('u3')
    expect((await post(ready, { match_id: MATCH })).status).toBe(403)
  })

  it('begins the fight when both have said Ready, and writes nothing for a word said twice', async () => {
    as('u2')
    await post(join, SIT)
    as('u1')
    const mine = await post(ready, { match_id: MATCH })
    expect(mine.body).toMatchObject({ ready: true, live: { ready: true, rival_ready: false, ready_ms: READY_MS, round_ms: null } })
    const writes = db.writes
    expect((await post(ready, { match_id: MATCH })).body).toMatchObject({ ready: true, live: { ready: true } })
    expect(db.writes).toBe(writes)
    // Nobody throws in the hall.
    expect((await post(lock, { match_id: MATCH, round: 1 })).body).toMatchObject({ error: 'not_ready' })
    as('u2')
    expect((await get(tableState, { match_id: MATCH })).body.live).toMatchObject({ ready: false, rival_ready: true })
    vi.setSystemTime(T0 + 6_000)
    expect((await post(ready, { match_id: MATCH })).body).toMatchObject({ ready: true, live: { ready_ms: null, round_ms: FIRST_ROUND_MS } })
    expect(dice().live).toMatchObject({ readyBy: null, deadline: T0 + 6_000 + FIRST_ROUND_MS })
    expect((await post(lock, { match_id: MATCH, round: 1 })).body).toMatchObject({ resolved: false })
  })

  it("counts a challenge's sender as Ready when an app without his button sits him down", async () => {
    // The apps up to 1.0.7 (22): he waited for the answer in the hall and had no Ready button in it.
    openTable('challenge')
    as('u2')
    const seated = await post(join, SIT)
    expect(seated.body.live).toMatchObject({ joined: true, ready: true, rival_ready: false, ready_ms: READY_MS })
    as('u1')
    expect((await get(tableState, { match_id: MATCH })).body.live).toMatchObject({ ready: false, rival_ready: true })
    // The owner's word alone begins the fight.
    vi.setSystemTime(T0 + 9_000)
    expect((await post(ready, { match_id: MATCH })).body).toMatchObject({ ready: true, live: { ready_ms: null, round_ms: FIRST_ROUND_MS } })
    expect(dice().live).toMatchObject({ readyBy: null, shadow: null, ownerShadow: null, deadline: T0 + 9_000 + FIRST_ROUND_MS })
    as('u2')
    expect((await get(tableState, { match_id: MATCH })).body.live).toMatchObject({ gone: null, shadow: null, ready_ms: null })
    expect((await post(lock, { match_id: MATCH, round: 1 })).body).toMatchObject({ resolved: false })
  })

  it('is never taken for the silence his app left him in: the owner who keeps silent is', async () => {
    openTable('challenge')
    as('u2')
    await post(join, SIT)
    vi.setSystemTime(T0 + 1_000 + READY_MS + 1)
    expect((await get(tableState, { match_id: MATCH })).body.live).toMatchObject({ gone: null, shadow: 'unready', ready_ms: null })
    expect(dice().live).toMatchObject({ shadow: null, ownerShadow: 'unready' })
    expect(forfeit).not.toHaveBeenCalled()
  })

  it("asks a challenge's sender for his word when his app has the button", async () => {
    openTable('challenge')
    as('u2')
    const seated = await post(join, { ...SIT, says_ready: true })
    expect(seated.body.live).toMatchObject({ joined: true, ready: false, rival_ready: false, ready_ms: READY_MS })
    as('u1')
    await post(ready, { match_id: MATCH })
    as('u2')
    expect((await post(ready, { match_id: MATCH })).body).toMatchObject({ ready: true, live: { ready_ms: null, round_ms: FIRST_ROUND_MS } })
  })

  it("asks a friend who followed a link for his word, whatever his app: he always had the button", async () => {
    as('u2')
    expect((await post(join, SIT)).body.live).toMatchObject({ joined: true, ready: false, ready_ms: READY_MS })
  })

  it("seats the shadow of a rival who kept silent: the owner is told, and fights it at once", async () => {
    as('u2')
    await post(join, SIT)
    as('u1')
    await post(ready, { match_id: MATCH })
    vi.setSystemTime(T0 + 1_000 + READY_MS + 1)
    expect((await get(tableState, { match_id: MATCH })).body.live).toMatchObject({ shadow: 'unready', gone: null, ready_ms: null })
    expect((await post(lock, { match_id: MATCH, round: 1 })).body).toMatchObject({ resolved: true, round: 1 })
    as('u2')
    const late = await post(ready, { match_id: MATCH })
    expect(late.status).toBe(409)
    expect(late.body).toMatchObject({ code: 'LIVE_GONE', live: { gone: 'unready' } })
    expect((await post(lock, { match_id: MATCH, round: 2 })).body.code).toBe('LIVE_GONE')
  })

  it("seats the shadow of an owner who kept silent: the rival fights it, and the table is not the owner's to throw away", async () => {
    as('u2')
    await post(join, SIT)
    await post(ready, { match_id: MATCH })
    vi.setSystemTime(T0 + 1_000 + READY_MS + 1)
    expect((await get(tableState, { match_id: MATCH })).body.live).toMatchObject({
      seat: 'o', shadow: 'unready', gone: null, ready_ms: null, round_ms: FIRST_ROUND_MS,
    })
    expect(dice().live).toMatchObject({ ownerShadow: 'unready', shadow: null })
    const fought = await post(lock, { match_id: MATCH, round: 1 })
    expect(fought.body).toMatchObject({ resolved: true, round: 1 })
    expect(dice().round).toBe(2)
    as('u1')
    expect((await get(tableState, { match_id: MATCH })).body.live).toMatchObject({ seat: 'p', gone: 'unready', shadow: null })
    expect((await post(lock, { match_id: MATCH, round: 2 })).body.code).toBe('LIVE_GONE')
    expect((await post(act, { match_id: MATCH, round: 2, action: { type: 'reroll', die: 'a' } })).body.code).toBe('LIVE_GONE')
    const left = await post(forfeitRoute, { match_id: MATCH })
    expect(left.status).toBe(409)
    expect(left.body.code).toBe('LIVE_GONE')
    expect(forfeit).not.toHaveBeenCalled()
  })

  it('is lost by the owner when nobody said Ready', async () => {
    forfeit.mockImplementation(async () => {
      Object.assign(db.match as object, { status: 'completed', winnerId: 'rival', loserId: 'hero' })
      return { ok: true, ratingBefore: 1200, ratingAfter: 1200 }
    })
    as('u2')
    await post(join, SIT)
    vi.setSystemTime(T0 + 1_000 + READY_MS + 1)
    const gone = await get(tableState, { match_id: MATCH })
    expect(forfeit).toHaveBeenCalledWith(prismaMock, MATCH, 'hero')
    expect(gone.body.live).toMatchObject({ over: 'walkout' })
  })

  it('still lets an owner who is at his table leave it', async () => {
    forfeit.mockImplementation(async () => ({ ok: true, ratingBefore: 1200, ratingAfter: 1185 }))
    await sitDown()
    const left = await post(forfeitRoute, { match_id: MATCH })
    expect(left.body).toMatchObject({ forfeited: true, rating_change: -15 })
  })
})

describe('a round', () => {
  beforeEach(sitDown)

  it('hides a change until both have said FIGHT, then tells each his own side of it', async () => {
    const rolled = dice().roll.p.d
    const changed = await post(act, { match_id: MATCH, round: 1, action: { type: 'reroll', die: 'd' } })
    expect(changed.status).toBe(200)
    expect(changed.body.dice.roll.p.d).toBe(changed.body.face)
    expect(changed.body.dice.acted).toEqual({ type: 'reroll', die: 'd' })

    as('u2')
    const theirs = await get(tableState, { match_id: MATCH })
    expect(theirs.body.dice.roll.o.d).toBe(rolled)
    expect(theirs.body.dice.acted).toBeNull()

    as('u1')
    expect((await post(lock, { match_id: MATCH, round: 1 })).body).toMatchObject({ resolved: false, live: { locked: true } })
    as('u2')
    expect((await get(roundState, { match_id: MATCH, round: 1 })).body).toMatchObject({
      resolved: false, live: { locked: false, rival_locked: true },
    })
    const fought = await post(lock, { match_id: MATCH, round: 1 })
    expect(fought.body).toMatchObject({ resolved: true, round: 1, match_finished: false, winner_id: null, resync: false })
    // The owner's reroll comes to light first, as the rival's change.
    expect(fought.body.events[0]).toMatchObject({ t: 'act', side: 'o', action: { type: 'reroll', die: 'd' }, face: changed.body.face })
    expect(fought.body.dice.round).toBe(2)

    as('u1')
    const mine = await get(roundState, { match_id: MATCH, round: 1 })
    expect(mine.body).toMatchObject({ resolved: true, round: 1, resync: false })
    expect(mine.body.events.some((e: { t: string }) => e.t === 'act')).toBe(false)
    expect(mine.body.dice.p.hp).toBe(fought.body.dice.o.hp)
    // One round, written once, in the record /pvp/match/complete reads.
    const row = db.match as { interactiveChoices: Array<{ idx: number }>; turnsTaken: number }
    expect(row.interactiveChoices.map((r) => r.idx)).toEqual([0])
    expect(row.turnsTaken).toBe(1)
  })

  it('answers a FIGHT repeated for a fought round with that round', async () => {
    await post(lock, { match_id: MATCH, round: 1 })
    as('u2')
    await post(lock, { match_id: MATCH, round: 1 })
    as('u1')
    const again = await post(lock, { match_id: MATCH, round: 1 })
    expect(again.body).toMatchObject({ resolved: true, round: 1, resync: false })
    expect(dice().round).toBe(2)
    expect(dice().live?.locked.p).toBe(false)
    // A round still ahead is refused with the table as it stands.
    const early = await post(lock, { match_id: MATCH, round: 3 })
    expect(early.status).toBe(409)
    expect(early.body.dice.round).toBe(2)
  })

  it('refuses a change the round has no room for, with the table as it stands', async () => {
    await post(act, { match_id: MATCH, round: 1, action: { type: 'reroll', die: 'a' } })
    const twice = await post(act, { match_id: MATCH, round: 1, action: { type: 'reroll', die: 'd' } })
    expect(twice.status).toBe(409)
    expect(twice.body).toMatchObject({ error: 'already_acted', dice: { round: 1 } })
    expect((await post(act, { match_id: MATCH, round: 2, action: { type: 'reroll', die: 'd' } })).body.error).toBe('Stale round')
    expect((await post(act, { match_id: MATCH, round: 1, action: { type: 'dance' } })).status).toBe(400)
  })

  it('reads the table again when the other fighter wrote first', async () => {
    db.conflicts = 1
    prismaMock.pvpMatch.update.mockClear()
    const fought = await post(lock, { match_id: MATCH, round: 1 })
    expect(fought.body).toMatchObject({ resolved: false })
    expect(dice().live?.locked.p).toBe(true)
    expect(prismaMock.pvpMatch.update).toHaveBeenCalledTimes(2)
  })

  it('does not write when a fighter only asks', async () => {
    const before = db.writes
    await get(roundState, { match_id: MATCH, round: 1 })
    await get(tableState, { match_id: MATCH })
    expect(db.writes).toBe(before)
  })

  it('cannot be fought past the rival through the routes of a duel fought alone', async () => {
    const alone = await post(resolveAlone, { match_id: MATCH, round: 1 })
    expect(alone.status).toBe(409)
    expect(alone.body.code).toBe('LIVE_MATCH')
    expect(dice().round).toBe(1)
  })
})

describe('the clock and leaving', () => {
  beforeEach(sitDown)

  it('fights a round whose time is up for whoever asks next', async () => {
    await post(lock, { match_id: MATCH, round: 1 })
    vi.setSystemTime(T0 + 1_000 + FIRST_ROUND_MS + 1)
    const late = await get(roundState, { match_id: MATCH, round: 1 })
    expect(late.body).toMatchObject({ resolved: true, round: 1, live: { shadow: null, round_ms: SHORT_ROUND_MS } })
    expect(dice().live?.missed).toEqual({ p: 0, o: 1 })
  })

  it("lets the rival's shadow sit down after two rounds he let run out", async () => {
    await post(lock, { match_id: MATCH, round: 1 })
    vi.setSystemTime(T0 + 1_000 + FIRST_ROUND_MS + 1)
    await get(roundState, { match_id: MATCH, round: 1 })
    await post(lock, { match_id: MATCH, round: 2 })
    vi.setSystemTime(Date.now() + SHORT_ROUND_MS + 1)
    const gone = await get(roundState, { match_id: MATCH, round: 2 })
    expect(gone.body).toMatchObject({ resolved: true, live: { shadow: 'left', round_ms: null } })
    // From here it is the plain duel: FIGHT fights.
    expect((await post(lock, { match_id: MATCH, round: 3 })).body).toMatchObject({ resolved: true, round: 3 })
    as('u2')
    expect((await post(lock, { match_id: MATCH, round: 4 })).body.code).toBe('LIVE_GONE')
  })

  it('loses the duel for an owner who lets two rounds run out, and tells the rival he won', async () => {
    forfeit.mockImplementation(async () => {
      Object.assign(db.match as object, { status: 'completed', winnerId: 'rival', loserId: 'hero' })
      return { ok: true, ratingBefore: 1200, ratingAfter: 1200 }
    })
    as('u2')
    await post(lock, { match_id: MATCH, round: 1 })
    vi.setSystemTime(T0 + 1_000 + FIRST_ROUND_MS + 1)
    await get(roundState, { match_id: MATCH, round: 1 })
    await post(lock, { match_id: MATCH, round: 2 })
    vi.setSystemTime(Date.now() + SHORT_ROUND_MS + 1)
    const won = await get(roundState, { match_id: MATCH, round: 2 })
    expect(forfeit).toHaveBeenCalledWith(prismaMock, MATCH, 'hero')
    expect(won.body).toMatchObject({
      resolved: true, match_finished: true, winner_id: 'rival', resync: true, events: [], live: { over: 'walkout' },
    })
    // Nothing more can be done at that table.
    expect((await post(lock, { match_id: MATCH, round: 2 })).body).toMatchObject({ resolved: true, match_finished: true })
    expect((await post(act, { match_id: MATCH, round: 2, action: { type: 'reroll', die: 'a' } })).body.error).toBe('finished')
  })

  it('leaves the far seat to his shadow when he gets up, and fights the round the owner waited on', async () => {
    await post(lock, { match_id: MATCH, round: 1 })
    as('u2')
    expect((await post(leave, { match_id: MATCH })).body).toEqual({ left: true })
    expect(dice().live?.shadow).toBe('left')
    expect(dice().round).toBe(2)
    as('u1')
    expect((await get(roundState, { match_id: MATCH, round: 1 })).body).toMatchObject({ resolved: true, live: { shadow: 'left' } })
    expect((await post(leave, { match_id: MATCH })).status).toBe(409)
  })

  it('keeps waiting while the round has time left', async () => {
    await post(lock, { match_id: MATCH, round: 1 })
    vi.setSystemTime(T0 + 1_000 + FIRST_ROUND_MS - 5_000)
    expect((await get(roundState, { match_id: MATCH, round: 1 })).body).toMatchObject({ resolved: false, live: { round_ms: 5_000 } })
    expect(ROUND_MS).toBeGreaterThan(SHORT_ROUND_MS)
  })
})

describe('the end', () => {
  it('is pending until the duel is settled, then read by each from his own side', async () => {
    as('u2')
    expect((await post(result, { match_id: MATCH })).body).toEqual({ pending: true })
    const state = dice()
    state.finished = true
    state.winner = 'o'
    state.p.hp = 0
    Object.assign(db.match as object, { status: 'completed', winnerId: 'rival', loserId: 'hero', turnsTaken: 7 })

    const theirs = await post(result, { match_id: MATCH })
    expect(theirs.body).toMatchObject({
      player: { id: 'rival', character_name: 'Mora' },
      enemy: { id: 'hero', current_hp: 0, is_bot: false },
      result: { is_win: true, winner_id: 'rival', gold_reward: 0, xp_reward: 0, turns_taken: 7, rating_change: 0, rating_before: 1500 },
      source: 'challenge', match_kind: 'friendly', matchId: MATCH,
    })
    as('u1')
    expect((await post(result, { match_id: MATCH })).body).toMatchObject({
      player: { id: 'hero' }, result: { is_win: false, rating_before: 1200 },
    })
  })

  it("reads a challenge's pay from the fighter's own letter, and waits a moment for it", async () => {
    openTable('challenge')
    const state = dice()
    state.finished = true
    state.winner = 'p'
    Object.assign(db.match as object, {
      status: 'completed', winnerId: 'hero', loserId: 'rival', goldReward: 240, xpReward: 90, updatedAt: new Date(Date.now()),
    })
    as('u2')
    expect((await post(result, { match_id: MATCH })).body).toEqual({ pending: true })
    db.letter = { body: JSON.stringify({ matchId: MATCH, goldReward: 60, xpReward: 30, ratingBefore: 1500, ratingAfter: 1488 }) }
    expect((await post(result, { match_id: MATCH })).body.result).toMatchObject({
      is_win: false, gold_reward: 60, xp_reward: 30, rating_before: 1500, rating_after: 1488, rating_change: -12,
    })
    // No letter after all: the winner's pay is on the row, the loser's is not told.
    db.letter = null
    vi.setSystemTime(Date.now() + 10_000)
    expect((await post(result, { match_id: MATCH })).body.result).toMatchObject({ is_win: false, gold_reward: 0 })
    as('u1')
    expect((await post(result, { match_id: MATCH })).body.result).toMatchObject({ is_win: true, gold_reward: 240, xp_reward: 90 })
  })
})
