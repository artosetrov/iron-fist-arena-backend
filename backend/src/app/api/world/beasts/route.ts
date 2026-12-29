import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { rateLimit } from '@/lib/rate-limit'
import { getDungeonPayConfig, getLevelGapConfig, getStaminaConfig } from '@/lib/game/live-config'
import { beastDoors } from '@/lib/game/dungeon-doors'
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
    const [hero, stamina, beaten, fingers, pay, gap] = await Promise.all([
      prisma.character.findUnique({ where: { id: characterId }, select: { userId: true, class: true, level: true } }),
      getStaminaConfig(),
      beastsBeatenToday(prisma, characterId),
      fingerTable(prisma, user.id),
      getDungeonPayConfig(),
      getLevelGapConfig(),
    ])
    if (!hero) return NextResponse.json({ error: 'Character not found' }, { status: 404 })
    if (hero.userId !== user.id) return NextResponse.json({ error: 'Forbidden' }, { status: 403 })
    // What a hunt pays and what the hero's level weighs against the beast (dungeon-doors.ts).
    const doors = beastDoors(hero.level, pay, gap)
    const beasts = beastTable(hero.class, hero.level, beaten, stamina.DUNGEON_NORMAL)
      .map((b) => {
        const door = doors.find((d) => d.beast_id === b.id)
        return {
          ...b,
          finger: fingers.find((f) => f.beast_id === b.id) ?? null,
          gold: door?.gold ?? 0, xp: door?.xp ?? 0, level_gap: door?.level_gap ?? null,
        }
      })
    return NextResponse.json({ beasts })
  } catch (error) {
    console.error('world beasts error:', error)
    return NextResponse.json({ error: 'Failed to load the beasts' }, { status: 500 })
  }
}
