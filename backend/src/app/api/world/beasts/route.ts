import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { rateLimit } from '@/lib/rate-limit'
import { getStaminaConfig } from '@/lib/game/live-config'
import { fingerTable } from '@/lib/game/skargath/fingers'
import { beastTable, beastsBeatenToday } from '@/lib/game/world-beasts'

/**
 * GET /api/world/beasts?character_id=
 * Who hides at which point of the open world, what this hero can take from
 * them, and whether they were beaten today. The fight is /pvp/match/start with
 * opponent_type `world_beast` and the beast's id.
 */
export async function GET(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
  if (!(await rateLimit(`world-beasts:${user.id}`, 30, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }
  const characterId = req.nextUrl.searchParams.get('character_id')
  if (!characterId) return NextResponse.json({ error: 'character_id is required' }, { status: 400 })

  try {
    const [hero, stamina, beaten, fingers] = await Promise.all([
      prisma.character.findUnique({ where: { id: characterId }, select: { userId: true, class: true, level: true } }),
      getStaminaConfig(),
      beastsBeatenToday(prisma, characterId),
      fingerTable(prisma, user.id),
    ])
    if (!hero) return NextResponse.json({ error: 'Character not found' }, { status: 404 })
    if (hero.userId !== user.id) return NextResponse.json({ error: 'Forbidden' }, { status: 403 })
    const beasts = beastTable(hero.class, hero.level, beaten, stamina.DUNGEON_NORMAL)
      .map((b) => ({ ...b, finger: fingers.find((f) => f.beast_id === b.id) ?? null }))
    return NextResponse.json({ beasts })
  } catch (error) {
    console.error('world beasts error:', error)
    return NextResponse.json({ error: 'Failed to load the beasts' }, { status: 500 })
  }
}
