/** The quest book at its route (lib/game/story-quests.ts). */
import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

const { state, prismaMock, tx } = vi.hoisted(() => {
  const state = { open: true, owner: 'me', level: 2, wins: 0, armor: false, reward: false, story: null as unknown, goes: [] as unknown[] }
  const tx = {
    $queryRawUnsafe: vi.fn(async () => [{ user_id: state.owner, level: state.level, pvp_wins: state.wins }]),
    minigameSession: {
      findUnique: vi.fn(async (a: { where: { id: string } }) =>
        (a.where.id.startsWith('story:') && state.story ? { secretData: state.story } : null)),
      findMany: vi.fn(async () => state.goes),
      upsert: vi.fn(async (a: { update: { secretData: unknown } }) => { state.story = a.update.secretData }),
    },
    tutorialQuest: { findFirst: vi.fn(async () => (state.armor ? { id: 'q' } : null)) },
    equipmentInventory: { findFirst: vi.fn(async () => null) },
    achievement: { findFirst: vi.fn(async () => (state.reward ? { id: 'a' } : null)) },
    dungeonProgress: { findUnique: vi.fn(async () => null) },
    goldMineSession: { findFirst: vi.fn(async () => null) },
    user: { update: vi.fn() }, character: { update: vi.fn() },
  }
  return { state, tx, prismaMock: { ...tx, $transaction: vi.fn(async (run: (t: unknown) => unknown) => run(tx)) } }
})

vi.mock('@prisma/client', () => ({ Prisma: {}, PrismaClient: class {} }))
vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))
vi.mock('@/lib/auth', () => ({ getAuthUser: vi.fn(async () => ({ id: 'me' })) }))
vi.mock('@/lib/rate-limit', () => ({ rateLimit: vi.fn(async () => true) }))
vi.mock('@/lib/game/feature-flags', () => ({ isFeatureOpen: vi.fn(async () => state.open) }))

import { GET, POST } from '@/app/api/quests/story/route'

const look = async () => {
  const res = await GET(makeNextRequest('http://t/api?character_id=hero') as never)
  return { status: res.status, body: await res.json() }
}
const hear = async (heard: unknown) => {
  const res = await POST(makeNextRequest('http://t/api', { method: 'POST', body: JSON.stringify({ character_id: 'hero', heard }) }) as never)
  return { status: res.status, body: await res.json() }
}

beforeEach(() => {
  vi.clearAllMocks()
  Object.assign(state, { open: true, owner: 'me', level: 2, wins: 0, armor: false, reward: false, story: null, goes: [] })
})

describe('/api/quests/story', () => {
  it('is shut while the flag is, and writes nothing', async () => {
    state.open = false
    expect((await look()).body).toEqual({ open: false, story: null })
    expect(tx.minigameSession.upsert).not.toHaveBeenCalled()
  })

  it('opens on the first quest and leaves no row till something is done', async () => {
    expect((await look()).body.story).toMatchObject({ done: [], current: { id: 'first_blood', have: 0, need: 1, open: true } })
    expect(tx.minigameSession.upsert).not.toHaveBeenCalled()
  })

  it('counts what the hero has done, and keeps it', async () => {
    Object.assign(state, { wins: 3, armor: true })
    expect((await look()).body.story).toMatchObject({ done: ['first_blood', 'borrowed_iron', 'nobody_dies'], current: { id: 'two_books' } })
    state.armor = false
    expect((await look()).body.story.current.id).toBe('two_books')
    expect(tx.minigameSession.upsert).toHaveBeenCalledTimes(1)
  })

  it('takes a talk once, and only one somebody gives', async () => {
    Object.assign(state, { wins: 3, armor: true, reward: true })
    expect((await hear('velmor')).body.story).toMatchObject({ current: { id: 'the_pass', open: false, level: 4 }, heard: ['velmor'] })
    await hear('velmor')
    expect(tx.minigameSession.upsert).toHaveBeenCalledTimes(1)
    for (const bad of ['done', 'bonebreaker', 5, undefined]) expect((await hear(bad)).status).toBe(400)
  })

  it('keeps a talk heard before its quest', async () => {
    expect((await hear('grotmund')).body.story).toMatchObject({ done: [], heard: ['grotmund'] })
  })

  it('is for the hero\'s owner only, and pays nothing', async () => {
    Object.assign(state, { wins: 50, armor: true })
    await look()
    expect(tx.user.update).not.toHaveBeenCalled()
    expect(tx.character.update).not.toHaveBeenCalled()
    state.owner = 'somebody'
    expect((await look()).status).toBe(404)
  })
})
