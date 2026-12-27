import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { rateLimit } from '@/lib/rate-limit'
import { BROOD_CATALOG_IDS } from '@/lib/game/brood-sets'
import { setBook } from '@/lib/game/set-book'

/**
 * GET /api/sets?character_id=
 * The Brood sets this hero can wear: what they give, which pieces he has, who
 * drops the rest.
 */
export async function GET(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
  if (!(await rateLimit(`sets:${user.id}`, 30, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }
  const characterId = req.nextUrl.searchParams.get('character_id')
  if (!characterId) return NextResponse.json({ error: 'character_id is required' }, { status: 400 })

  try {
    const brood = { item: { catalogId: { in: BROOD_CATALOG_IDS } } }
    const [hero, bag, chest] = await Promise.all([
      prisma.character.findUnique({ where: { id: characterId }, select: { userId: true, class: true, level: true } }),
      prisma.equipmentInventory.findMany({
        where: { characterId, ...brood },
        select: { isEquipped: true, durability: true, item: { select: { catalogId: true } } },
      }),
      prisma.stashItem.findMany({ where: { userId: user.id, ...brood }, select: { item: { select: { catalogId: true } } } }),
    ])
    if (!hero) return NextResponse.json({ error: 'Character not found' }, { status: 404 })
    if (hero.userId !== user.id) return NextResponse.json({ error: 'Forbidden' }, { status: 403 })

    const owned = new Set([...bag, ...chest].map((r) => r.item.catalogId))
    // A broken piece does not count, as in a fight.
    const worn = bag.filter((r) => r.isEquipped && r.durability > 0).map((r) => r.item.catalogId)
    return NextResponse.json({ sets: setBook(hero.class, hero.level, owned, worn) })
  } catch (error) {
    console.error('sets error:', error)
    return NextResponse.json({ error: 'Failed to load the sets' }, { status: 500 })
  }
}
