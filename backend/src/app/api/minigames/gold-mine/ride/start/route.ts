/**
 * POST /api/minigames/gold-mine/ride/start
 *
 * Opens the Runaway Cart for one cart (see lib/game/runaway-cart.ts). Allowed
 * while the cart is mining or ready, once per cart. A ride in flight comes
 * back as it is. What the tunnel hides is rolled once per cart: a ride that
 * was dropped and opened again finds the same wall and the same chest.
 * An account has a few rides a day; carts past that are only collected.
 *
 * Body:     { character_id, slot_index }
 * Response: { slots, ride: { id, slot_index, secret_wall, max_gold, expires_at } }
 */
import { NextRequest, NextResponse } from 'next/server'
import type { Prisma } from '@prisma/client'
import { getAuthUser } from '@/lib/auth'
import { refuseWalledGuest } from '@/lib/game/guest-bind'
import { prisma } from '@/lib/prisma'
import { buildSlotsArray } from '@/lib/game/gold-mine'
import { effectiveGearLevel } from '@/lib/game/gear-level'
import { getGoldMineConfig } from '@/lib/game/live-config'
import { countRidesToday } from '@/lib/game/runaway-cart-store'
import {
  parseRideSecret,
  RIDE_GAME_TYPE,
  RIDE_MAX_GOLD,
  RIDE_SESSION_TTL_SEC,
  rollRideSecret,
} from '@/lib/game/runaway-cart'

const ERRORS: Record<string, [number, string]> = {
  NOT_FOUND: [404, 'Character not found'],
  FORBIDDEN: [403, 'Forbidden'],
  NO_SESSION: [404, 'No active mining session for this slot'],
  ALREADY_PLAYED: [409, 'This cart has already had its ride'],
  NO_RIDES_LEFT: [409, 'No rides left today'],
}

export async function POST(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  try {
    const walled = await refuseWalledGuest(user.id)
    if (walled) return walled

    const { character_id, slot_index } = (await req.json()) as {
      character_id?: string
      slot_index?: number
    }
    if (!character_id || !Number.isInteger(slot_index)) {
      return NextResponse.json({ error: 'character_id and slot_index are required' }, { status: 400 })
    }

    // Config first: nothing below may read through the global client.
    const { RIDES_PER_DAY: ridesPerDay } = await getGoldMineConfig()

    const result = await prisma.$transaction(async (tx) => {
      const character = await tx.character.findUnique({
        where: { id: character_id },
        select: { userId: true, level: true, prestigeLevel: true, goldMineSlots: true },
      })
      if (!character) throw new Error('NOT_FOUND')
      if (character.userId !== user.id) throw new Error('FORBIDDEN')

      const [cart] = await tx.$queryRawUnsafe<
        Array<{ id: string; reward: number; minigame_played_at: Date | null; minigame_session_id: string | null }>
      >(
        `SELECT id, reward, minigame_played_at, minigame_session_id
           FROM gold_mine_sessions
          WHERE character_id = $1 AND slot_index = $2 AND collected = false
          FOR UPDATE`,
        character_id,
        slot_index
      )
      if (!cart) throw new Error('NO_SESSION')
      if (cart.minigame_played_at) throw new Error('ALREADY_PLAYED')

      const now = Date.now()
      const last = cart.minigame_session_id
        ? await tx.minigameSession.findUnique({ where: { id: cart.minigame_session_id } })
        : null
      const lastSecret = last?.gameType === RIDE_GAME_TYPE ? parseRideSecret(last.secretData) : null

      if (last && lastSecret && last.status === 'pending' && last.expiresAt && last.expiresAt.getTime() > now) {
        return { slots: character.goldMineSlots, id: last.id, wall: lastSecret.wall, expiresAt: last.expiresAt }
      }
      // The wallet's row is the lock: two heroes cannot both take the last ride.
      await tx.$queryRawUnsafe(`SELECT id FROM users WHERE id = $1 FOR UPDATE`, user.id)
      if ((await countRidesToday(tx, user.id, new Date(now), { open: true })) >= ridesPerDay) {
        throw new Error('NO_RIDES_LEFT')
      }

      if (last?.status === 'pending') {
        await tx.minigameSession.update({ where: { id: last.id }, data: { status: 'expired' } })
      }

      const secret = lastSecret ?? rollRideSecret(effectiveGearLevel(character.level, character.prestigeLevel))
      const ride = await tx.minigameSession.create({
        data: {
          characterId: character_id,
          gameType: RIDE_GAME_TYPE,
          status: 'pending',
          passiveGoldAmount: cart.reward,
          capGold: RIDE_MAX_GOLD,
          expiresAt: new Date(now + RIDE_SESSION_TTL_SEC * 1000),
          secretData: { ...secret } satisfies Prisma.InputJsonObject,
        },
      })
      await tx.goldMineSession.update({ where: { id: cart.id }, data: { minigameSessionId: ride.id } })
      return { slots: character.goldMineSlots, id: ride.id, wall: secret.wall, expiresAt: ride.expiresAt! }
    })

    return NextResponse.json({
      slots: await buildSlotsArray(prisma, character_id, result.slots),
      ride: {
        id: result.id,
        slot_index,
        secret_wall: result.wall,
        max_gold: RIDE_MAX_GOLD,
        expires_at: result.expiresAt.toISOString(),
      },
    })
  } catch (error) {
    const known = error instanceof Error ? ERRORS[error.message] : undefined
    if (known) return NextResponse.json({ error: known[1] }, { status: known[0] })
    console.error('gold-mine ride/start error:', error)
    return NextResponse.json({ error: 'Failed to start the ride' }, { status: 500 })
  }
}
