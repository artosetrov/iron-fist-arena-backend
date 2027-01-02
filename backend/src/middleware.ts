import { NextRequest, NextResponse } from 'next/server'
import { checkRateLimit } from '@/lib/rate-limit'

// ── A signed-in request does not pass through here ──
// A middleware is one more function in front of the request. While this one
// matched all of /api/*, every tap that waits for the server waited for it
// too, and a fresh copy of it (there is one after a few quiet minutes, and
// several on every burst of parallel requests) cost 50–150 ms
// (docs/10_operations/PERFORMANCE.md → "The hop in front of every request").
//
// It now stands in front of two things only (`config.matcher` below):
// - the operator tools, /api/dev/*: the kill switch;
// - requests that carry no Authorization header: sign-in, guest accounts,
//   public reads, strangers. They keep the per-IP ceiling they had.
//
// A request with a token goes straight to its route, which checks the token
// and has its own limits. CORS is no longer written here at all: it is routing
// rules (src/lib/cors.ts → next.config.ts).
//
// Do not widen the matcher for a rule that can be a routing rule.

const RATE_LIMIT_WINDOW_MS = 60_000 // 1 minute
const RATE_LIMIT_MAX = 120 // requests per window

function getClientIp(request: NextRequest): string {
  const forwardedFor = request.headers.get('x-forwarded-for')
  if (!forwardedFor) return 'anon'
  return forwardedFor.split(',')[0]?.trim() || 'anon'
}

// ── Dev-route kill switch ──
// /api/dev/* are operator tools. Each one is supposed to check the caller's
// role itself, but an unauthenticated DB-mutating helper slipped through once
// (AUDIT-2026-10-13 C7). In production they are hidden entirely unless
// DEV_ROUTES_ENABLED=true; /api/dev/health stays public for uptime probes.
const DEV_ROUTES_ENABLED =
  process.env.VERCEL_ENV !== 'production' || process.env.DEV_ROUTES_ENABLED === 'true'

export async function middleware(request: NextRequest) {
  const { pathname } = request.nextUrl

  // ── Dev routes hidden in production ──
  if (!DEV_ROUTES_ENABLED && pathname.startsWith('/api/dev/') && pathname !== '/api/dev/health') {
    return NextResponse.json({ error: 'Not found' }, { status: 404 })
  }

  // ── Rate limiting ──
  const rateLimitKey = `middleware:${getClientIp(request)}`
  const result = await checkRateLimit(rateLimitKey, RATE_LIMIT_MAX, RATE_LIMIT_WINDOW_MS)

  if (!result.allowed) {
    const retryAfter = Math.max(1, Math.ceil((result.resetAt - Date.now()) / 1000))
    const res = NextResponse.json({ error: 'Too many requests' }, { status: 429 })
    res.headers.set('Retry-After', String(retryAfter))
    res.headers.set('X-RateLimit-Limit', String(result.limit))
    res.headers.set('X-RateLimit-Remaining', '0')
    res.headers.set('X-RateLimit-Reset', String(Math.ceil(result.resetAt / 1000)))
    return res
  }

  // ── Pass through ──
  const response = NextResponse.next()
  response.headers.set('X-RateLimit-Limit', String(result.limit))
  response.headers.set('X-RateLimit-Remaining', String(result.remaining))
  response.headers.set('X-RateLimit-Reset', String(Math.ceil(result.resetAt / 1000)))
  return response
}

// The two halves are held by tests/lib/middleware-matcher.test.ts, which
// walks the real route files: every /api/dev/* address matches whatever the
// request carries, and no other address matches once a token is on it.
export const config = {
  matcher: [
    '/api/dev/:path*',
    { source: '/api/:path*', missing: [{ type: 'header', key: 'authorization' }] },
  ],
}
