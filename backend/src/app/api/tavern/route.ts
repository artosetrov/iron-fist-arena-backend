import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { takenToday } from '@/lib/game/account-day'
import { ACCOUNT_ONCE } from '@/lib/game/account-once'
import { GIFT_MARKS, nextGiftAt } from '@/lib/game/tavern'

/**
 * GET /api/tavern: what the tavern gives today.
 * { vial: { ready, next_at }, find: { ready, next_at } }, once per account per UTC day;
 * { glove: { ready } }: the Thief still has the hero's glove, once per account.
 */
export async function GET(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  try {
    const now = new Date()
    const [taken, glove] = await Promise.all([
      takenToday(prisma, user.id, Object.values(GIFT_MARKS), now),
      prisma.milestoneClaim.findUnique({
        where: { userId_milestoneLevel: { userId: user.id, milestoneLevel: ACCOUNT_ONCE.thiefGlove } },
        select: { id: true },
      }),
    ])
    const nextAt = nextGiftAt(now).toISOString()
    return NextResponse.json({
      vial: { ready: !taken.has(GIFT_MARKS.vial), next_at: nextAt },
      find: { ready: !taken.has(GIFT_MARKS.find), next_at: nextAt },
      glove: { ready: !glove },
    })
  } catch (error) {
    console.error('[tavern]', error)
    return NextResponse.json({ error: 'Failed to load the tavern' }, { status: 500 })
  }
}
