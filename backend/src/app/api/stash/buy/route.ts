import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { rateLimit } from '@/lib/rate-limit'
import { chestCost, chestOffers, chestSlots } from '@/lib/game/stash-chest'
import { walletNote } from '@/lib/wallet-ledger'

/**
 * POST /api/stash/buy: buy the shared chest, or a bigger one for the difference.
 * Body: { tier } (1…4). What lies in the chest stays there.
 */
export async function POST(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  if (!(await rateLimit(`stash-buy:${user.id}`, 5, 10_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }

  try {
    const { tier } = await req.json()
    if (!Number.isInteger(tier) || chestSlots(tier) === 0) {
      return NextResponse.json({ error: 'Unknown chest' }, { status: 400 })
    }

    const gold = await prisma.$transaction(async (tx) => {
      // The account's row is the lock: it holds the gold, and deposits take it too.
      const [row] = await tx.$queryRawUnsafe<Array<{ gold: number }>>(
        'SELECT gold FROM users WHERE id = $1 FOR UPDATE',
        user.id,
      )
      if (!row) throw new Error('USER_NOT_FOUND')

      const chest = await tx.stashChest.findUnique({ where: { userId: user.id }, select: { tier: true } })
      const cost = chestCost(chest?.tier ?? 0, tier)
      if (cost === null) throw new Error('ALREADY_OWNED')
      if (row.gold < cost) throw new Error('NOT_ENOUGH_GOLD')

      await tx.stashChest.upsert({
        where: { userId: user.id },
        create: { userId: user.id, tier },
        update: { tier, boughtAt: new Date() },
      })
      const paid = await tx.user.update({
        where: { id: user.id },
        data: { gold: { decrement: cost }, ...walletNote('stash_chest') },
        select: { gold: true },
      })
      return paid.gold
    })

    return NextResponse.json({ gold, chestTier: tier, maxSlots: chestSlots(tier), chests: chestOffers(tier) })
  } catch (error) {
    if (error instanceof Error) {
      if (error.message === 'NOT_ENOUGH_GOLD') return NextResponse.json({ error: 'Not enough gold', code: 'NOT_ENOUGH_GOLD' }, { status: 400 })
      if (error.message === 'ALREADY_OWNED') return NextResponse.json({ error: 'You already have a chest this big', code: 'ALREADY_OWNED' }, { status: 400 })
      if (error.message === 'USER_NOT_FOUND') return NextResponse.json({ error: 'User not found' }, { status: 404 })
    }
    console.error('[stash/buy]', error)
    return NextResponse.json({ error: 'Failed to buy the chest' }, { status: 500 })
  }
}
