// =============================================================================
// dice-match.ts — load / persist the dice state of an in-progress pvp_matches row
// =============================================================================

import { NextResponse } from 'next/server'
import { Prisma, type PvpMatch } from '@prisma/client'
import { prisma } from '@/lib/prisma'
import type { DiceAction, DiceState } from './dice'

export type LoadedDiceMatch =
  | { ok: true; match: PvpMatch; state: DiceState }
  | { ok: false; res: NextResponse }

const fail = (error: string, status: number): LoadedDiceMatch =>
  ({ ok: false, res: NextResponse.json({ error }, { status }) })

/**
 * Fetch the match, check the caller owns player1 and the match is a live dice duel.
 *
 * The match and its owner are read side by side: every throw of a fight comes
 * through here, and one read after the other was a second trip to the database
 * on each of them. The checks and their order are the old ones.
 */
export async function loadDiceMatch(userId: string, matchId: unknown): Promise<LoadedDiceMatch> {
  if (typeof matchId !== 'string') return fail('match_id required', 400)
  const [match, owner] = await Promise.all([
    prisma.pvpMatch.findUnique({ where: { id: matchId } }),
    // The caller's hero who opened this match: nobody when the match is another's.
    prisma.character.findFirst({
      where: { userId, pvpMatchesAsPlayer1: { some: { id: matchId } } },
      select: { userId: true },
    }),
  ])
  if (!match) return fail('Match not found', 404)
  if (!owner || owner.userId !== userId) return fail('Forbidden', 403)
  if (match.status !== 'in_progress') return fail('Match is not in progress', 409)
  if (match.interactiveTimeoutAt && match.interactiveTimeoutAt < new Date()) return fail('Match timed out', 410)
  const state = (match.interactiveActives as unknown as { dice?: DiceState } | null)?.dice
  if (!state || state.v !== 1) return fail('Not a dice match', 409)
  return { ok: true, match, state }
}

/**
 * Write the state back with optimistic concurrency on `updatedAt`: two taps
 * racing the same round can't both apply. Returns false when we lost the race.
 *
 * One statement: `updateMany` went out as BEGIN, UPDATE, COMMIT, three trips to
 * the database on every throw. `update` under the same three conditions is a
 * single UPDATE; with no row left to match it throws P2025, which is the race lost.
 */
export async function saveDiceMatch(
  match: PvpMatch,
  state: DiceState,
  extra: Prisma.PvpMatchUpdateManyMutationInput = {},
  db: Pick<Prisma.TransactionClient, 'pvpMatch'> = prisma,
): Promise<boolean> {
  try {
    await db.pvpMatch.update({
      where: { id: match.id, status: 'in_progress', updatedAt: match.updatedAt },
      data: { ...extra, interactiveActives: { dice: state } as unknown as Prisma.InputJsonValue },
      // Only that it was written: the row carries the whole fight's record.
      select: { id: true },
    })
    return true
  } catch (error) {
    if ((error as { code?: string } | null)?.code === 'P2025') return false
    throw error
  }
}

/** The player's action as the app sends it; null when it is not one. */
export function readDiceAction(raw: unknown): DiceAction | null {
  const sent = (raw ?? {}) as { type?: unknown; die?: unknown; face?: unknown }
  const die = sent.die === 'a' || sent.die === 'd' ? sent.die : null
  if (!die) return null
  if (sent.type === 'reroll') return { type: 'reroll', die }
  if (sent.type === 'set' && Number.isInteger(sent.face)) return { type: 'set', die, face: sent.face as number }
  return null
}

/** Shape /pvp/match/complete already reads (StoredRound) + the dice detail. */
export interface DiceStoredRound {
  idx: number
  player_atk: string
  player_def: string
  opp_atk: string
  opp_def: string
  player_strike: {
    attackerId: string; defenderId: string; damage: number; isCrit: boolean
    targetZone?: string; defendZone?: string; outcome?: string; healAmount?: number
  }
  opp_strike: DiceStoredRound['player_strike'] | null
  attacker_hp_after: number
  defender_hp_after: number
  dice: unknown
}
