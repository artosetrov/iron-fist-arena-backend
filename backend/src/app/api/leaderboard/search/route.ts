import { NextRequest, NextResponse } from 'next/server'
import { prisma } from '@/lib/prisma'
import { isBotAccount, OWNER_KIND } from '@/lib/game/arena-bots'
import { rateLimit } from '@/lib/rate-limit'

export async function GET(req: NextRequest) {
  try {
    const ip = req.headers.get('x-forwarded-for')?.split(',')[0].trim() || 'unknown'
    if (!(await rateLimit(`leaderboard-search:${ip}`, 20, 60_000))) {
      return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
    }

    const query = req.nextUrl.searchParams.get('q')?.trim()
    if (!query || query.length < 2) {
      return NextResponse.json({ results: [] })
    }

    // Limit query length to prevent abuse
    const sanitized = query.slice(0, 30)

    const characters = await prisma.character.findMany({
      where: {
        characterName: {
          contains: sanitized,
          mode: 'insensitive',
        },
      },
      select: {
        id: true,
        characterName: true,
        class: true,
        avatar: true,
        pvpRating: true,
        level: true,
        ...OWNER_KIND,
      },
      orderBy: { pvpRating: 'desc' },
      take: 20,
    })

    const results = characters.map((c) => ({
      characterId: c.id,
      characterName: c.characterName,
      class: c.class,
      avatar: c.avatar,
      rating: c.pvpRating,
      level: c.level,
      isBot: isBotAccount(c.user),
    }))

    return NextResponse.json({ results })
  } catch (error) {
    console.error('leaderboard search error:', error)
    return NextResponse.json({ error: 'Failed to search players' }, { status: 500 })
  }
}
