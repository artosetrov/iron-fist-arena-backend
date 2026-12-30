import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { GUEST_EMAIL_DOMAIN } from '@/lib/game/guest-bind'
import { prisma } from '@/lib/prisma'
import { rateLimit } from '@/lib/rate-limit'

const MESSAGE_MIN = 5
const MESSAGE_MAX = 2000
const EMAIL = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/

const text = (value: unknown, max: number): string | null =>
  typeof value === 'string' && value.trim() ? value.trim().slice(0, max) : null

/**
 * POST /api/support
 * Body: { message, reply_via: 'email' | 'game', email?, character_id?, language?, app_version?, device? }
 *
 * A letter to support; the admin panel answers it (/support). Open to people
 * who are not signed in, the ones who cannot sign in most of all: they leave
 * an address. An answer in the game goes to a hero's Messages, so it needs the
 * hero's owner.
 */
export async function POST(req: NextRequest) {
  try {
    const ip = req.headers.get('x-forwarded-for')?.split(',')[0]?.trim() || 'unknown'
    if (!(await rateLimit(`support:${ip}`, 5, 60 * 60_000))) {
      return NextResponse.json({ error: 'Too many requests. Please try again later.' }, { status: 429 })
    }

    const body = (await req.json().catch(() => null)) as Record<string, unknown> | null
    const message = text(body?.message, MESSAGE_MAX)
    if (!body || !message || message.length < MESSAGE_MIN) {
      return NextResponse.json({ error: 'message is required', code: 'MESSAGE_REQUIRED' }, { status: 400 })
    }
    const replyVia = body.reply_via
    if (replyVia !== 'email' && replyVia !== 'game') {
      return NextResponse.json({ error: 'reply_via must be email or game' }, { status: 400 })
    }

    // An expired session, a ban or a sign-in service that is down must not
    // stop a letter that has an address on it.
    const user = await getAuthUser(req).catch(() => null)
    if (replyVia === 'game' && !user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

    const email = typeof body.email === 'string' ? body.email.trim() : ''
    if (replyVia === 'email' && (email.length > 254 || !EMAIL.test(email) || email.toLowerCase().endsWith(GUEST_EMAIL_DOMAIN))) {
      return NextResponse.json({ error: 'A valid email is required', code: 'EMAIL_REQUIRED' }, { status: 400 })
    }

    const characterId = text(body.character_id, 64)
    const hero = user && characterId
      ? await prisma.character.findFirst({ where: { id: characterId, userId: user.id }, select: { id: true } })
      : null
    if (replyVia === 'game' && !hero) {
      return NextResponse.json({ error: 'Character not found' }, { status: 404 })
    }

    await prisma.supportTicket.create({
      data: {
        userId: user?.id ?? null,
        characterId: hero?.id ?? null,
        message,
        replyVia,
        email: replyVia === 'email' ? email : null,
        language: body.language === 'ru' ? 'ru' : 'en',
        appVersion: text(body.app_version, 40),
        device: text(body.device, 80),
      },
      select: { id: true },
    })
    return NextResponse.json({ sent: true })
  } catch (error) {
    console.error('support error:', error instanceof Error ? error.message : 'unknown')
    return NextResponse.json({ error: 'Failed to send the message' }, { status: 500 })
  }
}
