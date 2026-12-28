import { NextResponse } from 'next/server'

/**
 * The answer of every way in to a banned account. Before 2026-12-27 a ban let the
 * player sign in and then refused each request with a bare 401, which the game shows
 * as "You were signed out": he signed in again, and again. The game knows the code
 * and says what has happened (`SignInNotice.banned`).
 */
export function refuseBanned(user: { isBanned?: boolean | null } | null | undefined) {
  if (!user?.isBanned) return null
  return NextResponse.json(
    { error: 'This account is closed.', code: 'ACCOUNT_BANNED' },
    { status: 403 },
  )
}
