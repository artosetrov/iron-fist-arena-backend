import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { takenToday } from '@/lib/game/account-day'
import { GIFT_MARKS, nextGiftAt } from '@/lib/game/tavern'

/**
 * GET /api/tavern: what the tavern gives today.
 * { vial: { ready, next_at }, find: { ready, next_at } }, once per account per UTC day.
 */
export async function GET(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  try {
    const now = new Date()
    const taken = await takenToday(prisma, user.id, Object.values(GIFT_MARKS), now)
    const nextAt = nextGiftAt(now).toISOString()
    return NextResponse.json({
      vial: { ready: !taken.has(GIFT_MARKS.vial), next_at: nextAt },
      find: { ready: !taken.has(GIFT_MARKS.find), next_at: nextAt },
    })
  } catch (error) {
    console.error('[tavern]', error)
    return NextResponse.json({ error: 'Failed to load the tavern' }, { status: 500 })
  }
}
