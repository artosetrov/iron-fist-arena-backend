import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

const { prismaMock, made, tx, hero } = vi.hoisted(() => {
  const made: { data: Record<string, unknown> | null } = { data: null }
  const tx = {
    $queryRawUnsafe: vi.fn(async () => [{
      id: 'c1', current_hp: 900, max_hp: 900, current_stamina: 180, max_stamina: 180,
      last_stamina_update: new Date(), free_pvp_today: 0, free_pvp_date: null,
    }]),
    character: { update: vi.fn(async () => ({})) },
    minigameSession: { updateMany: vi.fn(async () => ({ count: 1 })) },
    pvpMatch: { create: vi.fn(async ({ data }: { data: Record<string, unknown> }) => { made.data = data; return { id: data.id } }) },
  }
  return {
    made, tx,
    hero: { level: 13 },
    prismaMock: {
      character: { findFirst: vi.fn(), findUnique: vi.fn() },
      dungeonRun: { findFirst: vi.fn() },
      dungeonProgress: { findUnique: vi.fn(async () => null) },
      equipmentInventory: { findMany: vi.fn(async () => []) },
      minigameSession: { findUnique: vi.fn(async (): Promise<unknown> => null) },
      pvpMatch: { findMany: vi.fn(async () => []), findFirst: vi.fn(async () => null) },
      $transaction: vi.fn(async (run: (t: typeof tx) => unknown) => run(tx)),
    },
  }
})
vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))
vi.mock('@/lib/auth', () => ({ getAuthUser: vi.fn(async () => ({ id: 'u1' })) }))
vi.mock('@/lib/rate-limit', () => ({ rateLimit: vi.fn(async () => true) }))
vi.mock('@/lib/game/feature-flags', () => ({ isKillSwitchOn: vi.fn(async () => true), isFeatureOpen: vi.fn(async () => false) }))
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
const stats = () => ({
  id: 'c1', name: 'Bloodtooth', class: 'warrior', level: hero.level, str: 90, agi: 30, vit: 80, end: 40, int: 10, wis: 10, luk: 15, cha: 10,
  maxHp: 900, armor: 130, magicResist: 25, combatStance: { attack: 'chest', defense: 'chest' },
})
vi.mock('@/lib/game/combat-loader', () => ({ loadCombatCharacter: vi.fn(async () => stats()) }))

import { POST } from '@/app/api/pvp/match/start/route'
import { diceHitProfile } from '@/lib/game/combat'
import { levelGap, withLevelGap } from '@/lib/game/level-gap'

const lich = { id: 'b10', name: 'Lich King Verath', level: 20, maxHp: 1720, str: 188, agi: 44, armor: 46, magicResist: 14, isBoss: true }
/** What the route wrote for the match; read through a call, so the null put in before it is not taken for its type. */
const sent = (): Record<string, unknown> | null => made.data
const start = async (level: number, boss = lich) => {
  hero.level = level
  made.data = null
  prismaMock.character.findUnique.mockResolvedValue({
    id: 'c1', userId: 'u1', characterName: 'Bloodtooth', class: 'warrior', origin: 'orc', level, maxHp: 900, currentHp: 900,
    lastHpUpdate: new Date(), currentStamina: 180, maxStamina: 180, lastStaminaUpdate: new Date(), freePvpToday: 0, freePvpDate: null,
    pvpRating: 1000, pvpWins: 0, pvpLosses: 0, avatar: null, portraitFrame: null, heroHall: null, diceNest: null, user: {},
  })
  prismaMock.dungeonRun.findFirst.mockResolvedValue({
    id: 'r1', dungeonId: 'desecrated_catacombs', currentFloor: 10, difficulty: 'normal', state: { enemies: [boss] },
  })
  const res = await POST(makeNextRequest('http://t/api/pvp/match/start', {
    method: 'POST',
    body: JSON.stringify({ character_id: 'c1', opponent_id: boss.id, opponent_type: 'dungeon_boss', dungeon_run_id: 'r1' }),
  }))
  const body = await res.json()
  const dice = (sent()?.interactiveActives as { dice: { p: { hit: number }; o: { hit: number } } } | undefined)?.dice
  return { status: res.status, body, hits: dice ? { hero: dice.p.hit, boss: dice.o.hit } : null }
}
/** The blows before the rule, as the route counts them. */
const raw = async (boss = lich) => {
  const foe = { id: boss.id, name: boss.name, class: 'warrior', level: boss.level, str: boss.str, agi: boss.agi, vit: Math.round(boss.maxHp / 8), end: Math.round(boss.armor / 2), int: Math.round(boss.magicResist), wis: 5, luk: 5, cha: 1, maxHp: boss.maxHp, armor: boss.armor, magicResist: boss.magicResist }
  const [p, o] = await Promise.all([diceHitProfile(stats() as never, foe as never), diceHitProfile(foe as never, stats() as never)])
  return { hero: p.hit, boss: o.hit }
}

describe('POST /api/pvp/match/start: a dungeon boss above the hero', () => {
  beforeEach(() => { prismaMock.character.findFirst.mockResolvedValue({ id: 'c1' }) })

  it('seven levels above: his blows a third weaker, the boss a third harder, and the app is told', async () => {
    const got = await start(13)
    expect(got.status, JSON.stringify(got.body)).toBe(200)
    expect(got.body.level_gap).toMatchObject({ levels: 7, hero_blow: -30, boss_blow: 30 })
    const plain = await raw()
    const want = withLevelGap(plain.hero, plain.boss, levelGap(13, 20))
    expect(got.hits).toEqual({ hero: want.heroHit, boss: want.foeHit })
    expect(got.hits!.hero).toBeLessThan(plain.hero)
    expect(got.hits!.boss).toBeGreaterThan(plain.boss)
  })

  it('a boss of the Training Camp is fought with plain dice by a hero far under him', async () => {
    const warden = { ...lich, id: 'b0', name: 'Arena Warden', level: 10, maxHp: 583 }
    const got = await start(3, warden)
    expect(got.status, JSON.stringify(got.body)).toBe(200)
    expect(got.body.level_gap).toBeNull()
    expect(got.hits).toEqual(await raw(warden))
  })

  it('at his level, one above or under it the dice are the old ones and no line is sent', async () => {
    for (const level of [20, 19, 26]) {
      const got = await start(level)
      expect(got.status, JSON.stringify(got.body)).toBe(200)
      expect(got.body.level_gap).toBeNull()
      const plain = await raw()
      expect(got.hits).toEqual(plain)
    }
  })

  it('what Grotmund poured is in the fight and is spent with it; gone twice, no fight starts', async () => {
    prismaMock.minigameSession.findUnique.mockResolvedValue({ status: 'held', secretData: { drink: 'beer_3' } })
    const got = await start(13)
    expect(got.status, JSON.stringify(got.body)).toBe(200)
    expect(got.body.dice).toMatchObject({ drink: { id: 'beer_3', blood_throws: true }, p: { focus: 5 } })
    expect(tx.minigameSession.updateMany).toHaveBeenCalledWith(expect.objectContaining({
      where: expect.objectContaining({ id: expect.stringMatching(/^tavern_drink:/), status: 'held' }),
    }))
    tx.minigameSession.updateMany.mockResolvedValueOnce({ count: 0 })
    expect((await start(13)).status).toBe(409)
    prismaMock.minigameSession.findUnique.mockResolvedValue(null)
  })
})
