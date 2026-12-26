import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { rateLimit } from '@/lib/rate-limit'
import { foundItems } from '@/lib/game/item-discoveries'
import { ITEM_LORE, loreCardIds, loreLang, loreView } from '@/lib/game/item-lore'

/**
 * GET /api/items/lore?catalog_id=&lang=
 * The story of an item. The tale and its links are sent only when the account
 * has found the item: holds it now, or held it before.
 */
export async function GET(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
  if (!(await rateLimit(`item-lore:${user.id}`, 60, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }

  const catalogId = req.nextUrl.searchParams.get('catalog_id') ?? ''
  if (!Object.prototype.hasOwnProperty.call(ITEM_LORE, catalogId)) {
    return NextResponse.json({ error: 'Item not found' }, { status: 404 })
  }

  try {
    const found = await foundItems(prisma, user.id)
    const cards = await prisma.item.findMany({
      where: { catalogId: { in: loreCardIds(catalogId, found) } },
      select: { catalogId: true, itemName: true, itemType: true, rarity: true, itemLevel: true, imageKey: true, imageUrl: true },
    })
    return NextResponse.json(loreView(
      catalogId, found, new Map(cards.map((c) => [c.catalogId, c])), loreLang(req.nextUrl.searchParams.get('lang')),
    ))
  } catch (error) {
    console.error('item lore error:', error)
    return NextResponse.json({ error: 'Failed to load the story' }, { status: 500 })
  }
}
