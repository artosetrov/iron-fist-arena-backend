// POST /api/inventory/bag/sort { character_id }
// The bag as a grid: everything packed anew from the top-left corner, free.
// What lay at the hero's feet comes in if the packing makes room for it.

import { NextRequest } from 'next/server'
import { prisma } from '@/lib/prisma'
import { lockGridHero, sortBag } from '@/lib/game/bag'
import { BAG_TX, bagPost } from '@/lib/game/bag-http'

export function POST(req: NextRequest) {
  return bagPost(req, 'sort', 30, (userId, characterId) =>
    prisma.$transaction(async (tx) => {
      const hero = await lockGridHero(tx, characterId, userId)
      return sortBag(tx, characterId, hero)
    }, BAG_TX))
}
