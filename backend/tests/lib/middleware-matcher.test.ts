import { readdirSync, statSync } from 'node:fs'
import path from 'node:path'
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { NextRequest } from 'next/server'
import { unstable_doesMiddlewareMatch } from 'next/experimental/testing/server'

const limiter = vi.hoisted(() => ({ allowed: true }))
vi.mock('@/lib/rate-limit', () => ({
  checkRateLimit: async () => ({
    allowed: limiter.allowed,
    limit: 120,
    remaining: limiter.allowed ? 119 : 0,
    resetAt: Date.now() + 60_000,
  }),
}))

const API_DIR = path.resolve(__dirname, '../../src/app/api')

/** Every address the API serves, a sample value standing in each `[param]`. */
function servedPaths(dir = API_DIR, prefix = '/api'): string[] {
  const found: string[] = []
  for (const name of readdirSync(dir)) {
    const full = path.join(dir, name)
    if (statSync(full).isDirectory()) {
      const segment = name.startsWith('[...') ? 'a/b' : name.startsWith('[') ? 'abc-123' : name
      found.push(...servedPaths(full, `${prefix}/${segment}`))
    } else if (name === 'route.ts') {
      found.push(prefix)
    }
  }
  return found
}

async function load() {
  return import('@/middleware')
}

async function passes(pathname: string, method = 'GET') {
  const { middleware } = await load()
  return middleware(new NextRequest(`https://api.test${pathname}`, { method }))
}

const TOKEN = { authorization: 'Bearer some.signed.token' }

describe('middleware: the operator tools and the callers without a token', () => {
  beforeEach(() => {
    vi.resetModules()
    limiter.allowed = true
  })
  afterEach(() => vi.unstubAllEnvs())

  it('stands in front of every /api/dev route, and of no other route once a token is on the request', async () => {
    const { config } = await load()
    const paths = servedPaths()
    const dev = paths.filter((p) => p.startsWith('/api/dev/'))
    // The walk found the routes: the checks below are not passing on an empty list.
    expect(dev).toContain('/api/dev/health')
    expect(dev.length).toBeGreaterThanOrEqual(5)
    expect(paths.length).toBeGreaterThan(200)

    for (const p of paths) {
      const url = `https://api.test${p}`
      expect(unstable_doesMiddlewareMatch({ config, url, headers: TOKEN }), `${p} with a token`).toBe(p.startsWith('/api/dev/'))
      expect(unstable_doesMiddlewareMatch({ config, url }), `${p} without one`).toBe(true)
    }
  })

  it('catches a dev address however it is written, token or not', async () => {
    const { config } = await load()
    for (const p of [
      '/api/dev/stats',
      '/api/dev/stats/',
      '/api/dev/stats?x=1',
      '/api/dev/stats/deeper/still',
      '/api/dev/not-written-yet',
      '/api/dev/health',
      '/api/dev',
    ]) {
      const url = `https://api.test${p}`
      expect(unstable_doesMiddlewareMatch({ config, url, headers: TOKEN }), p).toBe(true)
      expect(unstable_doesMiddlewareMatch({ config, url }), p).toBe(true)
    }
    for (const p of ['/api/developer', '/api/devx/stats', '/api/characters', '/api/game/init']) {
      expect(unstable_doesMiddlewareMatch({ config, url: `https://api.test${p}`, headers: TOKEN }), p).toBe(false)
    }
  })

  it('counts a caller whose Authorization header is there and empty as one without a token', async () => {
    const { config } = await load()
    const url = 'https://api.test/api/characters'
    expect(unstable_doesMiddlewareMatch({ config, url, headers: { authorization: '' } })).toBe(true)
    // Any value at all is a token to the matcher; the route decides whether it is a good one.
    expect(unstable_doesMiddlewareMatch({ config, url, headers: { authorization: 'anything' } })).toBe(false)
  })

  it('leaves everything outside /api alone', async () => {
    const { config } = await load()
    for (const p of ['/', '/apix/characters', '/favicon.ico']) {
      expect(unstable_doesMiddlewareMatch({ config, url: `https://api.test${p}` }), p).toBe(false)
    }
  })

  it('hides the operator tools in production, health aside', async () => {
    vi.stubEnv('VERCEL_ENV', 'production')
    vi.stubEnv('DEV_ROUTES_ENABLED', '')
    for (const p of ['/api/dev/stats', '/api/dev/balance', '/api/dev/tests', '/api/dev/auth-test', '/api/dev/not-written-yet', '/api/dev/health/']) {
      for (const method of ['GET', 'POST', 'OPTIONS']) {
        const response = await passes(p, method)
        expect(response.status, `${method} ${p}`).toBe(404)
        expect(await response.json()).toEqual({ error: 'Not found' })
      }
    }
    const health = await passes('/api/dev/health')
    expect(health.status).toBe(200)
    expect(health.headers.get('x-middleware-next')).toBe('1')
  })

  it('opens them in production only by the switch', async () => {
    vi.stubEnv('VERCEL_ENV', 'production')
    vi.stubEnv('DEV_ROUTES_ENABLED', 'true')
    expect((await passes('/api/dev/stats')).headers.get('x-middleware-next')).toBe('1')
  })

  it('leaves them open outside production', async () => {
    vi.stubEnv('VERCEL_ENV', 'preview')
    vi.stubEnv('DEV_ROUTES_ENABLED', '')
    expect((await passes('/api/dev/stats')).headers.get('x-middleware-next')).toBe('1')
  })

  it('still counts the callers it stands in front of', async () => {
    vi.stubEnv('VERCEL_ENV', 'production')
    const open = await passes('/api/auth/guest', 'POST')
    expect(open.headers.get('x-middleware-next')).toBe('1')
    expect(open.headers.get('X-RateLimit-Limit')).toBe('120')
    expect(open.headers.get('X-RateLimit-Remaining')).toBe('119')

    limiter.allowed = false
    const shut = await passes('/api/auth/guest', 'POST')
    expect(shut.status).toBe(429)
    expect(shut.headers.get('Retry-After')).toBeTruthy()
    expect(await shut.json()).toEqual({ error: 'Too many requests' })
  })
})
