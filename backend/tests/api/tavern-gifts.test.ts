import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

const { prismaMock } = vi.hoisted(() => ({
  prismaMock: {
    character: { findUnique: vi.fn() },
    minigameSession: { findMany: vi.fn() },
    $transaction: vi.fn(),
  },
}))
vi.mock('@/lib/auth', () => ({ getAuthUser: vi.fn(async () => ({ id: 'user-1' })) }))
vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))
vi.mock('@/lib/rate-limit', () => ({ rateLimit: vi.fn(async () => true) }))

import { GET } from '@/app/api/tavern/route'
import { POST as vial } from '@/app/api/tavern/vial/route'
import { POST as find } from '@/app/api/tavern/find/route'
import { giftMark, nextGiftAt, pickFind, TAVERN_FINDS } from '@/lib/game/tavern'

function setup(o: { owner?: string; taken?: boolean } = {}) {
  prismaMock.character.findUnique.mockResolvedValue({ id: 'hero-1', userId: o.owner ?? 'user-1' })
  const tx = {
    minigameSession: {
      create: vi.fn(async () => {
        if (o.taken) throw Object.assign(new Error('Unique constraint failed'), { code: 'P2002' })
        return {}
      }),
    },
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

  it('marks a gift per account and per UTC day', () => {
    const now = new Date('2026-12-28T23:59:00Z')
    expect(giftMark('vial', 'user-1', now)).toBe('tavern_vial:user-1:2026-12-28')
    expect(nextGiftAt(now).toISOString()).toBe('2026-12-29T00:00:00.000Z')
  })

  it('the Thief turns out each of his finds', () => {
    expect(new Set([0, 0.4, 0.99].map((roll) => pickFind(roll)))).toEqual(new Set(TAVERN_FINDS))
  })

  it('says what is still to be had today', async () => {
    prismaMock.minigameSession.findMany.mockResolvedValue([{ id: giftMark('vial', 'user-1', new Date()) }])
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
    ['a second gift the same day', { taken: true }, {}, 409],
    ['another player’s hero', { owner: 'user-2' }, {}, 403],
    ['no hero named', {}, { character_id: null }, 400],
  ])('refuses: %s', async (_name, o, body, status) => {
    const tx = setup(o)
    const response = await ask(vial, { character_id: 'hero-1', ...body })
    expect(response.status).toBe(status)
    expect(tx.consumableInventory.upsert).not.toHaveBeenCalled()
  })
})
