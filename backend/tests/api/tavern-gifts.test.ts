import { beforeEach, describe, expect, it, vi } from 'vitest'
import { markTable } from '../helpers/account-marks'
import { makeNextRequest } from '../helpers/next-request'

const { prismaMock } = vi.hoisted(() => ({
  prismaMock: {
    character: { findUnique: vi.fn() },
    milestoneClaim: { findMany: vi.fn(), findUnique: vi.fn() },
    $transaction: vi.fn(),
  },
}))
vi.mock('@/lib/auth', () => ({ getAuthUser: vi.fn(async () => ({ id: 'user-1' })) }))
vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))
vi.mock('@/lib/rate-limit', () => ({ rateLimit: vi.fn(async () => true) }))
vi.mock('@/lib/game/dungeon-loot', () => ({ putCatalogItem: vi.fn() }))

import { GET } from '@/app/api/tavern/route'
import { POST as vial } from '@/app/api/tavern/vial/route'
import { POST as find } from '@/app/api/tavern/find/route'
import { POST as glove } from '@/app/api/tavern/glove/route'
import { ACCOUNT_ONCE } from '@/lib/game/account-once'
import { putCatalogItem } from '@/lib/game/dungeon-loot'
import { GIFT_MARKS, giftRowId, nextGiftAt, pickFind, TAVERN_FINDS } from '@/lib/game/tavern'

/** `row`: today's row is still there. `marks`: what the account remembers, the hero who took it may be gone. */
function setup(o: { owner?: string; row?: boolean; marks?: ReturnType<typeof markTable> } = {}) {
  prismaMock.character.findUnique.mockResolvedValue({ id: 'hero-1', userId: o.owner ?? 'user-1' })
  const tx = {
    minigameSession: {
      create: vi.fn(async () => {
        if (o.row) throw Object.assign(new Error('Unique constraint failed'), { code: 'P2002' })
        return {}
      }),
    },
    milestoneClaim: o.marks ?? markTable(),
    user: { update: vi.fn(async () => ({ gold: 1150 })) },
    consumableInventory: { upsert: vi.fn(async () => ({ quantity: 3 })) },
  }
  prismaMock.$transaction.mockImplementation(async (fn: (t: typeof tx) => Promise<unknown>) => fn(tx))
  return tx
}

const ask = (route: typeof vial, body: unknown = { character_id: 'hero-1' }) =>
  route(makeNextRequest('http://localhost/api/tavern/x', { method: 'POST', body: JSON.stringify(body) }))

describe('the tavern’s daily gifts', () => {
  beforeEach(() => vi.clearAllMocks())

  it('writes a gift down per account and per UTC day', () => {
    const now = new Date('2026-12-28T23:59:00Z')
    expect(giftRowId('vial', 'user-1', now)).toBe('tavern_vial:user-1:2026-12-28')
    expect(nextGiftAt(now).toISOString()).toBe('2026-12-29T00:00:00.000Z')
  })

  it('the Thief turns out each of his finds', () => {
    expect(new Set([0, 0.4, 0.99].map((roll) => pickFind(roll)))).toEqual(new Set(TAVERN_FINDS))
  })

  it('says what is still to be had today', async () => {
    prismaMock.milestoneClaim.findMany.mockImplementation(markTable([
      { userId: 'user-1', milestoneLevel: GIFT_MARKS.vial, claimedAt: new Date() },
      { userId: 'user-1', milestoneLevel: GIFT_MARKS.find, claimedAt: new Date(Date.now() - 86_400_000) },
    ]).findMany)
    const body = await (await GET(makeNextRequest('http://localhost/api/tavern'))).json()
    expect(body.vial.ready).toBe(false)
    expect(body.find.ready).toBe(true)
  })

  it('Grotmund pours one small health potion into the hero’s stock', async () => {
    const tx = setup()
    const response = await ask(vial)
    expect(response.status).toBe(200)
    await expect(response.json()).resolves.toMatchObject({ consumable_type: 'health_potion_small', quantity: 3 })
    expect(tx.minigameSession.create).toHaveBeenCalledWith(expect.objectContaining({ data: expect.objectContaining({ gameType: 'tavern_vial' }) }))
    expect(tx.user.update).not.toHaveBeenCalled()
  })

  it('the Thief’s gold goes to the account with its reason', async () => {
    const tx = setup()
    vi.spyOn(Math, 'random').mockReturnValue(0)
    const response = await ask(find)
    await expect(response.json()).resolves.toMatchObject({ gold: 1150, gift: { kind: 'gold', amount: 150 } })
    expect(tx.user.update).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({ gold: { increment: 150 }, walletReason: 'tavern_find', walletCharacterId: 'hero-1' }),
    }))
    vi.restoreAllMocks()
  })

  it.each([
    ['a second gift the same day', { row: true }, {}, 409],
    [
      'a second gift the same day to a new hero, the first one deleted',
      { marks: markTable([{ userId: 'user-1', milestoneLevel: GIFT_MARKS.vial, claimedAt: new Date() }]) }, {}, 409,
    ],
    ['another player’s hero', { owner: 'user-2' }, {}, 403],
    ['no hero named', {}, { character_id: null }, 400],
  ])('refuses: %s', async (_name, o, body, status) => {
    const tx = setup(o)
    const response = await ask(vial, { character_id: 'hero-1', ...body })
    expect(response.status).toBe(status)
    expect(tx.consumableInventory.upsert).not.toHaveBeenCalled()
  })
})

describe('the glove the Thief gives back', () => {
  const given = { name: 'Iron Gauntlets', rarity: 'uncommon', image_key: 'glove_iron_gauntlets' }
  const hero = (level: number, userId = 'user-1') => prismaMock.character.findUnique.mockResolvedValue({ id: 'hero-1', userId, level })

  beforeEach(() => {
    vi.clearAllMocks()
    vi.mocked(putCatalogItem).mockResolvedValue(given as never)
  })

  it('is given once per account, and the tavern says so', async () => {
    const tx = setup()
    hero(4)
    prismaMock.milestoneClaim.findMany.mockResolvedValue([])
    prismaMock.milestoneClaim.findUnique.mockImplementation(tx.milestoneClaim.findUnique)
    const ready = async () => (await (await GET(makeNextRequest('http://localhost/api/tavern'))).json()).glove.ready
    expect(await ready()).toBe(true)
    const first = await ask(glove)
    expect(first.status).toBe(200)
    await expect(first.json()).resolves.toEqual({ glove: { ...given, is_shard: false } })
    expect(await ready()).toBe(false)
    expect((await ask(glove)).status).toBe(409)
    expect(putCatalogItem).toHaveBeenCalledTimes(1)
  })

  it('refuses a hero the tavern is shut for, and another player\u2019s', async () => {
    setup()
    hero(3)
    expect((await ask(glove)).status).toBe(403)
    hero(9, 'user-2')
    expect((await ask(glove)).status).toBe(403)
    expect(putCatalogItem).not.toHaveBeenCalled()
  })

  it('keeps no mark when nothing could be given', async () => {
    setup({ marks: markTable([{ userId: 'user-2', milestoneLevel: ACCOUNT_ONCE.thiefGlove, claimedAt: new Date() }]) })
    hero(4)
    vi.mocked(putCatalogItem).mockResolvedValue(null)
    vi.spyOn(console, 'error').mockImplementation(() => {})
    // Thrown inside the transaction: Postgres takes the mark back with it.
    expect((await ask(glove)).status).toBe(500)
    vi.restoreAllMocks()
  })
})
