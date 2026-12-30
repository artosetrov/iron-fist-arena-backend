import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

const { getAuthUser, rateLimit, prisma } = vi.hoisted(() => ({
  getAuthUser: vi.fn(),
  rateLimit: vi.fn(),
  prisma: { character: { findFirst: vi.fn() }, supportTicket: { create: vi.fn() } },
}))
vi.mock('@/lib/auth', () => ({ getAuthUser }))
vi.mock('@/lib/rate-limit', () => ({ rateLimit }))
vi.mock('@/lib/prisma', () => ({ prisma }))

import { POST } from '@/app/api/support/route'

const send = (body: unknown) =>
  POST(makeNextRequest('http://localhost/api/support', { method: 'POST', body: JSON.stringify(body) }))
const saved = () => prisma.supportTicket.create.mock.calls[0][0].data
const message = 'My sword is gone'

describe('POST /api/support', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    rateLimit.mockResolvedValue(true)
    getAuthUser.mockResolvedValue(null)
    prisma.character.findFirst.mockResolvedValue({ id: 'hero' })
    prisma.supportTicket.create.mockResolvedValue({ id: 't' })
  })

  it('takes a letter from nobody in particular, with an address', async () => {
    const res = await send({ message, reply_via: 'email', email: ' a@b.com ', character_id: 'hero' })
    expect(res.status).toBe(200)
    expect(saved()).toMatchObject({ userId: null, characterId: null, email: 'a@b.com', replyVia: 'email' })
  })

  it.each([undefined, '', 'nonsense', 'guest-1@guest.ironfist.local'])('refuses the address %s', async (email) => {
    const res = await send({ message, reply_via: 'email', email })
    expect(res.status).toBe(400)
    expect((await res.json()).code).toBe('EMAIL_REQUIRED')
    expect(prisma.supportTicket.create).not.toHaveBeenCalled()
  })

  it('answers in the game only to a player who is signed in', async () => {
    expect((await send({ message, reply_via: 'game', character_id: 'hero' })).status).toBe(401)
    getAuthUser.mockResolvedValue({ id: 'me' })
    expect((await send({ message, reply_via: 'game', character_id: 'hero' })).status).toBe(200)
    expect(prisma.character.findFirst).toHaveBeenCalledWith(expect.objectContaining({ where: { id: 'hero', userId: 'me' } }))
    expect(saved()).toMatchObject({ userId: 'me', characterId: 'hero', email: null, replyVia: 'game' })
  })

  it("does not write to another player's hero", async () => {
    getAuthUser.mockResolvedValue({ id: 'me' })
    prisma.character.findFirst.mockResolvedValue(null)
    expect((await send({ message, reply_via: 'game', character_id: 'his' })).status).toBe(404)
  })

  it('takes a letter with an address while the sign-in service is down', async () => {
    getAuthUser.mockRejectedValue(new Error('down'))
    expect((await send({ message, reply_via: 'email', email: 'a@b.com' })).status).toBe(200)
  })

  it('refuses an empty letter and a flood', async () => {
    expect((await send({ message: '   ', reply_via: 'email', email: 'a@b.com' })).status).toBe(400)
    rateLimit.mockResolvedValue(false)
    expect((await send({ message, reply_via: 'email', email: 'a@b.com' })).status).toBe(429)
  })
})
