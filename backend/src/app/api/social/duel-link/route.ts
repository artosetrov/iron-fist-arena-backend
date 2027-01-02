import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { rateLimit } from '@/lib/rate-limit'
import { isReferralCodeLike, normalizeReferralCode } from '@/lib/game/tutorial'
import { isOnline } from '@/lib/game/live-presence'
import { liveDuelsOpenForBoth } from '@/lib/game/live-flag'

/**
 * GET /api/social/duel-link?code=ABCD2345 — whose duel link this is.
 *
 * Public: the landing page (hexboundapp.com/duel/<code>) shows the hero before
 * the visitor has the game. Signed in, the answer also carries the hero's id
 * (what /pvp/match/start needs), whether the hero is the caller's own, and
 * whether the hero is in the game right now: then the duel can be fought live
 * (lib/game/live-duel.ts).
 */
export async function GET(req: NextRequest) {
  try {
    const ip = req.headers.get('x-forwarded-for')?.split(',')[0]?.trim() || 'unknown'
    if (!(await rateLimit(`duel-link:${ip}`, 30, 60_000))) {
      return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
    }

    const raw = req.nextUrl.searchParams.get('code')
    if (!isReferralCodeLike(raw)) {
      return NextResponse.json({ error: 'This duel link is not valid' }, { status: 400 })
    }

    const hero = await prisma.character.findUnique({
      where: { referralCode: normalizeReferralCode(raw as string) },
      select: {
        id: true, userId: true, characterName: true, class: true, level: true, avatar: true, maxHp: true,
        lastActiveAt: true,
      },
    })
    if (!hero) return NextResponse.json({ error: 'This duel link is not valid' }, { status: 404 })

    const card = {
      character_name: hero.characterName,
      class: hero.class,
      level: hero.level,
      avatar: hero.avatar,
    }
    const user = req.headers.get('authorization') ? await getAuthUser(req) : null
    if (!user) return NextResponse.json({ hero: card })

    return NextResponse.json({
      hero: {
        ...card, id: hero.id, max_hp: hero.maxHp, is_own: hero.userId === user.id,
        // False while live duels are shut for either of them (live-flag.ts).
        online: isOnline(hero.lastActiveAt, Date.now()) && (await liveDuelsOpenForBoth(user.id, hero.userId)),
      },
    })
  } catch (error) {
    console.error('GET /api/social/duel-link error:', error)
    return NextResponse.json({ error: 'Internal server error' }, { status: 500 })
  }
}
