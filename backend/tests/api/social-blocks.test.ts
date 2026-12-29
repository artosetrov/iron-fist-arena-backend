import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

/** Two players: Ann with one hero, Bad with two. The table of ties behaves like the real one. */
const { heroes, ties, prismaMock, who } = vi.hoisted(() => {
  type Tie = { id: string; userId: string; friendId: string; status: string }
  type Where = {
    status?: string | { in?: string[]; notIn?: string[]; not?: string }
    userId?: string; friendId?: string; user?: { userId: string }; friend?: { userId: string }
    OR?: Where[]; createdAt?: unknown
  }
  const heroes: Record<string, { id: string; userId: string; characterName: string; user?: { authProvider: string } }> = {
    ann: { id: 'ann', userId: 'ann-user', characterName: 'Ann' },
    bad: { id: 'bad', userId: 'bad-user', characterName: 'Bad' },
    bad2: { id: 'bad2', userId: 'bad-user', characterName: 'Badder' },
    bot: { id: 'bot', userId: 'bot-user', characterName: 'Mogg Nightshift', user: { authProvider: 'bot' } },
  }
  const ties: Tie[] = []
  const fits = (t: Tie, w: Where): boolean => {
    const s = w.status
    if (typeof s === 'string' && t.status !== s) return false
    if (typeof s === 'object') {
      if (s.in && !s.in.includes(t.status)) return false
      if (s.notIn?.includes(t.status)) return false
      if (s.not && t.status === s.not) return false
    }
    if (w.userId && t.userId !== w.userId) return false
    if (w.friendId && t.friendId !== w.friendId) return false
    if (w.user && heroes[t.userId].userId !== w.user.userId) return false
    if (w.friend && heroes[t.friendId].userId !== w.friend.userId) return false
    return !w.OR || w.OR.some((o) => fits(t, o))
  }
  const remove = (w: Where) => {
    const gone = ties.filter((t) => fits(t, w))
    for (const t of gone) ties.splice(ties.indexOf(t), 1)
    return { count: gone.length }
  }
  const who = { id: 'ann-user' }
  const prismaMock = {
    character: { findUnique: vi.fn(async ({ where }: { where: { id: string } }) => heroes[where.id] ?? null) },
    friendship: {
      findFirst: vi.fn(async ({ where }: { where: Where }) => ties.find((t) => fits(t, where)) ?? null),
      count: vi.fn(async ({ where }: { where: Where }) => ties.filter((t) => fits(t, where)).length),
      deleteMany: vi.fn(async ({ where }: { where: Where }) => remove(where)),
      create: vi.fn(async ({ data }: { data: Omit<Tie, 'id'> }) => { ties.push({ id: `t${ties.length}`, ...data }); return data }),
      upsert: vi.fn(async ({ where, create, update }: {
        where: { userId_friendId: { userId: string; friendId: string } }; create: Omit<Tie, 'id'>; update: Partial<Tie>
      }) => {
        const tie = ties.find((t) => fits(t, where.userId_friendId))
        if (tie) return Object.assign(tie, update)
        ties.push({ id: `t${ties.length}`, ...create })
        return create
      }),
    },
    $transaction: vi.fn(async (all: Promise<unknown>[]) => Promise.all(all)),
  }
  return { heroes, ties, prismaMock, who }
})

vi.mock('@/lib/auth', () => ({ getAuthUser: vi.fn(async () => who) }))
vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))

import { POST as friends } from '@/app/api/social/friends/route'
import { POST as messages } from '@/app/api/social/messages/route'
import { POST as challenges } from '@/app/api/social/challenges/route'

type Route = (req: ReturnType<typeof makeNextRequest>) => Promise<Response>
const as = async (hero: string, route: Route, body: Record<string, unknown>) => {
  who.id = heroes[hero].userId
  const res = await route(makeNextRequest('http://localhost/api/social', {
    method: 'POST', body: JSON.stringify({ character_id: hero, ...body }),
  }))
  return res.status
}
const friend = (hero: string, action: string, target_id: string) => as(hero, friends, { action, target_id })

describe('a blocked player', () => {
  beforeEach(async () => {
    ties.length = 0
    expect(await friend('ann', 'block', 'bad')).toBe(200)
  })

  it('cannot write, call to a duel or ask to be friends', async () => {
    expect(await as('bad', messages, { action: 'send', target_id: 'ann', content: 'hi' })).toBe(403)
    expect(await as('bad', messages, { action: 'send_quick', target_id: 'ann', quick_id: 'gg' })).toBe(403)
    expect(await as('bad', challenges, { action: 'send', target_id: 'ann' })).toBe(403)
    expect(await friend('bad', 'request', 'ann')).toBe(403)
  })

  it('cannot do it with his other hero either', async () => {
    expect(await as('bad2', messages, { action: 'send', target_id: 'ann', content: 'hi' })).toBe(403)
    expect(await friend('bad2', 'request', 'ann')).toBe(403)
  })

  it('does not lift the block by blocking back and letting go', async () => {
    expect(await friend('bad', 'block', 'ann')).toBe(200)
    expect(await friend('bad', 'unblock', 'ann')).toBe(200)
    expect(ties).toEqual([expect.objectContaining({ userId: 'ann', friendId: 'bad', status: 'blocked' })])
    expect(await as('bad', messages, { action: 'send', target_id: 'ann', content: 'hi' })).toBe(403)
  })

  it('is let back by the one who blocked him', async () => {
    expect(await friend('ann', 'unblock', 'bad')).toBe(200)
    expect(await friend('bad', 'request', 'ann')).toBe(200)
  })
})

it('blocking ends a friendship, and doing it twice is no error', async () => {
  ties.length = 0
  ties.push({ id: 'f', userId: 'bad', friendId: 'ann', status: 'accepted' })
  expect(await friend('ann', 'block', 'bad')).toBe(200)
  expect(await friend('ann', 'block', 'bad')).toBe(200)
  expect(ties).toEqual([expect.objectContaining({ userId: 'ann', friendId: 'bad', status: 'blocked' })])
})

it('a call to a duel carries no words that a message may not', async () => {
  ties.length = 0
  expect(await as('bad', challenges, { action: 'send', target_id: 'ann', message: 'come on, bitch' })).toBe(400)
})

describe("the arena's own fighter", () => {
  beforeEach(() => { ties.length = 0 })

  it('takes no ally requests, no letters and no challenges', async () => {
    expect(await friend('ann', 'request', 'bot')).toBe(403)
    expect(ties).toHaveLength(0)
    expect(await as('ann', messages, { action: 'send', target_id: 'bot', content: 'Well fought' })).toBe(403)
    expect(await as('ann', messages, { action: 'send_quick', target_id: 'bot', quick_id: 'gg' })).toBe(403)
    expect(await as('ann', challenges, { action: 'send', target_id: 'bot' })).toBe(403)
  })

  it('can still be let go by one who asked him before', async () => {
    ties.push({ id: 'old', userId: 'ann', friendId: 'bot', status: 'accepted' })
    expect(await friend('ann', 'remove', 'bot')).toBe(200)
  })

  it('gives back a request sent to him before', async () => {
    ties.push({ id: 'old', userId: 'ann', friendId: 'bot', status: 'pending' })
    expect(await friend('ann', 'remove', 'bot')).toBe(200)
    expect(ties).toHaveLength(0)
  })

  it("does not let anyone wipe a request sent to him by 'remove': that is a decline", async () => {
    ties.push({ id: 'in', userId: 'bad', friendId: 'ann', status: 'pending' })
    expect(await friend('ann', 'remove', 'bad')).toBe(404)
    expect(ties).toHaveLength(1)
  })
})
