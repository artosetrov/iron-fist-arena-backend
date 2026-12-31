// POST /api/inventory/bag/leave { character_id, inventory_id }
// The bag as a grid, the "No Room" window: a thing at the hero's feet is given
// up for the shard a full bag would have made of it.

import { NextRequest } from 'next/server'
import { prisma } from '@/lib/prisma'
import { leaveThing, lockGridHero } from '@/lib/game/bag'
import { BAG_TX, bagPost } from '@/lib/game/bag-http'
import { rememberItems } from '@/lib/game/item-discoveries'

export function POST(req: NextRequest) {
  return bagPost(req, 'leave', 20, async (userId, characterId, body) => {
    const { catalogId, ...answer } = await prisma.$transaction(async (tx) => {
      const hero = await lockGridHero(tx, characterId, userId)
      return leaveThing(tx, characterId, hero, body.inventory_id)
    }, BAG_TX)

    // It was his: its tale stays open.
    await rememberItems(prisma, userId, [catalogId]).catch((error) => console.error('bag leave tale:', error))

    return answer
  })
}
