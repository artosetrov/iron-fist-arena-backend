import { describe, expect, it } from 'vitest'
import { unstable_getResponseFromNextConfig } from 'next/experimental/testing/server'
import { corsHeaderRules } from '@/lib/cors'

// The rules are run through Next's own matcher (source, `has`, the later rule
// wins), not through a copy of it written here.

const SITE = 'https://www.hexboundapp.com'
const ADMIN = 'https://admin.example.com'

/** What CORS_ORIGINS holds on the server; `{}` is "not set". */
type Env = { CORS_ORIGINS?: string }
const LISTED: Env = { CORS_ORIGINS: ADMIN }

async function answer(path: string, origin: string | null, env: Env = LISTED) {
  const response = await unstable_getResponseFromNextConfig({
    url: `https://api.test${path}`,
    nextConfig: { headers: async () => corsHeaderRules(env.CORS_ORIGINS) },
    headers: origin ? { origin } : {},
  })
  return response.headers
}

async function allowedOrigin(path: string, origin: string | null = SITE, env: Env = LISTED) {
  return (await answer(path, origin, env)).get('Access-Control-Allow-Origin')
}

describe('CORS rules of /api', () => {
  it('lets the duel page read whose link it is', async () => {
    expect(await allowedOrigin('/api/social/duel-link?code=ABCD2345')).toBe('*')
    // Even when the asker is a listed origin: a public read is public.
    expect(await allowedOrigin('/api/social/duel-link?code=ABCD2345', ADMIN)).toBe('*')
  })

  it('keeps every other route closed to origins that are not listed', async () => {
    expect(await allowedOrigin('/api/characters')).toBeNull()
    expect(await allowedOrigin('/api/social/duel-link/other')).toBeNull()
    expect(await allowedOrigin('/api/pvp/dice/resolve')).toBeNull()
  })

  it('answers a listed origin by name, on any route', async () => {
    const headers = await answer('/api/characters', ADMIN)
    expect(headers.get('Access-Control-Allow-Origin')).toBe(ADMIN)
    expect(headers.get('Vary')).toBe('Origin')
    expect(await allowedOrigin('/api/admin/users', ADMIN)).toBe(ADMIN)
  })

  it('takes every origin of a list, and none that only looks like one', async () => {
    const list = { CORS_ORIGINS: `${ADMIN}, http://localhost:3000,` }
    expect(await allowedOrigin('/api/characters', ADMIN, list)).toBe(ADMIN)
    expect(await allowedOrigin('/api/characters', 'http://localhost:3000', list)).toBe('http://localhost:3000')
    // A dot in a listed origin is a dot, and the whole header must match.
    expect(await allowedOrigin('/api/characters', 'https://adminxexample.com', list)).toBeNull()
    expect(await allowedOrigin('/api/characters', `${ADMIN}.evil.example`, list)).toBeNull()
    expect(await allowedOrigin('/api/characters', `https://evil.example/?${ADMIN}`, list)).toBeNull()
    expect(await allowedOrigin('/api/characters', 'http://localhost:30000', list)).toBeNull()
  })

  it('lets the hero page sign in and read heroes, and nothing else', async () => {
    const site = 'https://www.skargath.com'
    expect(await allowedOrigin('/api/auth/login', site)).toBe(site)
    expect(await allowedOrigin('/api/site/heroes', site)).toBe(site)
    expect(await allowedOrigin('/api/site/heroes', 'https://skargath.com')).toBe('https://skargath.com')
    expect(await allowedOrigin('/api/characters', site)).toBeNull()
    expect(await allowedOrigin('/api/user/delete', site)).toBeNull()
    expect(await allowedOrigin('/api/auth/login/other', site)).toBeNull()
  })

  it('does not let other sites use the hero page routes', async () => {
    expect(await allowedOrigin('/api/auth/login', 'https://skargath.com.evil.example')).toBeNull()
    expect(await allowedOrigin('/api/auth/login', 'https://wwwxskargath.com')).toBeNull()
    expect(await allowedOrigin('/api/site/heroes', 'https://evil.example')).toBeNull()
  })

  it('gives the native app, which sends no Origin, no origin back', async () => {
    expect(await allowedOrigin('/api/characters', null)).toBeNull()
  })

  it('names the methods and headers on every answer', async () => {
    for (const origin of [null, SITE, ADMIN]) {
      const headers = await answer('/api/characters', origin)
      expect(headers.get('Access-Control-Allow-Methods')).toBe('GET, POST, PUT, PATCH, DELETE, OPTIONS')
      expect(headers.get('Access-Control-Allow-Headers')).toBe('Content-Type, Authorization')
      expect(headers.get('Access-Control-Max-Age')).toBe('86400')
    }
  })

  it('lets everyone in when no list is set', async () => {
    expect(await allowedOrigin('/api/characters', SITE, {})).toBe('*')
    expect(await allowedOrigin('/api/characters', null, {})).toBe('*')
    expect(await allowedOrigin('/api/characters', SITE, { CORS_ORIGINS: '' })).toBe('*')
  })

  it('lets nobody in when the list is set and empty of origins', async () => {
    expect(await allowedOrigin('/api/characters', SITE, { CORS_ORIGINS: ' , ' })).toBeNull()
  })

  it('touches nothing outside /api', async () => {
    for (const path of ['/', '/apix/characters']) {
      for (const env of [LISTED, {}]) {
        const set = [...(await answer(path, ADMIN, env)).keys()]
        expect(set.filter((key) => key.startsWith('access-control') || key === 'vary'), path).toEqual([])
      }
    }
  })

  it('is what next.config.ts serves', async () => {
    const config = (await import('../../next.config')).default
    expect(await config.headers!()).toEqual(corsHeaderRules(process.env.CORS_ORIGINS))
  })
})
