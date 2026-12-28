/**
 * POST /api/world/skargath/start
 *
 * The hero sits down in his class's seat, shades take the other three, and the
 * fight runs to his first throw (lib/game/skargath/rules.ts). It costs
 * nothing: a win will burn a piece of the hand, a defeat burns nothing. A raid
 * he left open is over.
 *
 * Body:     { character_id }
 * Response: { raid_id, seat, step, throws, wins_left }
 *           `throws`: every die up to his choice, 0 to 59 (raid.ts, THROW_SIDES).
 */
import { NextRequest } from 'next/server'
import { Prisma } from '@prisma/client'
import { prisma } from '@/lib/prisma'
import { raidPost } from '@/lib/game/skargath/http'
import { RAID_GAME_TYPE, RAID_TTL_MS, lockHero, recordedDice, type RaidRow } from '@/lib/game/skargath/raid'
import { newRaid, playOn } from '@/lib/game/skargath/rules'

export function POST(req: NextRequest) {
  return raidPost(req, 'start', 20, (userId, characterId) =>
    prisma.$transaction(async (tx) => {
      const { seat, slots } = await lockHero(tx, characterId, userId)
      const hand = await tx.skargathHand.findUnique({ where: { characterId } })
      if (!hand || hand.winsLeft < 1) throw new Error('NO_HAND')
      if ((await tx.equipmentInventory.count({ where: { characterId } })) >= slots) throw new Error('BAG_FULL')

      await tx.minigameSession.updateMany({
        where: { characterId, gameType: RAID_GAME_TYPE, status: 'pending' },
        data: { status: 'expired' },
      })
      const { rnd, throws } = recordedDice()
      const state = newRaid()
      playOn(state, seat, rnd)
      const row: RaidRow = { seat, state, step: 0, throws }
      const raid = await tx.minigameSession.create({
        data: {
          characterId, gameType: RAID_GAME_TYPE, status: 'pending',
          expiresAt: new Date(Date.now() + RAID_TTL_MS),
          secretData: row as unknown as Prisma.InputJsonValue,
        },
      })
      return { raid_id: raid.id, seat, step: 0, throws, wins_left: hand.winsLeft }
    }, { maxWait: 5_000, timeout: 10_000 }))
}
