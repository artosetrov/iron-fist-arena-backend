/**
 * The daily tribute is the account's (2026-12-28): one a day whichever hero
 * opens the chest, one ladder for them all, and neither goes with a hero.
 */
import { beforeEach, describe, expect, it, vi } from 'vitest'
import { markTable } from '../helpers/account-marks'
import { makeNextRequest } from '../helpers/next-request'

const { prismaMock } = vi.hoisted(() => ({
  prismaMock: {
    character: { findUnique: vi.fn() },
    dailyLoginReward: { findMany: vi.fn() },
    milestoneClaim: { findUnique: vi.fn() },
    $transaction: vi.fn(),
  },
}))
vi.mock('@/lib/auth', () => ({ getAuthUser: vi.fn(async () => ({ id: 'me' })) }))
vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))
vi.mock('@/lib/rate-limit', () => ({ rateLimit: vi.fn(async () => true) }))
vi.mock('@/lib/analytics', () => ({ track: vi.fn() }))
vi.mock('@/lib/game/config', () => ({
  getGameConfigs: vi.fn(async (d: Record<string, unknown>) => d),
  getGameConfig: vi.fn(async (_k: string, d: unknown) => d),
}))

import { GET as status } from '@/app/api/daily-login/route'
import { POST as claim } from '@/app/api/daily-login/claim/route'
import { ACCOUNT_DAY } from '@/lib/game/account-day'
import { joinTribute, type Tribute } from '@/lib/game/daily-login'

const ago = (hours: number) => new Date(Date.now() - hours * 3_600_000)
const row = (over: Partial<Tribute> = {}): Tribute => ({ currentDay: 1, streak: 0, totalClaims: 0, lastClaimDate: null, ...over })

/** An account: its heroes' rows and its marks, kept from one claim to the next. */
function account(rows: Record<string, Tribute>, marks = markTable()) {
  const heroes = Object.keys(rows)
  const user = { update: vi.fn(async () => ({})), findUnique: vi.fn(async () => null) }
  const tx = {
    $queryRawUnsafe: vi.fn(async () => [{ id: 'me', gold: 700, gems: 9 }]),
    character: { findMany: vi.fn(async () => heroes.map((id) => ({ id }))) },
    dailyLoginReward: {
      createMany: vi.fn(async ({ data }: { data: Array<{ characterId: string }> }) => {
        for (const d of data) rows[d.characterId] ??= row()
      }),
      findMany: vi.fn(async () => heroes.map((id) => rows[id])),
      updateMany: vi.fn(async ({ where, data }: { where: { characterId: { in: string[] } }; data: Tribute }) => {
        for (const id of where.characterId.in) rows[id] = { ...data }
      }),
    },
    milestoneClaim: marks,
    user,
    consumableInventory: { upsert: vi.fn(async () => ({})) },
  }
  prismaMock.character.findUnique.mockImplementation(async ({ where }: { where: { id: string } }) => (
    where.id in rows ? { id: where.id, userId: 'me' } : null))
  prismaMock.dailyLoginReward.findMany.mockImplementation(tx.dailyLoginReward.findMany)
  prismaMock.milestoneClaim.findUnique.mockImplementation(marks.findUnique)
  prismaMock.$transaction.mockImplementation(async (run: (t: typeof tx) => unknown) => run(tx))
  return tx
}
const take = (hero: string) =>
  claim(makeNextRequest('http://localhost/api', { method: 'POST', body: JSON.stringify({ character_id: hero }) }))
const ask = async (hero: string) => (await status(makeNextRequest(`http://localhost/api?character_id=${hero}`))).json()

beforeEach(() => vi.clearAllMocks())

describe('the daily tribute', () => {
  it('pays the account once, whichever of its heroes opens the chest', async () => {
    const tx = account({ a: row(), b: row() })
    expect(await ask('b')).toEqual({ currentDay: 1, streak: 0, totalClaims: 0, lastClaimDate: null, canClaim: true })
    const first = await take('a')
    expect(first.status).toBe(200)
    expect(await first.json()).toMatchObject({ reward: { type: 'gold', amount: 150 }, currentDay: 2, streak: 1, totalClaims: 1, canClaim: false })
    expect((await take('b')).status).toBe(400)
    expect(tx.user.update).toHaveBeenCalledTimes(1)
    expect(await ask('b')).toMatchObject({ currentDay: 2, streak: 1, canClaim: false })
  })

  it('goes on for the others when the hero who claimed is deleted', async () => {
    const rows = { a: row({ currentDay: 7, streak: 6, totalClaims: 6, lastClaimDate: ago(24) }), b: row() }
    account(rows)
    const seventh = await (await take('a')).json()
    expect(seventh).toMatchObject({ reward: { type: 'gems' }, currentDay: 1, streak: 7 })
    // What is left after him knows that the seventh day has been had.
    expect(rows.b).toMatchObject({ currentDay: 1, streak: 7, totalClaims: 7 })
  })

  it('is not paid again to a new hero when the only one is gone', async () => {
    const marks = markTable()
    account({ a: row() }, marks)
    expect((await take('a')).status).toBe(200)
    const tx = account({ fresh: row() }, marks)
    expect(await ask('fresh')).toMatchObject({ currentDay: 1, canClaim: false })
    expect((await take('fresh')).status).toBe(400)
    expect(tx.user.update).not.toHaveBeenCalled()
    // Tomorrow he starts the ladder.
    marks.rows[0].claimedAt = ago(20)
    expect(await (await take('fresh')).json()).toMatchObject({ reward: { amount: 150 }, streak: 1 })
    expect(marks.rows).toEqual([{ userId: 'me', milestoneLevel: ACCOUNT_DAY.tribute, claimedAt: expect.any(Date) }])
  })
})

describe('one ladder out of many', () => {
  it('keeps the longest streak still running, and the latest claim whoever made it', () => {
    const old = row({ currentDay: 4, streak: 40, totalClaims: 90, lastClaimDate: ago(72) })
    const main = row({ currentDay: 5, streak: 11, totalClaims: 30, lastClaimDate: ago(30) })
    const other = row({ currentDay: 2, streak: 1, totalClaims: 1, lastClaimDate: ago(5) })
    expect(joinTribute([old, main, other, row()], null)).toEqual({ currentDay: 5, streak: 11, totalClaims: 90, lastClaimDate: other.lastClaimDate })
  })

  it('shows a broken streak as it was, so the app can tell it is lost', () => {
    const lost = row({ currentDay: 4, streak: 3, totalClaims: 3, lastClaimDate: ago(60) })
    expect(joinTribute([lost, row()], null)).toEqual(lost)
  })

  it('takes the account\'s mark over an older row', () => {
    const mark = ago(2)
    expect(joinTribute([row({ currentDay: 3, streak: 2, totalClaims: 2, lastClaimDate: ago(26) })], mark).lastClaimDate).toEqual(mark)
    expect(joinTribute([], mark)).toEqual(row({ lastClaimDate: mark }))
    expect(joinTribute([], null)).toEqual(row())
  })
})
