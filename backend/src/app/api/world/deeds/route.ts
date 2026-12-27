import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { rateLimit } from '@/lib/rate-limit'
import { isFeatureOpen } from '@/lib/game/feature-flags'
import { DEED_FLAG, deedClimbs, deedsPaidToday, deedTable } from '@/lib/game/world-deeds'

/**
 * GET /api/world/deeds?character_id=
 * What each spot's own business beyond the wall costs and pays this hero today
 * (lib/game/world-deeds.ts). `open: false` with no rows while the `world_deeds`
 * flag keeps the deeds shut for this account: the app then pays and charges
 * nothing. A go is /api/world/deeds/start, its end /api/world/deeds/finish.
 *
 * Response: { open, deeds: [{ id, spot, unlock_level, unlocked, paid_today,
 *             stamina_cost, gold, xp, notch_open, notch_today, notch_gold }] }
 *           `gold` is a clean win's on the first notch, `notch_gold` on each of
 *           the ten; `notch_open` is 0 and the list empty where there are none.
 */
export async function GET(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
  if (!(await rateLimit(`world-deeds:${user.id}`, 30, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }
  const characterId = req.nextUrl.searchParams.get('character_id')
  if (!characterId) return NextResponse.json({ error: 'character_id is required' }, { status: 400 })

  try {
    const hero = await prisma.character.findUnique({
      where: { id: characterId },
      select: { userId: true, level: true },
    })
    if (!hero) return NextResponse.json({ error: 'Character not found' }, { status: 404 })
    if (hero.userId !== user.id) return NextResponse.json({ error: 'Forbidden' }, { status: 403 })
    if (!(await isFeatureOpen(DEED_FLAG, user.id))) {
      return NextResponse.json({ open: false, deeds: [] })
    }
    const [paid, climbs] = await Promise.all([deedsPaidToday(prisma, user.id), deedClimbs(prisma, user.id)])
    return NextResponse.json({ open: true, deeds: deedTable(hero.level, paid, climbs) })
  } catch (error) {
    console.error('world deeds error:', error)
    return NextResponse.json({ error: 'Failed to load the deeds' }, { status: 500 })
  }
}
