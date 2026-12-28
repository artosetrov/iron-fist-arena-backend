import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

const { auth, open, grant, prismaMock } = vi.hoisted(() => ({
  auth: vi.fn(),
  open: vi.fn(),
  grant: vi.fn(),
  prismaMock: { $transaction: vi.fn(), minigameSession: { findMany: vi.fn() } },
}))
vi.mock('@/lib/auth', () => ({ getAuthUser: auth }))
vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))
vi.mock('@/lib/rate-limit', () => ({ rateLimit: vi.fn(async () => true) }))
vi.mock('@/lib/game/feature-flags', () => ({ isFeatureOpen: open }))
vi.mock('@/lib/game/reward-grants', () => ({ grantRewardEntries: grant }))

import { GET as list } from '@/app/api/world/finds/route'
import { POST as take } from '@/app/api/world/finds/take/route'
import { dealFinds, findKind, findMark, findPay } from '@/lib/game/world-finds'

// Somebody who has both a gem and plain gold lying about today, whatever day the test runs on.
const me = Array.from({ length: 50 }, (_, i) => `me-${i}`).find((id) => dealFinds(id, new Date()).some((find) => findKind(find)!.gem))!
const today = dealFinds(me, new Date())
const paying = today.find((id) => !findKind(id)!.gem && !findKind(id)!.rumour)!
const gemmed = today.find((id) => findKind(id)!.gem)!

function use(options: { owner?: string | null; gemThisWeek?: boolean; taken?: boolean } = {}) {
  const tx = {
    $queryRawUnsafe: vi.fn(async (sql: string) =>
      sql.includes('characters') ? (options.owner === null ? [] : [{ user_id: options.owner ?? me, level: 30 }]) : [{ id: me }]),
    minigameSession: {
      findFirst: vi.fn(async () => (options.gemThisWeek ? { id: 'old' } : null)),
      create: vi.fn(async () => {
        if (options.taken) throw Object.assign(new Error('unique'), { code: 'P2002' })
      }),
    },
  }
  prismaMock.$transaction.mockImplementation(async (run: (t: unknown) => unknown) => run(tx))
  return tx
}
const post = (body: unknown) => take(makeNextRequest('http://localhost/api/world/finds/take', { method: 'POST', body: JSON.stringify(body) }) as never)
const get = () => list(makeNextRequest('http://localhost/api/world/finds') as never)

beforeEach(() => {
  vi.clearAllMocks()
  auth.mockResolvedValue({ id: me })
  open.mockResolvedValue(true)
  grant.mockResolvedValue({ gold: 5000, gems: 7, xp: 0, level: 30, levelUpResult: null })
  prismaMock.minigameSession.findMany.mockResolvedValue([])
})

describe('GET /api/world/finds', () => {
  it('is empty while the flag is shut', async () => {
    open.mockResolvedValue(false)
    expect(await (await get()).json()).toEqual({ open: false, finds: [] })
  })

  it('names what lies about and marks what has been taken', async () => {
    prismaMock.minigameSession.findMany.mockResolvedValue([{ id: findMark(paying, me, new Date()) }])
    const body = await (await get()).json()
    expect(body.finds.map((f: { id: string }) => f.id)).toEqual([...today, 'stump', 'beetle', 'crow'])
    expect(body.finds.filter((f: { taken: boolean }) => f.taken)).toEqual([{ id: paying, taken: true }])
  })
})

describe('POST /api/world/finds/take', () => {
  it('pays the find into the wallet, by the hero\'s level', async () => {
    const tx = use()
    const res = await post({ character_id: 'hero', find_id: paying })
    const pay = findPay(paying, 30, true)
    expect(res.status).toBe(200)
    expect(await res.json()).toMatchObject({ find_gold: pay.kind === 'gold' ? pay.amount : -1, find_gems: 0, gold: 5000, gems: 7 })
    expect(tx.minigameSession.create).toHaveBeenCalledWith({ data: expect.objectContaining({ id: findMark(paying, me, new Date()), gameType: 'world_find' }) })
    expect(grant.mock.calls[0][1]).toMatchObject({ reason: 'world_find', userId: me })
  })

  it('gives the week\'s gem once, then gold', async () => {
    use()
    expect(await (await post({ character_id: 'hero', find_id: gemmed })).json()).toMatchObject({ find_gems: 1, find_gold: 0 })
    use({ gemThisWeek: true })
    const second = await (await post({ character_id: 'hero', find_id: gemmed })).json()
    expect(second.find_gems).toBe(0)
    expect(second.find_gold).toBeGreaterThan(0)
  })

  it('pays nothing twice', async () => {
    use({ taken: true })
    const res = await post({ character_id: 'hero', find_id: paying })
    expect(res.status).toBe(409)
    expect((await res.json()).code).toBe('ALREADY_TAKEN')
    expect(grant).not.toHaveBeenCalled()
  })

  it('refuses what does not lie there today, a stranger\'s hero and a shut flag', async () => {
    const tx = use()
    expect((await post({ character_id: 'hero', find_id: 'hand-9' })).status).toBe(404)
    expect((await post({ character_id: 'hero', find_id: 'dog' })).status).toBe(404)
    expect((await post({ find_id: paying })).status).toBe(400)
    expect(tx.minigameSession.create).not.toHaveBeenCalled()
    use({ owner: 'other' })
    expect((await post({ character_id: 'hero', find_id: paying })).status).toBe(403)
    use({ owner: null })
    expect((await post({ character_id: 'hero', find_id: paying })).status).toBe(404)
    open.mockResolvedValue(false)
    expect((await post({ character_id: 'hero', find_id: paying })).status).toBe(403)
    expect(grant).not.toHaveBeenCalled()
  })
})
