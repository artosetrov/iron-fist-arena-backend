import { beforeEach, describe, expect, it, vi } from 'vitest'
import { NextRequest } from 'next/server'

const { getUserMock } = vi.hoisted(() => ({ getUserMock: vi.fn() }))

vi.mock('@supabase/supabase-js', () => ({
  createClient: () => ({ auth: { getUser: getUserMock } }),
}))
vi.mock('@/lib/prisma', () => ({ prisma: { user: { findUnique: vi.fn(async () => ({ isBanned: false })) } } }))
vi.mock('@/lib/cache', () => ({ cacheGet: vi.fn(async () => false), cacheSet: vi.fn(), cacheDelete: vi.fn() }))

import { AuthServiceUnavailableError, getAuthUser } from '@/lib/auth'

function req(token: string) {
  return new NextRequest('http://localhost/api/x', { headers: { authorization: `Bearer ${token}` } })
}

describe('getAuthUser', () => {
  beforeEach(() => getUserMock.mockReset())

  it('returns null for a token Supabase rejects', async () => {
    getUserMock.mockResolvedValue({ data: { user: null }, error: { name: 'AuthApiError', status: 401, message: 'invalid JWT' } })
    await expect(getAuthUser(req('bad-1'))).resolves.toBeNull()
  })

  it('throws, instead of answering 401, when Supabase is down', async () => {
    getUserMock.mockResolvedValue({ data: { user: null }, error: { name: 'AuthRetryableFetchError', message: 'fetch failed' } })
    await expect(getAuthUser(req('tok-2'))).rejects.toBeInstanceOf(AuthServiceUnavailableError)

    getUserMock.mockResolvedValue({ data: { user: null }, error: { name: 'AuthApiError', status: 503, message: 'unavailable' } })
    await expect(getAuthUser(req('tok-3'))).rejects.toBeInstanceOf(AuthServiceUnavailableError)
  })
})
