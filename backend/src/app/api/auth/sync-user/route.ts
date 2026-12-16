import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'

// Never echo password_hash, device_id (the guest-login secret) or role.
function publicUser(u: { id: string; email: string | null; username: string | null; gold: number; gems: number }) {
  return { id: u.id, email: u.email, username: u.username, gold: u.gold, gems: u.gems }
}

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

    const dbUser = await prisma.user.upsert({
      where: { id: user.id },
      update: {
        email,
        username,
        lastLogin: new Date(),
      },
      create: {
        id: user.id,
        email,
        username,
        authProvider: user.app_metadata?.provider ?? 'email',
      },
    })

    return NextResponse.json({ user: publicUser(dbUser) })
  } catch (error) {
    console.error('sync-user error:', error)
    return NextResponse.json(
      { error: 'Failed to sync user' },
      { status: 500 }
    )
  }
}
