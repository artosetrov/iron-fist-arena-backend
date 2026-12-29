import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { NextRequest } from 'next/server'

vi.mock('@/lib/rate-limit', () => ({
  checkRateLimit: async () => ({ allowed: true, limit: 120, remaining: 119, resetAt: Date.now() + 60_000 }),
}))

const SITE = 'https://www.hexboundapp.com'

async function allowedOrigin(path: string, origin = SITE) {
  const { middleware } = await import('@/middleware')
  const response = await middleware(new NextRequest(`https://api.test${path}`, { headers: { origin } }))
  return response.headers.get('Access-Control-Allow-Origin')
}

describe('middleware CORS', () => {
  beforeEach(() => {
    vi.resetModules()
    vi.stubEnv('CORS_ORIGINS', 'https://admin.example.com')
  })
  afterEach(() => vi.unstubAllEnvs())

  it('lets the duel page read whose link it is', async () => {
    expect(await allowedOrigin('/api/social/duel-link?code=ABCD2345')).toBe('*')
  })

  it('keeps every other route closed to origins that are not listed', async () => {
    expect(await allowedOrigin('/api/characters')).toBeNull()
    expect(await allowedOrigin('/api/social/duel-link/other')).toBeNull()
  })

  it('lets the hero page sign in and read heroes, and nothing else', async () => {
    const site = 'https://www.skargath.com'
    expect(await allowedOrigin('/api/auth/login', site)).toBe(site)
    expect(await allowedOrigin('/api/site/heroes', site)).toBe(site)
    expect(await allowedOrigin('/api/characters', site)).toBeNull()
    expect(await allowedOrigin('/api/user/delete', site)).toBeNull()
  })

  it('does not let other sites use the hero page routes', async () => {
    expect(await allowedOrigin('/api/auth/login', 'https://skargath.com.evil.example')).toBeNull()
    expect(await allowedOrigin('/api/site/heroes', 'https://evil.example')).toBeNull()
  })
})
