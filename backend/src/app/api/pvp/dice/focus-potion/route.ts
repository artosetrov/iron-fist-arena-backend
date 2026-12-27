import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { rateLimit } from '@/lib/rate-limit'
import { drinkFocusPotion, publicView, validateFocusPotion } from '@/lib/game/dice'
import { loadDiceMatch, saveDiceMatch } from '@/lib/game/dice-match'
import { updateDailyQuestProgress } from '@/lib/game/daily-quests'
import { updateWeeklyChallengeProgress } from '@/lib/game/weekly-challenges'
import { walletNote } from '@/lib/wallet-ledger'

/**
 * POST /api/pvp/dice/focus-potion — buy and drink the Focus potion in a dungeon
 * boss fight: Focus to the max, once a fight, for gold.
 *
 * Body: { match_id, round }
 * Returns: { gold, dice }. The price was fixed at /pvp/match/start and is in
 * `dice.focus_potion`. Gold and the match are written in one transaction: a lost
 * race takes no gold.
 */
export async function POST(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
  if (!(await rateLimit(`pvp-dice:${user.id}`, 90, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }

  try {
    const body = await req.json().catch(() => null)
    const loaded = await loadDiceMatch(user.id, body?.match_id)
    if (!loaded.ok) return loaded.res
    const { match, state } = loaded

    if (body?.round !== state.round) {
      return NextResponse.json({ error: 'Stale round', dice: publicView(state) }, { status: 409 })
    }
    const before = publicView(state)
    const invalid = validateFocusPotion(state)
    if (invalid || !state.focusPotion) {
      return NextResponse.json({ error: invalid ?? 'potion_unavailable', dice: before }, { status: 409 })
    }
    const price = state.focusPotion.price
    drinkFocusPotion(state)

    let gold: number
    try {
      gold = await prisma.$transaction(async (tx) => {
        const [row] = await tx.$queryRawUnsafe<Array<{ gold: number }>>(
          `SELECT gold FROM users WHERE id = $1 FOR UPDATE`,
          user.id,
        )
        if (!row || row.gold < price) throw new Error('NOT_ENOUGH_GOLD')
        const updated = await tx.user.update({
          where: { id: user.id },
          data: { gold: { decrement: price }, ...walletNote('focus_potion', match.player1Id) },
          select: { gold: true },
        })
        if (!(await saveDiceMatch(match, state, {}, tx))) throw new Error('CONCURRENT')
        return updated.gold
      })
    } catch (error) {
      if (error instanceof Error && error.message === 'NOT_ENOUGH_GOLD') {
        return NextResponse.json({ error: 'not_enough_gold', dice: before }, { status: 409 })
      }
      if (error instanceof Error && error.message === 'CONCURRENT') {
        return NextResponse.json({ error: 'Concurrent update, retry' }, { status: 409 })
      }
      throw error
    }

    // Paid and drunk: a quest counter that fails must not turn it into an error.
    try {
      await Promise.all([
        updateDailyQuestProgress(prisma, match.player1Id, 'gold_spent', price),
        updateWeeklyChallengeProgress(prisma, match.player1Id, 'gold_spent', price),
      ])
    } catch (error) {
      console.error('pvp dice/focus-potion quest progress:', error)
    }
    return NextResponse.json({ gold, dice: publicView(state) })
  } catch (error) {
    console.error('pvp dice/focus-potion error:', error)
    return NextResponse.json({ error: 'Internal error' }, { status: 500 })
  }
}
