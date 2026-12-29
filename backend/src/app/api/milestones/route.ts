import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { getMilestoneStatus, checkAndAwardMilestones, freshMilestoneGift } from '@/lib/game/milestones'

/**
 * GET /api/milestones?character_id=xxx[&from_level=9]
 * Returns all milestones with claim status. With `from_level` (the level before
 * a level-up) also `just_paid`: { gold, gems } that level-up has paid, or null.
 */
export async function GET(req: NextRequest) {
  try {
    const user = await getAuthUser(req)
    if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

    const characterId = req.nextUrl.searchParams.get('character_id')
    if (!characterId) {
      return NextResponse.json({ error: 'character_id required' }, { status: 400 })
    }

    const character = await prisma.character.findFirst({
      where: { id: characterId, userId: user.id },
      select: { id: true, level: true },
    })

    if (!character) {
      return NextResponse.json({ error: 'Character not found' }, { status: 404 })
    }

    const fromLevel = Number(req.nextUrl.searchParams.get('from_level') ?? NaN)
    const [status, justPaid] = await Promise.all([
      getMilestoneStatus(prisma, characterId, character.level),
      Number.isInteger(fromLevel) ? freshMilestoneGift(prisma, characterId, fromLevel, new Date()) : null,
    ])

    return NextResponse.json({ ...status, just_paid: justPaid })
  } catch (error) {
    console.error('milestones GET error:', error)
    return NextResponse.json({ error: 'Internal error' }, { status: 500 })
  }
}

/**
 * POST /api/milestones
 * Body: { character_id }
 * Claims all available milestone rewards.
 */
export async function POST(req: NextRequest) {
  try {
    const user = await getAuthUser(req)
    if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

    const body = await req.json()
    const { character_id } = body

    if (!character_id) {
      return NextResponse.json({ error: 'character_id required' }, { status: 400 })
    }

    const character = await prisma.character.findFirst({
      where: { id: character_id, userId: user.id },
      select: { id: true, level: true },
    })

    if (!character) {
      return NextResponse.json({ error: 'Character not found' }, { status: 404 })
    }

    const awarded = await checkAndAwardMilestones(prisma, character_id, character.level)

    if (awarded.length === 0) {
      return NextResponse.json({ message: 'No milestones to claim', awarded: [] })
    }

    return NextResponse.json({
      success: true,
      awarded: awarded.map(m => ({
        level: m.level,
        gold: m.reward.gold,
        gems: m.reward.gems,
        title: m.reward.title ?? null,
        description: m.reward.description,
      })),
    })
  } catch (error) {
    console.error('milestones POST error:', error)
    return NextResponse.json({ error: 'Internal error' }, { status: 500 })
  }
}
