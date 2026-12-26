import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { rateLimit } from '@/lib/rate-limit'
import { foundItems } from '@/lib/game/item-discoveries'
import { collectionView, loreLang } from '@/lib/game/item-lore'

/** GET /api/items/collection?lang= : every thing in the world, and which of them the account has found. */
export async function GET(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
  if (!(await rateLimit(`item-collection:${user.id}`, 20, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }
  try {
    const [found, catalog] = await Promise.all([
      foundItems(prisma, user.id),
      prisma.item.findMany({
        select: { catalogId: true, itemName: true, itemType: true, rarity: true, itemLevel: true, imageKey: true, imageUrl: true },
      }),
    ])
    return NextResponse.json(collectionView(found, catalog, loreLang(req.nextUrl.searchParams.get('lang'))))
  } catch (error) {
    console.error('item collection error:', error)
    return NextResponse.json({ error: 'Failed to load the collection' }, { status: 500 })
  }
}
