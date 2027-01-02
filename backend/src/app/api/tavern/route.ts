import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { takenToday } from '@/lib/game/account-day'
import { ACCOUNT_ONCE } from '@/lib/game/account-once'
import { GIFT_MARKS, nextGiftAt } from '@/lib/game/tavern'
import { barView, readDrink, killersOf, DRINK_MARKS } from '@/lib/game/tavern-drinks'

/**
 * GET /api/tavern: what the tavern gives today.
 * { vial: { ready, next_at }, find: { ready, next_at } }, once per account per UTC day;
 * { glove: { ready } }: the Thief still has the hero's glove, once per account.
 * With ?character_id= also { bar }: Grotmund's drinks for that hero, their prices, and what he holds.
 */
export async function GET(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  try {
    const now = new Date()
    const characterId = new URL(req.url).searchParams.get('character_id')
    const hero = characterId
      ? await prisma.character.findUnique({ where: { id: characterId }, select: { id: true, userId: true, level: true } })
      : null
    if (characterId && !hero) return NextResponse.json({ error: 'Character not found' }, { status: 404 })
    if (hero && hero.userId !== user.id) return NextResponse.json({ error: 'Forbidden' }, { status: 403 })

    const [taken, held, killers, glove] = await Promise.all([
      takenToday(prisma, user.id, [...Object.values(GIFT_MARKS), ...Object.values(DRINK_MARKS)], now),
      hero ? readDrink(prisma, hero.id) : null,
      hero ? killersOf(prisma, hero.id) : [],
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
      ...(hero ? { bar: { ...barView(hero.level, held, killers, taken), next_at: nextAt } } : {}),
    })
  } catch (error) {
    console.error('[tavern]', error)
    return NextResponse.json({ error: 'Failed to load the tavern' }, { status: 500 })
  }
}
