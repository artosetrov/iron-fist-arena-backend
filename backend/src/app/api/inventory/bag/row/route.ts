// POST /api/inventory/bag/row { character_id }
// The bag as a grid: one more row of cells for gold (BAG.ROW_PRICES_GOLD). The
// price and the gold are checked under the hero's and the wallet's locks.

import { NextRequest } from 'next/server'
import { prisma } from '@/lib/prisma'
import { buyRow, lockGridHero } from '@/lib/game/bag'
import { BAG_TX, bagPost } from '@/lib/game/bag-http'
import { updateDailyQuestProgress } from '@/lib/game/daily-quests'
import { updateWeeklyChallengeProgress } from '@/lib/game/weekly-challenges'

export function POST(req: NextRequest) {
  return bagPost(req, 'row', 10, async (userId, characterId) => {
    const { paid, ...answer } = await prisma.$transaction(async (tx) => {
      const hero = await lockGridHero(tx, characterId, userId)
      return buyRow(tx, characterId, hero)
    }, BAG_TX)

    // Gold spent counts for the day's and the week's quests, as in the shop.
    // The row is bought whatever happens here.
    await Promise.all([
      updateDailyQuestProgress(prisma, characterId, 'gold_spent', paid),
      updateWeeklyChallengeProgress(prisma, characterId, 'gold_spent', paid),
    ]).catch((error) => console.error('bag row quests:', error))

    return { ...answer, paid }
  })
}
