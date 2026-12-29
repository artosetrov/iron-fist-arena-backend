import { NextRequest, NextResponse } from 'next/server'
import { Prisma } from '@prisma/client'
import { getAuthUser } from '@/lib/auth'
import { rateLimit } from '@/lib/rate-limit'
import { createSeededRng } from '@/lib/game/combat'
import { applyAction, publicView, resolveRound, validateAction, type DiceEvent, type DiceRoll } from '@/lib/game/dice'
import { loadDiceMatch, readDiceAction, saveDiceMatch, storedDiceRound } from '@/lib/game/dice-match'
import { deriveCombatSeed } from '@/lib/game/combat-seed'

/**
 * POST /api/pvp/dice/resolve — clash: the opponent's hidden action lands,
 * both strikes resolve with every rune, and the next round is rolled.
 *
 * Body: { match_id, round, action? }
 * `action` is the round's one die change (the body of /pvp/dice/act), sent with
 * the clash by an app that was told it may (`dice.rules.act_with_resolve`): the
 * player who picks a face and presses FIGHT pays for one trip to the server, not
 * two. It passes the same checks and is applied by the same code, in the same
 * order, as /pvp/dice/act followed by this route; a refused action leaves the
 * round untouched.
 * Returns: { round, events[], dice, match_finished, winner_id }
 * Each round is also appended to interactive_choices in the shape
 * /pvp/match/complete already reads, so finalize/rewards are unchanged.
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

    // With the current match, so an app retrying a final round whose answer
    // was lost can show the result and settle it (/pvp/match/complete).
    if (state.finished) return NextResponse.json({ error: 'Match already resolved', dice: publicView(state) }, { status: 409 })
    if (body?.round !== state.round) {
      return NextResponse.json({ error: 'Stale round', dice: publicView(state) }, { status: 409 })
    }

    const round = state.round
    if (body?.action != null) {
      const action = readDiceAction(body.action)
      if (!action) return NextResponse.json({ error: 'Invalid action' }, { status: 400 })
      const invalid = validateAction(state, 'p', action)
      if (invalid) return NextResponse.json({ error: invalid, dice: publicView(state) }, { status: 409 })
      applyAction(state, 'p', action, createSeededRng(deriveCombatSeed(match.id, round, 'p-act')))
    }
    const rollBefore: { p: DiceRoll; o: DiceRoll } = { p: { ...state.roll.p }, o: { ...state.roll.o } }
    const playerAction = state.acted.p
    const events = resolveRound(
      state,
      createSeededRng(deriveCombatSeed(match.id, round, 'resolve')),
      createSeededRng(deriveCombatSeed(match.id, round + 1, 'roll')),
    )

    // Final faces of this round (after both actions) for the stored record.
    const oAct = events.find((e): e is Extract<DiceEvent, { t: 'act' }> => e.t === 'act' && e.side === 'o')
    const final = {
      p: { ...rollBefore.p },
      o: { ...rollBefore.o, ...(oAct ? { [oAct.action.die]: oAct.face } : {}) },
    }
    const stored = storedDiceRound(state, round, final, playerAction, events)
    const choices = Array.isArray(match.interactiveChoices) ? (match.interactiveChoices as unknown[]) : []

    const saved = await saveDiceMatch(match, state, {
      interactiveChoices: [...choices, stored] as unknown as Prisma.InputJsonValue,
      interactiveStrikeIndex: round,
      turnsTaken: round,
    })
    if (!saved) return NextResponse.json({ error: 'Concurrent update, retry' }, { status: 409 })

    return NextResponse.json({
      round,
      events,
      dice: publicView(state),
      match_finished: state.finished,
      winner_id: state.finished ? (state.winner === 'p' ? state.p.id : state.o.id) : null,
    })
  } catch (error) {
    console.error('pvp dice/resolve error:', error)
    return NextResponse.json({ error: 'Internal error' }, { status: 500 })
  }
}
