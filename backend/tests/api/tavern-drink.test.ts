import { beforeEach, describe, expect, it, vi } from 'vitest'
import { markTable } from '../helpers/account-marks'
import { makeNextRequest } from '../helpers/next-request'

const { prismaMock } = vi.hoisted(() => ({
  prismaMock: {
    character: { findUnique: vi.fn() },
    pvpMatch: { findMany: vi.fn() },
    milestoneClaim: { findMany: vi.fn(), findUnique: vi.fn() },
    minigameSession: { findUnique: vi.fn() },
    $transaction: vi.fn(),
  },
}))
vi.mock('@/lib/auth', () => ({ getAuthUser: vi.fn(async () => ({ id: 'user-1' })) }))
vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))
vi.mock('@/lib/rate-limit', () => ({ rateLimit: vi.fn(async () => true) }))
vi.mock('@/lib/game/daily-quests', () => ({ updateDailyQuestProgress: vi.fn(async () => {}) }))
vi.mock('@/lib/game/weekly-challenges', () => ({ updateWeeklyChallengeProgress: vi.fn(async () => {}) }))

import { POST } from '@/app/api/tavern/drink/route'
import { GET } from '@/app/api/tavern/route'
import { DRINK_MARKS } from '@/lib/game/tavern-drinks'

function setup(o: { gold?: number; held?: string; owner?: string; killers?: string[]; marks?: ReturnType<typeof markTable> } = {}) {
  const marks = o.marks ?? markTable()
  const row = o.held ? { status: 'held', secretData: { drink: o.held } } : null
  prismaMock.character.findUnique.mockResolvedValue({ id: 'hero-1', userId: o.owner ?? 'user-1', level: 1 })
  prismaMock.pvpMatch.findMany.mockResolvedValue((o.killers ?? []).map((character_name) => ({ opponentSnapshot: { character_name } })))
  prismaMock.milestoneClaim.findMany.mockImplementation(marks.findMany)
  prismaMock.minigameSession.findUnique.mockResolvedValue(row)
  const tx = {
    $queryRawUnsafe: vi.fn(async () => [{ gold: o.gold ?? 5000 }]),
    minigameSession: { findUnique: vi.fn(async () => row), upsert: vi.fn(async () => ({})) },
    milestoneClaim: marks,
    user: { update: vi.fn(async () => ({ gold: 4700 })) },
  }
  prismaMock.$transaction.mockImplementation(async (fn: (t: typeof tx) => Promise<unknown>) => fn(tx))
  return tx
}
const buy = (drink: unknown) =>
  POST(makeNextRequest('http://localhost/api/tavern/drink', { method: 'POST', body: JSON.stringify({ character_id: 'hero-1', drink }) }))

describe('Grotmund’s counter', () => {
  beforeEach(() => vi.clearAllMocks())

  it('takes the gold, writes why, and the hero holds the drink', async () => {
    const tx = setup()
    const res = await buy('beer_1')
    expect(res.status).toBe(200)
    const body = await res.json()
    expect(body).toMatchObject({ gold: 4700, bar: { held: 'beer_1' } })
    expect(body.bar.drinks.find((d: { id: string }) => d.id === 'beer_2').refusal).toBeNull()
    expect(tx.user.update).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({ gold: { decrement: 300 }, walletReason: 'tavern_drink', walletCharacterId: 'hero-1' }),
    }))
    expect(tx.minigameSession.upsert).toHaveBeenCalledWith(expect.objectContaining({ where: { id: 'tavern_drink:hero-1' } }))
  })

  it.each([
    ['no gold', { gold: 299 }, 'beer_1', 'not_enough_gold'],
    ['the second mug first', {}, 'beer_2', 'too_early'],
    ['water on beer', { held: 'beer_1' }, 'water', 'no_mixing'],
    ['blood with no killer', {}, 'blood', 'nobody_killed_you'],
    ['a second water today', { marks: markTable([{ userId: 'user-1', milestoneLevel: DRINK_MARKS.water!, claimedAt: new Date() }]) }, 'water', 'tomorrow'],
  ])('does not pour and takes nothing: %s', async (_name, o, drink, code) => {
    const tx = setup(o)
    const res = await buy(drink)
    expect(res.status).toBe(409)
    expect((await res.json()).code).toBe(code)
    expect(tx.user.update).not.toHaveBeenCalled()
    expect(tx.minigameSession.upsert).not.toHaveBeenCalled()
  })

  it('refuses another’s hero and an unknown drink', async () => {
    setup({ owner: 'someone' })
    expect((await buy('beer_1')).status).toBe(403)
    setup()
    expect((await buy('gin')).status).toBe(400)
  })

  it('shows the counter to the hero who asks, and only then', async () => {
    setup({ killers: ['Vorn'] })
    const seen = await (await GET(makeNextRequest('http://localhost/api/tavern?character_id=hero-1'))).json()
    expect(seen.bar).toMatchObject({ held: null, killers: ['Vorn'] })
    expect(seen.bar.drinks).toHaveLength(5)
    expect((await (await GET(makeNextRequest('http://localhost/api/tavern'))).json()).bar).toBeUndefined()
  })
})
