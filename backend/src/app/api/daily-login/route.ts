import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { canClaimDailyLogin, loadTribute } from '@/lib/game/daily-login'
import { giftAhead } from '@/lib/game/day-two-gift'

export async function GET(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  try {
    const characterId = req.nextUrl.searchParams.get('character_id')

    if (!characterId) {
      return NextResponse.json({ error: 'character_id is required' }, { status: 400 })
    }

    const character = await prisma.character.findUnique({
      where: { id: characterId },
    })

    if (!character) {
      return NextResponse.json({ error: 'Character not found' }, { status: 404 })
    }

    if (character.userId !== user.id) {
      return NextResponse.json({ error: 'Forbidden' }, { status: 403 })
    }

    // The account's, not the hero's (lib/game/daily-login.ts).
    const tribute = await loadTribute(prisma, user.id)
    return NextResponse.json({
      ...tribute,
      canClaim: canClaimDailyLogin(tribute.lastClaimDate),
      dayTwoGift: await giftAhead(prisma, user.id, tribute),
    })
  } catch (error) {
    console.error('get daily login status error:', error)
    return NextResponse.json(
      { error: 'Failed to fetch daily login status' },
      { status: 500 }
    )
  }
}
