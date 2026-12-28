import { NextRequest, NextResponse } from 'next/server'
import type { Prisma } from '@prisma/client'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { rateLimit } from '@/lib/rate-limit'
import { walletNote } from '@/lib/wallet-ledger'
import { claimAccountDay } from '@/lib/game/account-day'
import { GIFT_MARKS, TAVERN_VIAL, giftRowId, nextGiftAt, pickFind, type TavernFind, type TavernGift } from '@/lib/game/tavern'

const alreadyTaken = () =>
  NextResponse.json({ error: 'Already taken today', code: 'ALREADY_TAKEN', next_at: nextGiftAt(new Date()).toISOString() }, { status: 409 })

/**
 * One of the tavern's daily gifts for the hero who asks (body: { character_id }).
 * Answers { gift, gold?, consumable_type?, quantity?, next_at }; 409 ALREADY_TAKEN once today's is gone.
 */
export async function claimTavernGift(req: NextRequest, gift: TavernGift) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  if (!(await rateLimit(`tavern-${gift}:${user.id}`, 5, 10_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }

  try {
    const body = await req.json().catch(() => ({}))
    const characterId = typeof body?.character_id === 'string' ? body.character_id : null
    if (!characterId) return NextResponse.json({ error: 'character_id is required' }, { status: 400 })

    const character = await prisma.character.findUnique({ where: { id: characterId }, select: { id: true, userId: true } })
    if (!character) return NextResponse.json({ error: 'Character not found' }, { status: 404 })
    if (character.userId !== user.id) return NextResponse.json({ error: 'Forbidden' }, { status: 403 })

    const now = new Date()
    const found: TavernFind =
      gift === 'vial' ? { kind: 'potion', consumableType: TAVERN_VIAL.consumableType, amount: TAVERN_VIAL.amount } : pickFind(Math.random())

    const result = await prisma.$transaction(async (tx) => {
      // The hero's row, then the account's: the order every payout locks them in.
      await tx.minigameSession.create({
        data: {
          id: giftRowId(gift, user.id, now),
          characterId,
          gameType: `tavern_${gift}`,
          status: 'claimed',
          result: found as unknown as Prisma.InputJsonValue,
        },
      })
      if (!(await claimAccountDay(tx, user.id, GIFT_MARKS[gift], now))) throw new Error('ALREADY_TAKEN')
      if (found.kind === 'gold') {
        const paid = await tx.user.update({
          where: { id: user.id },
          data: { gold: { increment: found.amount }, ...walletNote('tavern_find', characterId) },
          select: { gold: true },
        })
        return { gold: paid.gold, consumableType: null, quantity: null }
      }
      const stock = await tx.consumableInventory.upsert({
        where: { characterId_consumableType: { characterId, consumableType: found.consumableType } },
        update: { quantity: { increment: found.amount } },
        create: { characterId, consumableType: found.consumableType, quantity: found.amount },
        select: { quantity: true },
      })
      return { gold: null, consumableType: found.consumableType, quantity: stock.quantity }
    })

    return NextResponse.json({
      gift: found,
      gold: result.gold,
      consumable_type: result.consumableType,
      quantity: result.quantity,
      next_at: nextGiftAt(now).toISOString(),
    })
  } catch (error) {
    if (error instanceof Error && error.message === 'ALREADY_TAKEN') return alreadyTaken()
    // The day's row is there already: the same hero, or another of the account's.
    if (typeof error === 'object' && error !== null && (error as { code?: string }).code === 'P2002') return alreadyTaken()
    console.error(`[tavern/${gift}]`, error)
    return NextResponse.json({ error: 'Failed to take the gift' }, { status: 500 })
  }
}
