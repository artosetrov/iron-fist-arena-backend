/** A new hero: five at once, ten a day, counted under the wallet's lock (lib/game/hero-slots.ts). */
import { beforeEach, describe, expect, it, vi } from 'vitest'
import { markTable } from '../helpers/account-marks'
import { makeNextRequest } from '../helpers/next-request'

const { prismaMock } = vi.hoisted(() => ({
  prismaMock: {
    appearanceSkin: { findUnique: vi.fn(), findFirst: vi.fn() },
    user: { upsert: vi.fn(), findUnique: vi.fn() },
    $transaction: vi.fn(),
  },
}))
vi.mock('@/lib/auth', () => ({ getAuthUser: vi.fn(async () => ({ id: 'me' })) }))
vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))

import { POST } from '@/app/api/characters/route'
import { ACCOUNT_USES } from '@/lib/game/account-day'
import { HEROES_A_DAY } from '@/lib/game/hero-slots'

function setup(o: { alive?: number; madeToday?: number; nameTaken?: boolean } = {}) {
  prismaMock.appearanceSkin.findFirst.mockResolvedValue({ skinKey: 'warrior' })
  prismaMock.user.upsert.mockResolvedValue({})
  prismaMock.user.findUnique.mockResolvedValue({ gold: 40, gems: 2 })
  const tx = {
    $queryRawUnsafe: vi.fn(async () => []),
    milestoneClaim: markTable(Array.from({ length: o.madeToday ?? 0 }, (_, i) => (
      { userId: 'me', milestoneLevel: ACCOUNT_USES.heroMade - i, claimedAt: new Date() }))),
    character: {
      count: vi.fn(async () => o.alive ?? 0),
      create: vi.fn(async ({ data }: { data: Record<string, unknown> }) => {
        if (o.nameTaken) throw Object.assign(new Error('Unique constraint failed'), { code: 'P2002' })
        return { id: 'new', ...data }
      }),
    },
  }
  prismaMock.$transaction.mockImplementation(async (run: (t: typeof tx) => unknown) => run(tx))
  return tx
}
const make = () => POST(makeNextRequest('http://localhost/api/characters', {
  method: 'POST', body: JSON.stringify({ character_name: 'Bromdur', class: 'warrior', origin: 'human' }),
}))

beforeEach(() => vi.clearAllMocks())

describe('POST /api/characters', () => {
  it('makes a hero with the wallet\'s row locked, and shows the account\'s purse on him', async () => {
    const tx = setup({ alive: 4 })
    const response = await make()
    expect(response.status).toBe(201)
    expect((await response.json()).character).toMatchObject({ id: 'new', characterName: 'Bromdur', gold: 40, gems: 2 })
    expect(tx.$queryRawUnsafe.mock.invocationCallOrder[0]).toBeLessThan(tx.character.count.mock.invocationCallOrder[0])
  })

  it('refuses the sixth hero', async () => {
    const tx = setup({ alive: 5 })
    const response = await make()
    expect(response.status).toBe(400)
    expect((await response.json()).error).toBe('Maximum characters reached (5)')
    expect(tx.character.create).not.toHaveBeenCalled()
  })

  it('refuses the eleventh of a day, however many were deleted', async () => {
    const tx = setup({ alive: 0, madeToday: HEROES_A_DAY })
    const response = await make()
    expect(response.status).toBe(429)
    expect((await response.json()).code).toBe('HEROES_TODAY')
    expect(tx.character.create).not.toHaveBeenCalled()
  })

  it('still says when the name is taken', async () => {
    setup({ nameTaken: true })
    expect((await make()).status).toBe(409)
  })
})
