/**
 * POST /api/world/skargath/hand
 *
 * The five bones go into the lock and become a hand good for six wins
 * (lib/game/skargath/raid.ts). The bones are spent.
 *
 * Body:     { character_id }
 * Response: { wins_left, bones }: `bones` is what is left of them, in the lock's order
 * 409:      NO_BONES, or HAND_WHOLE while the last hand still holds a win.
 */
import { NextRequest } from 'next/server'
import { prisma } from '@/lib/prisma'
import { isFeatureOpen } from '@/lib/game/feature-flags'
import { raidPost } from '@/lib/game/skargath/http'
import { BONES, HAND_WINS, TEST_BONES_FLAG, bonesShown, lockHero } from '@/lib/game/skargath/raid'

export function POST(req: NextRequest) {
  return raidPost(req, 'hand', 20, async (userId, characterId) => {
    const testBones = await isFeatureOpen(TEST_BONES_FLAG, userId)
    return prisma.$transaction(async (tx) => {
      await lockHero(tx, characterId, userId)
      const hand = await tx.skargathHand.findUnique({ where: { characterId } })
      if (hand && hand.winsLeft > 0) throw new Error('HAND_WHOLE')
      if (!testBones && !(hand && BONES.every((b) => hand[b] > 0))) throw new Error('NO_BONES')
      // A tester's bones are not real ones: none are taken.
      const spent = testBones ? {} : Object.fromEntries(BONES.map((b) => [b, { decrement: 1 }]))
      const row = await tx.skargathHand.upsert({
        where: { characterId },
        create: { characterId, winsLeft: HAND_WINS },
        update: { ...spent, winsLeft: HAND_WINS },
      })
      return { wins_left: row.winsLeft, bones: bonesShown(row, testBones) }
    }, { maxWait: 5_000, timeout: 10_000 })
  })
}
