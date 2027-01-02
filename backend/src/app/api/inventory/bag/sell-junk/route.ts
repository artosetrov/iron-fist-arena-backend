// POST /api/inventory/bag/sell-junk { character_id }
// The bag as a grid, the "No Room" window: every common, never upgraded piece
// of no set that stands in the bag is sold at its usual price, and what lay at
// the hero's feet comes in.

import { NextRequest } from 'next/server'
import { prisma } from '@/lib/prisma'
import { lockGridHero, sellJunk } from '@/lib/game/bag'
import { BAG_TX, bagPost } from '@/lib/game/bag-http'
import { rememberItems } from '@/lib/game/item-discoveries'

export function POST(req: NextRequest) {
  return bagPost(req, 'sell-junk', 10, async (userId, characterId) => {
    const { catalogIds, ...answer } = await prisma.$transaction(async (tx) => {
      const hero = await lockGridHero(tx, characterId, userId)
      return sellJunk(tx, characterId, hero)
    }, BAG_TX)

    // Their tales stay open and the collection still counts them.
    await rememberItems(prisma, userId, catalogIds).catch((error) => console.error('bag sell-junk tales:', error))

    return answer
  })
}
