import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

const { prismaMock, order, wallet } = vi.hoisted(() => ({
  order: [] as string[],
  wallet: { gems: 50, str: 30 },
  prismaMock: { $transaction: vi.fn(), character: { findUnique: vi.fn(async () => null) }, user: { findUnique: vi.fn(async () => null) } },
}))
vi.mock('@/lib/auth', () => ({ getAuthUser: vi.fn(async () => ({ id: 'user-1' })) }))
vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))
vi.mock('@/lib/rate-limit', () => ({ rateLimit: vi.fn(async () => true) }))
vi.mock('@/lib/game/combat-loader', () => ({ invalidateSkillCache: vi.fn(), invalidatePassiveCache: vi.fn() }))
vi.mock('@/lib/game/equipment-stats', () => ({ recalculateDerivedStats: vi.fn() }))

import { POST } from '@/app/api/characters/[id]/respec-stats/route'

const tx = {
  $queryRaw: vi.fn(async (sql: TemplateStringsArray) => {
    const table = sql.join('').includes('FROM characters') ? 'hero' : 'wallet'
    order.push(table)
    return table === 'hero' ? [{ user_id: 'user-1' }] : [{ gems: wallet.gems, gold: 0 }]
  }),
  character: {
    findUnique: vi.fn(async () => {
      order.push('read')
      return {
        userId: 'user-1', level: 10, origin: 'human', class: 'warrior', statPointsAvailable: 0,
        str: wallet.str, agi: 0, vit: 0, end: 0, int: 0, wis: 0, luk: 0, cha: 0,
      }
    }),
    update: vi.fn(async ({ data }: { data: { str?: number } }) => { if (data.str !== undefined) wallet.str = data.str }),
  },
  user: { update: vi.fn(async ({ data }: { data: { gems: { decrement: number } } }) => { wallet.gems -= data.gems.decrement }) },
}

describe('POST /api/characters/[id]/respec-stats', () => {
  beforeEach(() => {
    order.length = 0
    wallet.gems = 50
    wallet.str = 30
    // Transactions run one after another, as the row lock makes them.
    let queue = Promise.resolve<unknown>(undefined)
    prismaMock.$transaction.mockImplementation((work: (t: typeof tx) => Promise<unknown>) => {
      const run = queue.then(() => work(tx))
      queue = run.catch(() => undefined)
      return run
    })
  })

  it('locks the hero before reading him, and charges a double tap once', async () => {
    const send = () => POST(
      makeNextRequest('http://localhost/api/characters/hero-1/respec-stats', { method: 'POST', body: '{}' }),
      { params: Promise.resolve({ id: 'hero-1' }) },
    )
    const [first, second] = await Promise.all([send(), send()])
    expect(order.slice(0, 3)).toEqual(['hero', 'read', 'wallet'])
    expect(first.status).toBe(200)
    expect(second.status).toBe(400)
    expect(wallet.gems).toBe(0)
  })
})
