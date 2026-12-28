/**
 * POST /api/minigames/gold-mine/ride/finish
 *
 * Ends a Runaway Cart ride and pays it. The client reports how deep it went
 * and what it carried; `settleRide` bounds both, and the chest pays only when
 * the server itself had put a wall in this tunnel. The cart's own haul is
 * collected separately, ride or no ride.
 *
 * Safe to repeat: a ride that was already paid answers with the same payout,
 * so a lost response never costs the player a chest.
 *
 * Body: { character_id, slot_index, session_id, depth, gold_carried, tipped,
 *         gem, wall_broken }
 * Response: { ride_gold, ride_gems, chest, chests_since_gear, gold, gems, slots }
 */
import { NextRequest, NextResponse } from 'next/server'
import type { Prisma } from '@prisma/client'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { buildSlotsArray } from '@/lib/game/gold-mine'
import { loadItemPowerContext } from '@/lib/game/item-balance'
import { minRideSeconds, parseRideSecret, RIDE_DEPTHS, RIDE_GAME_TYPE, settleRide } from '@/lib/game/runaway-cart'
import { loadRideHistory, markRideUsed, openSecretChest, type SecretChest } from '@/lib/game/runaway-cart-store'
import { walletNote } from '@/lib/wallet-ledger'

interface FinishBody {
  character_id?: string
  slot_index?: number
  session_id?: string
  depth?: number
  gold_carried?: number
  tipped?: boolean
  gem?: boolean
  wall_broken?: boolean
}

const ERRORS: Record<string, [number, string]> = {
  NOT_FOUND: [404, 'Character not found'],
  FORBIDDEN: [403, 'Forbidden'],
  NO_RIDE: [404, 'Ride not found'],
  NO_SESSION: [404, 'This cart is gone'],
  RIDE_CLOSED: [409, 'This ride is over'],
  TOO_FAST: [400, 'The ride ended too soon'],
}

export async function POST(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  try {
    const body = (await req.json()) as FinishBody
    const { character_id, slot_index, session_id } = body
    const depth = body.depth ?? 0
    const carried = body.gold_carried ?? 0
    if (
      !character_id || !session_id || !Number.isInteger(slot_index) ||
      !Number.isInteger(depth) || depth < 1 || depth > RIDE_DEPTHS || !Number.isFinite(carried)
    ) {
      return NextResponse.json({ error: 'Invalid ride' }, { status: 400 })
    }

    // Config first: nothing below may read through the global client.
    const powerCtx = await loadItemPowerContext()

    const result = await prisma.$transaction(async (tx) => {
      // One ride of a character settles at a time: the chest guarantee counts
      // earlier chests.
      await tx.$queryRawUnsafe(`SELECT id FROM characters WHERE id = $1 FOR UPDATE`, character_id)
      const character = await tx.character.findUnique({
        where: { id: character_id },
        select: { userId: true, goldMineSlots: true },
      })
      if (!character) throw new Error('NOT_FOUND')
      if (character.userId !== user.id) throw new Error('FORBIDDEN')

      const ride = await tx.minigameSession.findUnique({ where: { id: session_id } })
      if (!ride || ride.characterId !== character_id || ride.gameType !== RIDE_GAME_TYPE) throw new Error('NO_RIDE')

      let paid: { gold: number; gems: number; chest: SecretChest | null }
      if (ride.status === 'claimed') {
        const saved = ride.result as unknown as { payout?: SecretChest | null } | null
        paid = { gold: ride.claimedGold ?? 0, gems: ride.claimedGems ?? 0, chest: saved?.payout ?? null }
      } else {
        const secret = parseRideSecret(ride.secretData)
        if (ride.status !== 'pending' || !secret) throw new Error('RIDE_CLOSED')
        const now = new Date()
        if (ride.expiresAt && ride.expiresAt < now) throw new Error('RIDE_CLOSED')
        const seconds = (now.getTime() - ride.createdAt.getTime()) / 1000
        if (seconds < minRideSeconds(depth, body.tipped === true)) throw new Error('TOO_FAST')

        const [cart] = await tx.$queryRawUnsafe<Array<{ id: string }>>(
          `SELECT id FROM gold_mine_sessions
            WHERE character_id = $1 AND slot_index = $2 AND collected = false
              AND minigame_session_id = $3 AND minigame_played_at IS NULL
            FOR UPDATE`,
          character_id,
          slot_index,
          session_id
        )
        if (!cart) throw new Error('NO_SESSION')

        const { gold, gems } = settleRide({
          depth,
          carried,
          tipped: body.tipped === true,
          gem: body.gem === true,
        })
        await markRideUsed(tx, user.id, now)
        // Before the ride is marked claimed, so it does not count itself.
        const chest =
          secret.wall && body.wall_broken === true
            ? await openSecretChest(tx, { userId: user.id, characterId: character_id, secret, powerCtx })
            : null
        if (gold > 0 || gems > 0) {
          await tx.user.update({
            where: { id: user.id },
            data: { gold: { increment: gold }, gems: { increment: gems }, ...walletNote('mine_ride', character_id) },
          })
        }
        await tx.minigameSession.update({
          where: { id: ride.id },
          data: {
            status: 'claimed',
            claimedGold: gold,
            claimedGems: gems,
            claimedAt: now,
            result: {
              depth,
              carried: Math.floor(carried),
              tipped: body.tipped === true,
              ...(chest ? { chest: chest.tier, payout: chest as unknown as Prisma.InputJsonObject } : {}),
            },
          },
        })
        await tx.goldMineSession.update({
          where: { id: cart.id },
          data: { minigameSessionId: null, minigamePlayedAt: now },
        })
        paid = { gold, gems, chest }
      }

      const [balance, history] = [
        await tx.user.findUniqueOrThrow({ where: { id: user.id }, select: { gold: true, gems: true } }),
        await loadRideHistory(tx, character_id),
      ]
      return { ...paid, balance, history, slots: character.goldMineSlots }
    }, { maxWait: 5_000, timeout: 10_000 })

    return NextResponse.json({
      ride_gold: result.gold,
      ride_gems: result.gems,
      chest: result.chest,
      chests_since_gear: result.history.sinceGear,
      best_gold: result.history.best,
      gold: result.balance.gold,
      gems: result.balance.gems,
      slots: await buildSlotsArray(prisma, character_id, result.slots),
    })
  } catch (error) {
    const known = error instanceof Error ? ERRORS[error.message] : undefined
    if (known) return NextResponse.json({ error: known[1] }, { status: known[0] })
    console.error('gold-mine ride/finish error:', error)
    return NextResponse.json({ error: 'Failed to settle the ride' }, { status: 500 })
  }
}
