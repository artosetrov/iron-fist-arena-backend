import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { rateLimit } from '@/lib/rate-limit'
import { claimAccountDay, takenToday } from '@/lib/game/account-day'
import { updateDailyQuestProgress } from '@/lib/game/daily-quests'
import { updateWeeklyChallengeProgress } from '@/lib/game/weekly-challenges'
import { nextGiftAt } from '@/lib/game/tavern'
import {
  barView, DRINK_MARKS, drinkPrice, drinkRefusal, holdDrink, isDrinkId, killersOf, readDrink, type DrinkRefusal,
} from '@/lib/game/tavern-drinks'
import { walletNote } from '@/lib/wallet-ledger'

class Refused extends Error {
  constructor(readonly why: DrinkRefusal | 'not_enough_gold') { super(why) }
}

/**
 * POST /api/tavern/drink: buy a drink from Grotmund for the hero's next fight
 * with a dungeon boss or a beast (body: { character_id, drink }).
 * Answers { gold, bar }; 409 with `code` when he does not pour it (ECONOMY_RULES R22.1).
 */
export async function POST(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
  if (!(await rateLimit(`tavern-drink:${user.id}`, 10, 10_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }

  try {
    const body = await req.json().catch(() => ({}))
    const characterId = typeof body?.character_id === 'string' ? body.character_id : null
    const drink = body?.drink
    if (!characterId) return NextResponse.json({ error: 'character_id is required' }, { status: 400 })
    if (!isDrinkId(drink)) return NextResponse.json({ error: 'Unknown drink' }, { status: 400 })

    const hero = await prisma.character.findUnique({
      where: { id: characterId }, select: { id: true, userId: true, level: true },
    })
    if (!hero) return NextResponse.json({ error: 'Character not found' }, { status: 404 })
    if (hero.userId !== user.id) return NextResponse.json({ error: 'Forbidden' }, { status: 403 })

    const now = new Date()
    const killers = await killersOf(prisma, hero.id)
    const price = drinkPrice(drink, hero.level)
    const mark = DRINK_MARKS[drink]

    const gold = await prisma.$transaction(async (tx) => {
      // The wallet's row is the lock: two taps at once are poured one after the other.
      const [wallet] = await tx.$queryRawUnsafe<Array<{ gold: number }>>(
        `SELECT gold FROM users WHERE id = $1 FOR UPDATE`, user.id,
      )
      const held = await readDrink(tx, hero.id)
      const why = drinkRefusal(drink, { held, takenToday: false, killed: killers.length > 0 })
      if (why) throw new Refused(why)
      if (mark !== undefined && !(await claimAccountDay(tx, user.id, mark, now))) throw new Refused('tomorrow')
      if (!wallet || wallet.gold < price) throw new Refused('not_enough_gold')
      const paid = await tx.user.update({
        where: { id: user.id },
        data: { gold: { decrement: price }, ...walletNote('tavern_drink', hero.id) },
        select: { gold: true },
      })
      await holdDrink(tx, hero.id, drink, price)
      return paid.gold
    })

    // Paid and drunk: a quest counter that fails must not turn it into an error.
    try {
      await Promise.all([
        updateDailyQuestProgress(prisma, hero.id, 'gold_spent', price),
        updateWeeklyChallengeProgress(prisma, hero.id, 'gold_spent', price),
      ])
    } catch (error) {
      console.error('[tavern/drink] quest progress', error)
    }
    const taken = await takenToday(prisma, user.id, Object.values(DRINK_MARKS), now)
    return NextResponse.json({
      gold, bar: { ...barView(hero.level, drink, killers, taken), next_at: nextGiftAt(now).toISOString() },
    })
  } catch (error) {
    if (error instanceof Refused) return NextResponse.json({ error: 'Not poured', code: error.why }, { status: 409 })
    console.error('[tavern/drink]', error)
    return NextResponse.json({ error: 'Failed to pour the drink' }, { status: 500 })
  }
}
