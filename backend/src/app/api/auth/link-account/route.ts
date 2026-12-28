import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { publicUser } from '@/lib/public-user'
import { GUEST_EMAIL_DOMAIN } from '@/lib/game/guest-bind'

/**
 * Legacy compatibility surface.
 *
 * This route only syncs local profile fields after an already-authenticated
 * provider link flow. It is not the main guest->email/social upgrade path.
 */
export async function POST(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  try {
    const { username } = await req.json()
    // The email comes from the verified Supabase identity, never from the
    // body: a body email let any guest claim someone else's address, and the
    // real owner's first Google/Apple sign-in then hit the conflict path.
    const email = user.email

    if (!email || typeof username !== 'string' || !username.trim()) {
      return NextResponse.json(
        { error: 'A signed-in account with an email and a username are required' },
        { status: 400 }
      )
    }

    const existing = await prisma.user.findUnique({ where: { id: user.id } })
    if (!existing) {
      return NextResponse.json(
        { error: 'User not found. Create a guest account first.' },
        { status: 404 }
      )
    }

    // A guest with nothing but the address we made up for him stays a guest.
    if (email.endsWith(GUEST_EMAIL_DOMAIN)) {
      return NextResponse.json(
        { error: 'Save your progress in Settings first.' },
        { status: 400 }
      )
    }

    const emailOwner = await prisma.user.findUnique({
      where: { email },
      select: { id: true },
    })

    if (emailOwner && emailOwner.id !== user.id) {
      return NextResponse.json(
        { error: 'Email already registered with another account.' },
        { status: 409 }
      )
    }

    const dbUser = await prisma.user.update({
      where: { id: user.id },
      data: {
        email,
        username,
        authProvider: user.app_metadata?.provider ?? 'email',
        lastLogin: new Date(),
      },
    })

    return NextResponse.json({ user: publicUser(dbUser) })
  } catch (error) {
    console.error('link-account error:', error)
    return NextResponse.json(
      { error: 'Failed to link account' },
      { status: 500 }
    )
  }
}
