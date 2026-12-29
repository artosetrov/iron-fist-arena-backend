import { NextRequest, NextResponse } from 'next/server'
import { createClient } from '@supabase/supabase-js'
import { prisma } from '@/lib/prisma'
import type { AdminRole } from '@/lib/auth'

const ALLOWED_ROLES: AdminRole[] = ['admin', 'moderator', 'developer']

/** Only the game's own site may hand a session over. */
const SITE_ORIGINS = ['https://www.skargath.com', 'https://skargath.com']

/**
 * POST /api/auth/site — "Admin hall" on skargath.com/hero.
 *
 * The site sends the session it has just signed in as a form field (never in
 * the address, where it would stay in history and logs). The token is checked
 * with Supabase and the role in the database, exactly as /api/auth/login does,
 * and becomes the same cookie. Anything wrong ends on the ordinary login page.
 */
export async function POST(request: NextRequest) {
  const login = NextResponse.redirect(new URL('/login', request.url), 303)
  try {
    if (!SITE_ORIGINS.includes(request.headers.get('origin') ?? '')) return login

    const token = (await request.formData()).get('token')
    if (typeof token !== 'string' || !token || token.length > 4096) return login

    const supabase = createClient(
      process.env.NEXT_PUBLIC_SUPABASE_URL!,
      process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY!,
      { auth: { autoRefreshToken: false, persistSession: false } }
    )
    const { data: { user }, error } = await supabase.auth.getUser(token)
    if (error || !user) return login

    const dbUser = await prisma.user.findUnique({ where: { id: user.id }, select: { role: true } })
    if (!dbUser || !ALLOWED_ROLES.includes(dbUser.role as AdminRole)) return login

    const response = NextResponse.redirect(new URL('/', request.url), 303)
    response.cookies.set('admin-token', token, {
      httpOnly: true,
      secure: process.env.NODE_ENV === 'production',
      sameSite: 'lax',
      path: '/',
      maxAge: 60 * 60 * 24 * 7,
    })
    return response
  } catch (err) {
    console.error('site sign-in error:', err)
    return login
  }
}
