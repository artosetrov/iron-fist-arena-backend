// POST /api/inventory/bag/move { character_id, id, kind?: 'gear' | 'stack', x, y }
// The bag as a grid: one thing put on the cell the player dropped it on. A
// thing at the hero's feet is taken into the bag the same way. Answers with
// the whole layout; 409 NO_FIT when the cells are taken or outside the bag.

import { NextRequest } from 'next/server'
import { prisma } from '@/lib/prisma'
import { lockGridHero, moveThing } from '@/lib/game/bag'
import { BAG_TX, bagPost } from '@/lib/game/bag-http'

export function POST(req: NextRequest) {
  return bagPost(req, 'move', 120, (userId, characterId, body) =>
    prisma.$transaction(async (tx) => {
      const hero = await lockGridHero(tx, characterId, userId)
      return moveThing(tx, characterId, hero, body)
    }, BAG_TX))
}
