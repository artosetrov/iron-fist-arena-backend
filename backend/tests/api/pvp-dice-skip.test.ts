/**
 * POST /api/pvp/dice/skip — the rest of a fight at once, for gems (2026-12-31).
 * The fight is the one the rounds would have been: same seeds, the app's AUTO.
 */
import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

const { world, prismaMock } = vi.hoisted(() => {
  const world: { match: Record<string, unknown> | null; gems: number; saves: Array<Record<string, unknown>>; lostRace: boolean; charged: number[] } =
    { match: null, gems: 100, saves: [], lostRace: false, charged: [] }
  const pvpMatch = {
    findUnique: vi.fn(async () => world.match),
    update: vi.fn(async (args: { data: Record<string, unknown> }) => {
      if (world.lostRace) throw Object.assign(new Error('No record was found for an update.'), { code: 'P2025' })
      world.saves.push(args.data)
      return { id: 'match-1' }
    }),
  }
  const tx = {
    pvpMatch,
    $queryRawUnsafe: vi.fn(async () => [{ gems: world.gems }]),
    user: {
      update: vi.fn(async (args: { data: { gems: { decrement: number }; walletReason: string } }) => {
        world.charged.push(args.data.gems.decrement)
        return { gems: world.gems - args.data.gems.decrement }
      }),
    },
  }
  const prismaMock = {
    pvpMatch,
    character: { findFirst: vi.fn(async () => ({ userId: 'user-1' })) },
    $transaction: vi.fn(async (fn: (t: typeof tx) => Promise<unknown>) => fn(tx)),
    tx,
  }
  return { world, prismaMock }
})

vi.mock('@/lib/auth', () => ({ getAuthUser: vi.fn(async () => ({ id: 'user-1' })) }))
vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))
vi.mock('@/lib/rate-limit', () => ({ rateLimit: vi.fn(async () => true) }))

import { POST } from '@/app/api/pvp/dice/skip/route'
import { DEFAULT_DICE_CONFIG, createDiceState, publicView, resolveRound, rollRound, type DiceState } from '@/lib/game/dice'
import { createSeededRng } from '@/lib/game/combat'
import { deriveCombatSeed } from '@/lib/game/combat-seed'
import { autoWinChance, autopilot, fightToTheEnd, skipIsOffered } from '@/lib/game/fight-skip'
import { applyAction } from '@/lib/game/dice'

function freshState(skip: number | null = 15): DiceState {
  const dice = createDiceState(
    { id: 'char-1', name: 'Hero', maxHp: 600, hit: 60, agi: 20 },
    { id: 'char-2', name: 'Rival', maxHp: 600, hit: 55, agi: 18 },
    DEFAULT_DICE_CONFIG,
  )
  rollRound(dice, createSeededRng(deriveCombatSeed('match-1', 1, 'roll')))
  if (skip !== null) dice.skip = { gems: skip }
  return dice
}

function matchWith(dice: DiceState) {
  return {
    id: 'match-1', player1Id: 'char-1', player2Id: 'char-2', status: 'in_progress',
    interactiveActives: { dice }, interactiveChoices: [], interactiveTimeoutAt: null, updatedAt: new Date(),
  }
}

async function skip(body: Record<string, unknown> = {}) {
  const res = await POST(makeNextRequest('http://localhost/api/pvp/dice/skip', {
    method: 'POST', body: JSON.stringify({ match_id: 'match-1', ...body }),
  }))
  return { status: res.status, json: await res.json() }
}

describe('POST /api/pvp/dice/skip', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    world.gems = 100; world.saves = []; world.lostRace = false; world.charged = []
    world.match = matchWith(freshState())
  })

  it('fights the fight to its end, charges the gems once and stores every round', async () => {
    const r = await skip()
    expect(r.status).toBe(200)
    expect(r.json.match_finished).toBe(true)
    expect(r.json.dice.finished).toBe(true)
    expect(['char-1', 'char-2']).toContain(r.json.winner_id)
    expect(r.json).toMatchObject({ cost: 15, gems: 85 })
    expect(world.charged).toEqual([15])
    expect(prismaMock.tx.user.update.mock.calls[0][0].data).toMatchObject({ walletReason: 'fight_skip', walletCharacterId: 'char-1' })
    const saved = world.saves[0] as { interactiveChoices: unknown[]; turnsTaken: number }
    expect(saved.interactiveChoices).toHaveLength(r.json.rounds.length)
    expect(saved.turnsTaken).toBe(r.json.rounds.length)
    expect(r.json.rounds.length).toBeLessThanOrEqual(DEFAULT_DICE_CONFIG.MAX_ROUNDS)
    // Nothing more is sold in a fight that is over.
    expect(r.json.dice.rules.skip_gems).toBeNull()
  })

  it('is the same fight the rounds would have been, thrown one by one with AUTO', async () => {
    const byHand = freshState()
    while (!byHand.finished) {
      const round = byHand.round
      const action = autopilot(byHand)
      if (action) applyAction(byHand, 'p', action, createSeededRng(deriveCombatSeed('match-1', round, 'p-act')))
      resolveRound(byHand, createSeededRng(deriveCombatSeed('match-1', round, 'resolve')), createSeededRng(deriveCombatSeed('match-1', round + 1, 'roll')))
    }
    const r = await skip()
    expect(r.json.winner_id).toBe(byHand.winner === 'p' ? 'char-1' : 'char-2')
    expect(r.json.dice.p.hp).toBe(byHand.p.hp)
    expect(r.json.dice.o.hp).toBe(byHand.o.hp)
  })

  it('picks up a fight already under way', async () => {
    const dice = freshState()
    resolveRound(dice, createSeededRng(deriveCombatSeed('match-1', 1, 'resolve')), createSeededRng(deriveCombatSeed('match-1', 2, 'roll')))
    world.match = { ...matchWith(dice), interactiveChoices: [{ round: 1 }] }
    const r = await skip()
    expect(r.status).toBe(200)
    expect(r.json.rounds[0].round).toBe(2)
    expect((world.saves[0] as { interactiveChoices: unknown[] }).interactiveChoices).toHaveLength(1 + r.json.rounds.length)
  })

  it.each([
    ['a fight where it is not sold', () => { world.match = matchWith(freshState(null)) }, {}, 400],
    ['a hero without the gems', () => { world.gems = 14 }, {}, 400],
    ['a price the player did not see', () => {}, { expected_gems: 5 }, 409],
    ['a fight that moved meanwhile', () => { world.lostRace = true }, {}, 409],
  ])('refuses %s and takes nothing', async (_name, arrange, body, status) => {
    arrange()
    const r = await skip(body)
    expect(r.status).toBe(status)
    expect(world.charged).toEqual([])
  })

  it('is not for a duel two players fight at one table', async () => {
    const dice = freshState()
    ;(dice as unknown as { live: unknown }).live = {}
    world.match = matchWith(dice)
    const r = await skip()
    expect(r.status).toBe(409)
    expect(world.charged).toEqual([])
    expect(publicView(dice).rules.skip_gems).toBeNull()
  })
})

