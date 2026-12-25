import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { rateLimit } from '@/lib/rate-limit'
import { ITEM_LORE, loreView } from '@/lib/game/item-lore'

/**
 * GET /api/items/lore?catalog_id=
 * The story of an item. The tale and its links are sent only when the account
 * holds the item, on any of its heroes or in the stash.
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
    const items = await prisma.item.findMany({
      where: {
        OR: [
          { equipment: { some: { character: { userId: user.id } } } },
          { stashItems: { some: { userId: user.id } } },
        ],
      },
      select: { catalogId: true, itemName: true },
    })
    const names = new Map(items.map((i) => [i.catalogId, i.itemName]))
    return NextResponse.json(loreView(catalogId, new Set(names.keys()), (id) => names.get(id)))
  } catch (error) {
    console.error('item lore error:', error)
    return NextResponse.json({ error: 'Failed to load the story' }, { status: 500 })
  }
}
