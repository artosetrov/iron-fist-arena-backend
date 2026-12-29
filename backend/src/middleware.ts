import { NextRequest, NextResponse } from 'next/server'
import { checkRateLimit } from '@/lib/rate-limit'

// ── CORS allowed origins ──
// Set CORS_ORIGINS env var to a comma-separated list of allowed origins.
// Falls back to '*' for local development.
const ALLOWED_ORIGINS = process.env.CORS_ORIGINS
  ? process.env.CORS_ORIGINS.split(',').map(o => o.trim())
  : null

const RATE_LIMIT_WINDOW_MS = 60_000 // 1 minute
const RATE_LIMIT_MAX = 120 // requests per window

function applyCorsHeaders(res: NextResponse, origin: string | null, pathname: string): NextResponse {
  // If CORS_ORIGINS is configured, only allow listed origins.
  // Otherwise fall back to '*' (safe for mobile-only API in dev).
  if (ALLOWED_ORIGINS && !PUBLIC_READ_PATHS.has(pathname)) {
    const isSite = SITE_PATHS.has(pathname) && SITE_ORIGINS.has(origin ?? '')
    if (origin && (isSite || ALLOWED_ORIGINS.includes(origin))) {
      res.headers.set('Access-Control-Allow-Origin', origin)
      res.headers.set('Vary', 'Origin')
    }
    // If origin doesn't match, don't set the header — browser will block
  } else {
    res.headers.set('Access-Control-Allow-Origin', '*')
  }
  res.headers.set('Access-Control-Allow-Methods', 'GET, POST, PUT, PATCH, DELETE, OPTIONS')
  res.headers.set('Access-Control-Allow-Headers', 'Content-Type, Authorization')
  res.headers.set('Access-Control-Max-Age', '86400')
  return res
}

// ── Public reads ──
// What the landing page (hexboundapp.com/duel/<code>) asks from the browser.
// No cookies, no token, nothing private: any site may read it, whatever
// CORS_ORIGINS says.
const PUBLIC_READ_PATHS = new Set(['/api/social/duel-link'])

// ── The player's page on the site ──
// skargath.com/hero signs the player in and shows his heroes. Only these two
// routes, only from the game's own address; the token travels in a header, no
// cookies are involved.
const SITE_ORIGINS = new Set(['https://www.skargath.com', 'https://skargath.com'])
const SITE_PATHS = new Set(['/api/auth/login', '/api/site/heroes'])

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
  const origin = request.headers.get('origin')
  const { pathname } = request.nextUrl

  // ── Preflight ──
  if (request.method === 'OPTIONS') {
    const res = new NextResponse(null, { status: 204 })
    return applyCorsHeaders(res, origin, pathname)
  }

  // ── Dev routes hidden in production ──
  if (!DEV_ROUTES_ENABLED && pathname.startsWith('/api/dev/') && pathname !== '/api/dev/health') {
    const res = NextResponse.json({ error: 'Not found' }, { status: 404 })
    return applyCorsHeaders(res, origin, pathname)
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
    return applyCorsHeaders(res, origin, pathname)
  }

  // ── Pass through ──
  const response = NextResponse.next()
  response.headers.set('X-RateLimit-Limit', String(result.limit))
  response.headers.set('X-RateLimit-Remaining', String(result.remaining))
  response.headers.set('X-RateLimit-Reset', String(Math.ceil(result.resetAt / 1000)))

  return applyCorsHeaders(response, origin, pathname)
}

export const config = {
  matcher: '/api/:path*',
}