describe('where a skip is sold', () => {
  const fight = { gems: 15, opponentType: 'pvp', isBeast: false, special: false }
  it('the arena, bosses and beasts', () => {
    expect(skipIsOffered(fight)).toBe(true)
    expect(skipIsOffered({ ...fight, opponentType: 'bot' })).toBe(true)
    expect(skipIsOffered({ ...fight, opponentType: 'dungeon_boss' })).toBe(true)
    expect(skipIsOffered({ ...fight, opponentType: 'world_beast', isBeast: true })).toBe(true)
  })
  it('not live, friendly, Descent, Rush or story fights, and not at price 0', () => {
    expect(skipIsOffered({ ...fight, special: true })).toBe(false)
    expect(skipIsOffered({ ...fight, opponentType: 'descent' })).toBe(false)
    expect(skipIsOffered({ ...fight, gems: 0 })).toBe(false)
    expect(skipIsOffered({ ...fight, gems: undefined })).toBe(false)
  })
  it('the fight tells the app its price', () => {
    expect(publicView(freshState()).rules.skip_gems).toBe(15)
    expect(publicView(freshState(null)).rules.skip_gems).toBeNull()
  })
})

describe('the chance the buyer is told', () => {
  const side = (hp: number, hit: number) => ({ id: 'x', name: 'X', maxHp: hp, hit, agi: 20 })
  const fresh = (mine: [number, number], his: [number, number]) =>
    createDiceState({ ...side(...mine), id: 'p' }, { ...side(...his), id: 'o' }, DEFAULT_DICE_CONFIG)
  it('is high against a weakling, low against a giant, and leaves the fight untouched', () => {
    const easy = fresh([900, 90], [300, 30])
    const before = JSON.stringify(easy)
    expect(autoWinChance('m', easy)).toBeGreaterThan(90)
    expect(JSON.stringify(easy)).toBe(before)
    expect(autoWinChance('m', fresh([300, 30], [900, 90]))).toBeLessThan(10)
  })
  it('is the same number for the same fight, and goes to the app with the price', () => {
    const state = fresh([600, 60], [600, 55])
    const chance = autoWinChance('m', state)
    expect(autoWinChance('m', state)).toBe(chance)
    state.skip = { gems: 15, chance }
    rollRound(state, createSeededRng(deriveCombatSeed('m', 1, 'roll')))
    expect(publicView(state).rules).toMatchObject({ skip_gems: 15, skip_chance: chance })
  })
})

describe('a thousand skipped fights', () => {
  it('all end, by the last round at the latest', () => {
    for (let i = 0; i < 1000; i++) {
      const dice = createDiceState(
        { id: 'p', name: 'P', maxHp: 300 + (i % 7) * 150, hit: 30 + (i % 5) * 12, agi: 10 + (i % 9) * 4 },
        { id: 'o', name: 'O', maxHp: 300 + (i % 11) * 120, hit: 30 + (i % 3) * 15, agi: 10 + (i % 4) * 9, boss: i % 6 === 0 },
        DEFAULT_DICE_CONFIG,
      )
      rollRound(dice, createSeededRng(deriveCombatSeed(`m-${i}`, 1, 'roll')))
      const { rounds } = fightToTheEnd(`m-${i}`, dice)
      expect(dice.finished).toBe(true)
      expect(dice.winner).not.toBeNull()
      expect(rounds.length).toBeLessThanOrEqual(DEFAULT_DICE_CONFIG.MAX_ROUNDS)
    }
  })
})
