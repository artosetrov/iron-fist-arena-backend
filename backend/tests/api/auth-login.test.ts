import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

const {
  mockCreateAdminClient,
  mockRateLimit,
  prismaMock,
  supabaseClientMock,
} = vi.hoisted(() => {
  const supabaseClientMock = {
    auth: {
      signInWithPassword: vi.fn(),
      admin: {
        updateUserById: vi.fn(),
      },
    },
  }

  return {
    mockCreateAdminClient: vi.fn(() => supabaseClientMock),
    mockRateLimit: vi.fn(() => true),
    prismaMock: {
      user: {
        findFirst: vi.fn(),
        findUnique: vi.fn(),
        create: vi.fn(),
        update: vi.fn(),
      },
    },
    supabaseClientMock,
  }
})

vi.mock('@/lib/supabase/server', () => ({
  createAdminClient: mockCreateAdminClient,
}))

vi.mock('@/lib/prisma', () => ({
  prisma: prismaMock,
}))

vi.mock('@/lib/rate-limit', () => ({
  rateLimit: mockRateLimit,
}))

import { POST } from '@/app/api/auth/login/route'

describe('POST /api/auth/login', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    prismaMock.user.findUnique.mockResolvedValue({ id: 'user-1' })
  })

  it('returns 400 when email is missing', async () => {
    mockRateLimit.mockResolvedValue(true)

    const response = await POST(
      makeNextRequest('http://localhost/api/auth/login', {
        method: 'POST',
        body: JSON.stringify({ password: 'test123' }),
      }),
    )

    expect(response.status).toBe(400)
    await expect(response.json()).resolves.toMatchObject({
      error: 'email and password are required',
    })
  })

  it('returns 400 when password is missing', async () => {
    mockRateLimit.mockResolvedValue(true)

    const response = await POST(
      makeNextRequest('http://localhost/api/auth/login', {
        method: 'POST',
        body: JSON.stringify({ email: 'user@example.com' }),
      }),
    )

    expect(response.status).toBe(400)
    await expect(response.json()).resolves.toMatchObject({
      error: 'email and password are required',
    })
  })

  it('returns 429 when rate limited', async () => {
    mockRateLimit.mockResolvedValue(false)

    const response = await POST(
      makeNextRequest('http://localhost/api/auth/login', {
        method: 'POST',
        body: JSON.stringify({ email: 'user@example.com', password: 'test123' }),
      }),
    )

    expect(response.status).toBe(429)
    await expect(response.json()).resolves.toMatchObject({
      error: 'Too many requests. Please try again later.',
    })
  })

  it('returns 401 when Supabase rejects credentials', async () => {
    mockRateLimit.mockResolvedValue(true)
    const supabaseClient = mockCreateAdminClient()
    supabaseClient.auth.signInWithPassword.mockResolvedValue({
      data: { session: null },
      error: { message: 'Invalid login credentials' },
    })

    const response = await POST(
      makeNextRequest('http://localhost/api/auth/login', {
        method: 'POST',
        body: JSON.stringify({ email: 'user@example.com', password: 'wrong' }),
      }),
    )

    expect(response.status).toBe(401)
    await expect(response.json()).resolves.toMatchObject({
      error: 'Invalid login credentials',
    })
  })

  it('returns 200 with tokens on successful login', async () => {
    mockRateLimit.mockResolvedValue(true)

    const supabaseClient = mockCreateAdminClient()
    supabaseClient.auth.signInWithPassword.mockResolvedValue({
      data: {
        session: {
          access_token: 'access-token-123',
          refresh_token: 'refresh-token-456',
          expires_in: 3600,
        },
        user: {
          id: 'user-1',
          email: 'user@example.com',
          role: 'authenticated',
        },
      },
      error: null,
    })

    prismaMock.user.update.mockResolvedValue({
      id: 'user-1',
      email: 'user@example.com',
      username: 'user',
      authProvider: 'email',
      lastLogin: new Date(),
    })

    const response = await POST(
      makeNextRequest('http://localhost/api/auth/login', {
        method: 'POST',
        body: JSON.stringify({ email: 'user@example.com', password: 'test123' }),
      }),
    )

    expect(response.status).toBe(200)
    await expect(response.json()).resolves.toMatchObject({
      access_token: 'access-token-123',
      refresh_token: 'refresh-token-456',
      expires_in: 3600,
      user: {
        id: 'user-1',
        email: 'user@example.com',
        role: 'authenticated',
      },
    })
    expect(prismaMock.user.update).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { id: 'user-1' },
        data: { lastLogin: expect.any(Date) },
      }),
    )
  })

  it('auto-confirms unverified email and retries login', async () => {
    mockRateLimit.mockResolvedValue(true)

    const supabaseClient = mockCreateAdminClient()
    supabaseClient.auth.signInWithPassword
      .mockResolvedValueOnce({
        data: { session: null },
        error: { message: 'Email not confirmed' },
      })
      .mockResolvedValueOnce({
        data: {
          session: {
            access_token: 'access-token-123',
            refresh_token: 'refresh-token-456',
            expires_in: 3600,
          },
          user: {
            id: 'user-1',
            email: 'user@example.com',
            role: 'authenticated',
          },
        },
        error: null,
      })

    prismaMock.user.findFirst.mockResolvedValue({
      id: 'user-1',
      email: 'user@example.com',
    })

    supabaseClient.auth.admin.updateUserById.mockResolvedValue({
      user: { id: 'user-1', email: 'user@example.com' },
    })

    prismaMock.user.update.mockResolvedValue({
      id: 'user-1',
      email: 'user@example.com',
      username: 'user',
      authProvider: 'email',
      lastLogin: new Date(),
    })

    const response = await POST(
      makeNextRequest('http://localhost/api/auth/login', {
        method: 'POST',
        body: JSON.stringify({ email: 'user@example.com', password: 'test123' }),
      }),
    )

    expect(response.status).toBe(200)
    expect(supabaseClient.auth.admin.updateUserById).toHaveBeenCalledWith('user-1', {
      email_confirm: true,
    })
    expect(supabaseClient.auth.signInWithPassword).toHaveBeenCalledTimes(2)
  })

  it('returns 409 when login would need to create a local row but the email already belongs to another user row', async () => {
    mockRateLimit.mockResolvedValue(true)

    const supabaseClient = mockCreateAdminClient()
    supabaseClient.auth.signInWithPassword.mockResolvedValue({
      data: {
        session: {
          access_token: 'access-token-123',
          refresh_token: 'refresh-token-456',
          expires_in: 3600,
        },
        user: {
          id: 'user-2',
          email: 'user@example.com',
          role: 'authenticated',
        },
      },
      error: null,
    })

    prismaMock.user.findUnique.mockResolvedValue(null)
    prismaMock.user.findFirst.mockResolvedValue({ id: 'other-user' })

    const response = await POST(
      makeNextRequest('http://localhost/api/auth/login', {
        method: 'POST',
        body: JSON.stringify({ email: 'user@example.com', password: 'test123' }),
      }),
    )

    expect(response.status).toBe(409)
    await expect(response.json()).resolves.toMatchObject({
      error: 'Email already registered with another account.',
    })
    expect(prismaMock.user.create).not.toHaveBeenCalled()
  })

  it('returns 500 when login needs to initialize a missing local user row and creation fails', async () => {
    mockRateLimit.mockResolvedValue(true)

    const supabaseClient = mockCreateAdminClient()
    supabaseClient.auth.signInWithPassword.mockResolvedValue({
      data: {
        session: {
          access_token: 'access-token-123',
          refresh_token: 'refresh-token-456',
          expires_in: 3600,
        },
        user: {
          id: 'user-2',
          email: 'user@example.com',
          role: 'authenticated',
        },
      },
      error: null,
    })

    prismaMock.user.findUnique.mockResolvedValue(null)
    prismaMock.user.findFirst.mockResolvedValue(null)
    prismaMock.user.create.mockRejectedValueOnce(new Error('db create failed'))

    const response = await POST(
      makeNextRequest('http://localhost/api/auth/login', {
        method: 'POST',
        body: JSON.stringify({ email: 'user@example.com', password: 'test123' }),
      }),
    )

    expect(response.status).toBe(500)
    await expect(response.json()).resolves.toMatchObject({
      error: 'Failed to initialize account',
    })
  })

  it('creates the missing local user row on successful login when auth succeeds but no local row exists yet', async () => {
    mockRateLimit.mockResolvedValue(true)

    const supabaseClient = mockCreateAdminClient()
    supabaseClient.auth.signInWithPassword.mockResolvedValue({
      data: {
        session: {
          access_token: 'access-token-123',
          refresh_token: 'refresh-token-456',
          expires_in: 3600,
        },
        user: {
          id: 'user-2',
          email: 'user@example.com',
          role: 'authenticated',
        },
      },
      error: null,
    })

    prismaMock.user.findUnique.mockResolvedValue(null)
    prismaMock.user.findFirst.mockResolvedValue(null)
    prismaMock.user.create.mockResolvedValue({
      id: 'user-2',
      email: 'user@example.com',
      username: 'user',
      authProvider: 'email',
      lastLogin: new Date(),
    })

    const response = await POST(
      makeNextRequest('http://localhost/api/auth/login', {
        method: 'POST',
        body: JSON.stringify({ email: 'user@example.com', password: 'test123' }),
      }),
    )

    expect(response.status).toBe(200)
    expect(prismaMock.user.create).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({
          id: 'user-2',
          email: 'user@example.com',
          username: 'user',
          authProvider: 'email',
          lastLogin: expect.any(Date),
        }),
      }),
    )
  })

  it('says that the account is banned instead of letting it in', async () => {
    mockRateLimit.mockResolvedValue(true)
    supabaseClientMock.auth.signInWithPassword.mockResolvedValue({
      data: { session: { access_token: 'a', refresh_token: 'r', expires_in: 1 }, user: { id: 'user-1', email: 'a@b.co' } },
      error: null,
    })
    prismaMock.user.findUnique.mockResolvedValue({ id: 'user-1', isBanned: true })

    const response = await POST(
      makeNextRequest('http://localhost/api/auth/login', {
        method: 'POST',
        body: JSON.stringify({ email: 'a@b.co', password: 'test123' }),
      }),
    )

    expect(response.status).toBe(403)
    await expect(response.json()).resolves.toMatchObject({ code: 'ACCOUNT_BANNED' })
    expect(prismaMock.user.update).not.toHaveBeenCalled()
  })
})
