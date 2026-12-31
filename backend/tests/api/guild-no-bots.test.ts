import { beforeEach, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

/** No bots in the guild (Art, 2026-12-30), old requests and letters to them included. */
const { prismaMock } = vi.hoisted(() => ({
  prismaMock: {
    character: { findUnique: vi.fn(), findMany: vi.fn() },
    friendship: { findMany: vi.fn() },
    directMessage: { findMany: vi.fn() },
  },
}))
vi.mock('@/lib/auth', () => ({ getAuthUser: vi.fn(async () => ({ id: 'ann-user' })) }))
vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))

import { GET as friends } from '@/app/api/social/friends/route'
import { GET as messages } from '@/app/api/social/messages/route'

const bot = { id: 'bot', characterName: 'Rattling Tom', user: { authProvider: 'bot' } }
const bad = { id: 'bad', characterName: 'Bad', user: { authProvider: 'google' } }
const old = { id: 'old', characterName: 'Old', user: { authProvider: null } }
const at = new Date('2026-12-24T18:00:00Z')
const get = async (route: typeof friends, path: string) =>
  (await route(makeNextRequest(`http://localhost/api/social/${path}?character_id=ann`))).json()

beforeEach(() => {
  vi.clearAllMocks()
  prismaMock.character.findUnique.mockResolvedValue({ id: 'ann', userId: 'ann-user' })
})

it('lists living allies and requests only, and counts only them', async () => {
  prismaMock.friendship.findMany.mockImplementation(async ({ where }) => {
    if (where.status === 'blocked') return []
    if (where.userId) {
      return [
        { id: 'f1', status: 'pending', createdAt: at, friend: bot },
        { id: 'f2', status: 'pending', createdAt: at, friend: bad },
        { id: 'f3', status: 'accepted', createdAt: at, friend: bot },
      ]
    }
    return [
      { id: 'f4', status: 'accepted', createdAt: at, user: old },
      { id: 'f5', status: 'pending', createdAt: at, user: bot },
    ]
  })
  const body = await get(friends, 'friends')
  expect(body.outgoingRequests.map((r: { id: string }) => r.id)).toEqual(['bad'])
  expect(body.incomingRequests).toEqual([])
  expect(body.friends).toEqual([{ id: 'old', characterName: 'Old', friendshipId: 'f4' }])
  expect(body.count).toBe(1)
  expect(JSON.stringify(body)).not.toContain('authProvider')
})

it('leaves letters to bots out of the conversations', async () => {
  const letter = (receiverId: string) => ({ senderId: 'ann', receiverId, content: 'gg', isRead: false, createdAt: at })
  prismaMock.directMessage.findMany.mockResolvedValue([letter('bot'), letter('bad'), letter('old')])
  prismaMock.character.findMany.mockResolvedValue([bot, bad, old])
  const body = await get(messages, 'messages')
  expect(body.conversations.map((c: { otherCharacter: { id: string } }) => c.otherCharacter.id)).toEqual(['bad', 'old'])
  expect(JSON.stringify(body)).not.toContain('authProvider')
})
