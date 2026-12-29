import type { NextConfig } from 'next'

// ── Who may read the API from a browser ──
// The game is a native app and never asks. These rules are for the pages that
// do: the admin panel, the duel page and the player's page on the site.
//
// They are routing rules (next.config.ts → headers()), not code on the path of
// a request. Until 2026-12-29 middleware.ts wrote the same headers, and to do
// it stood as one more function in front of every /api/* request
// (docs/10_operations/PERFORMANCE.md → "The hop in front of every request").
//
// CORS_ORIGINS is read when the project is built: a change to it takes a
// redeploy, as any environment change on Vercel does.

type HeaderRules = Awaited<ReturnType<NonNullable<NextConfig['headers']>>>

const API = '/api/:path*'

// ── Public reads ──
// What the landing page (hexboundapp.com/duel/<code>) asks from the browser.
// No cookies, no token, nothing private: any site may read it, whatever
// CORS_ORIGINS says.
export const PUBLIC_READ_PATHS = ['/api/social/duel-link']

// ── The player's page on the site ──
// skargath.com/hero signs the player in and shows his heroes. Only these two
// routes, only from the game's own address; the token travels in a header, no
// cookies are involved.
export const SITE_ORIGINS = ['https://www.skargath.com', 'https://skargath.com']
export const SITE_PATHS = ['/api/auth/login', '/api/site/heroes']

const ALWAYS = [
  { key: 'Access-Control-Allow-Methods', value: 'GET, POST, PUT, PATCH, DELETE, OPTIONS' },
  { key: 'Access-Control-Allow-Headers', value: 'Content-Type, Authorization' },
  { key: 'Access-Control-Max-Age', value: '86400' },
]

const ANYONE = [{ key: 'Access-Control-Allow-Origin', value: '*' }]

/** The request came from exactly this origin. `has` values are regular
 *  expressions matched against the whole header, so the origin is escaped:
 *  a dot must not stand for any character. */
function from(origin: string) {
  return { type: 'header' as const, key: 'origin', value: origin.replace(/[.*+?^${}()|[\]\\]/g, '\\$&') }
}

function answerTo(origin: string) {
  return [
    { key: 'Access-Control-Allow-Origin', value: origin },
    { key: 'Vary', value: 'Origin' },
  ]
}

/**
 * The CORS headers of /api/*, as rules for next.config.ts.
 *
 * With CORS_ORIGINS unset every origin is let in ('*'): local development, and
 * safe for an API whose callers carry a token and no cookies. With it set, an
 * origin is answered by name only when it is listed, or when it is the site
 * asking one of its two routes; any other origin gets no
 * Access-Control-Allow-Origin and the browser blocks the read.
 *
 * Where two rules set the same header the later one wins, so the order below
 * is part of the logic: the public reads come last.
 */
export function corsHeaderRules(corsOrigins: string | undefined): HeaderRules {
  const rules: HeaderRules = [{ source: API, headers: ALWAYS }]

  if (!corsOrigins) return [...rules, { source: API, headers: ANYONE }]

  const listed = corsOrigins.split(',').map((o) => o.trim()).filter(Boolean)
  for (const origin of listed) {
    rules.push({ source: API, has: [from(origin)], headers: answerTo(origin) })
  }
  for (const path of SITE_PATHS) {
    for (const origin of SITE_ORIGINS) {
      rules.push({ source: path, has: [from(origin)], headers: answerTo(origin) })
    }
  }
  for (const path of PUBLIC_READ_PATHS) {
    rules.push({ source: path, headers: ANYONE })
  }
  return rules
}
