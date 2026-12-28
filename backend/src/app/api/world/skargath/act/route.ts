/**
 * POST /api/world/skargath/act
 *
 * One choice of the player: throw (with Hexar's Bone when it is ready), reroll
 * a die, turn it to a face, strike. After a strike the server plays the shades
 * and Skargath up to the player's next throw, or to the end.
 *
 * Body:     { character_id, raid_id, step, action }
 *           `step` is the one the last answer gave. The step before it answers
 *           again with what it brought, so a lost answer costs nothing.
 *           action: { type: 'throw', bone? } | { type: 'reroll', die: 'a'|'g' }
 *                 | { type: 'set', die, face: 0-5 } | { type: 'strike' }
 * Response: { step, throws, hp, circle, over, wins_left?, loot?, piece? }
 *           `over`: null, 'win', 'lose' or 'fed'. A win burns a piece of the
 *           hand and always gives `loot`; `piece` is its catalog id.
 */
import { NextRequest } from 'next/server'
import { Prisma } from '@prisma/client'
import { prisma } from '@/lib/prisma'
import { raidPost } from '@/lib/game/skargath/http'
import {
  RAID_GAME_TYPE, grantPiece, lockHero, ownedHide, parseRaid, pickPiece, recordedDice, type RaidRow,
} from '@/lib/game/skargath/raid'
import { act, parseAction } from '@/lib/game/skargath/rules'

const answer = (row: RaidRow, end: object | null) => ({
  step: row.step, throws: row.throws, hp: row.state.d.hp, circle: row.state.circle, over: row.state.over, ...(end ?? {}),
})

export function POST(req: NextRequest) {
  return raidPost(req, 'act', 120, (userId, characterId, body) =>
    prisma.$transaction(async (tx) => {
      const action = parseAction(body.action)
      if (typeof body.raid_id !== 'string' || !action) throw new Error('NOT_NOW')
      // The hero's row is the lock: one choice at a time.
      await lockHero(tx, characterId, userId)
      const raid = await tx.minigameSession.findUnique({ where: { id: body.raid_id } })
      const row = raid?.gameType === RAID_GAME_TYPE && raid.characterId === characterId ? parseRaid(raid.secretData) : null
      if (!raid || !row) throw new Error('NO_RAID')
      if (body.step === row.step - 1) return answer(row, raid.result as object | null)
      if (raid.status !== 'pending' || (raid.expiresAt && raid.expiresAt < new Date())) throw new Error('RAID_OVER')
      if (body.step !== row.step) throw new Error('OUT_OF_STEP')

      const { rnd, throws } = recordedDice()
      if (!act(row.state, row.seat, action, rnd)) throw new Error('NOT_NOW')
      row.step++
      row.throws = throws

      let end: Prisma.InputJsonObject | null = null
      if (row.state.over === 'win') {
        // The hand pays first: without a win left in it there is nothing to give.
        const burnt = await tx.skargathHand.updateMany({
          where: { characterId, winsLeft: { gt: 0 } }, data: { winsLeft: { decrement: 1 } },
        })
        if (burnt.count !== 1) throw new Error('NO_HAND')
        const piece = pickPiece(row.seat, await ownedHide(tx, characterId, userId), row.state.tears[0], recordedDice().rnd)
        const loot = await grantPiece(tx, characterId, piece)
        const hand = await tx.skargathHand.findUniqueOrThrow({ where: { characterId } })
        end = { wins_left: hand.winsLeft, piece: piece.catalogId, loot: loot as unknown as Prisma.InputJsonObject }
      }
      await tx.minigameSession.update({
        where: { id: raid.id },
        data: {
          secretData: row as unknown as Prisma.InputJsonValue,
          ...(row.state.over ? { status: row.state.over === 'win' ? 'claimed' : 'lost', claimedAt: new Date() } : {}),
          ...(end ? { result: end } : {}),
        },
      })
      return answer(row, end)
    }, { maxWait: 5_000, timeout: 10_000 }))
}
