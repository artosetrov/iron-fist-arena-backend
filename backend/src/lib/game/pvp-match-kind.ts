// =============================================================================
// pvp-match-kind.ts — revenge and challenge duels on the dice board
// =============================================================================
//
// Arena revenge and guild-hall challenges used to run on the old auto-combat:
// revenge through /pvp/prepare + /pvp/resolve with a revenge_id, a challenge
// through the accept action of /social/challenges, which fought the whole duel
// in one request. Since 2026-12-20 the app plays both as dice duels: the match
// is opened by /pvp/match/start with `revenge_id` or `challenge_id` and settled
// by /pvp/match/complete. The old endpoints answer only while dice combat is
// switched off (lib/game/old-fights.ts).
//
// The rules of each kind live here so both paths pay the same:
//   revenge   — costs stamina and never a free fight, the win pays ×REVENGE
//               gold, it spends the revenge entry and mints no new one.
//   challenge — free for the one who accepts (the challenger paid on send),
//               both sides are paid for the first ten of their day, the
//               winner's gold ×1.2, no loot, no revenge entry; the challenge
//               closes with the match.
//   friendly  — opened from a friend's link; even sides and nothing at stake
//               (lib/game/friendly-duel.ts).
//   deed      — the fight of a place beyond the wall (the Crossroads): opened
//               with a go of that place, nothing of the arena moves, the go
//               pays (lib/game/deed-duel.ts).

import type { PrismaClient } from '@prisma/client'
import { DEED_MATCH_TYPE } from './deed-duel'

export type PvpMatchKind = 'ranked' | 'revenge' | 'challenge' | 'friendly' | 'deed'

/** The winner's gold multiplier in a challenge duel (both paths). */
export const CHALLENGE_GOLD_MULTIPLIER = 1.2
/** Challenge duels a hero is paid for in a UTC day, sent and accepted together: as many as he may send. */
export const CHALLENGES_PAID_PER_DAY = 10

/**
 * Whether a challenge duel ending now still pays this hero. A duel belongs to
 * the day it was settled on, whenever it was opened. Asked before the duel's
 * own row is completed; asked after it, `alreadyIn` is 1.
 */
export async function challengeIsPaid(
  db: Pick<PrismaClient, 'pvpMatch'>, heroId: string, now: Date, alreadyIn = 0,
): Promise<boolean> {
  const today = new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate()))
  const fought = await db.pvpMatch.count({
    where: { matchType: 'challenge', status: 'completed', updatedAt: { gte: today }, OR: [{ player1Id: heroId }, { player2Id: heroId }] },
  })
  return fought - alreadyIn < CHALLENGES_PAID_PER_DAY
}

/** What a player-vs-player match is, from its stored row. */
export function pvpMatchKind(matchType: string | null | undefined, isRevenge: boolean | null | undefined): PvpMatchKind {
  if (matchType === 'friendly') return 'friendly'
  if (matchType === DEED_MATCH_TYPE) return 'deed'
  if (matchType === 'challenge') return 'challenge'
  if (isRevenge === true || matchType === 'revenge') return 'revenge'
  return 'ranked'
}

// Never a 404: from /pvp/match/start the app takes it for "no dice combat here".
export type EntryCheck =
  | { ok: true }
  | { ok: false; status: number; error: string; expired?: boolean }

/** A revenge entry the caller may spend on a duel against `opponentId`. */
export function checkRevengeEntry(
  entry: { victimId: string; attackerId: string; isUsed: boolean; expiresAt: Date } | null,
  characterId: string,
  opponentId: string,
  now: Date,
): EntryCheck {
  if (!entry) return { ok: false, status: 409, error: 'Revenge entry not found' }
  if (entry.victimId !== characterId) {
    return { ok: false, status: 403, error: 'This revenge does not belong to your character' }
  }
  if (entry.isUsed) return { ok: false, status: 400, error: 'Revenge has already been used' }
  if (entry.expiresAt <= now) return { ok: false, status: 400, error: 'Revenge has expired' }
  if (entry.attackerId !== opponentId) {
    return { ok: false, status: 400, error: 'Revenge is against another opponent' }
  }
  return { ok: true }
}

/** A pending challenge the caller may accept as a duel against `opponentId`. */
export function checkChallengeEntry(
  entry: { challengerId: string; defenderId: string; status: string; expiresAt: Date } | null,
  characterId: string,
  opponentId: string,
  now: Date,
): EntryCheck {
  if (!entry) return { ok: false, status: 409, error: 'Challenge not found' }
  if (entry.defenderId !== characterId) return { ok: false, status: 403, error: 'This challenge is not for you' }
  if (entry.status !== 'pending') {
    return { ok: false, status: 409, error: `Challenge is ${entry.status}, not pending` }
  }
  if (entry.expiresAt <= now) return { ok: false, status: 410, error: 'Challenge has expired', expired: true }
  if (entry.challengerId !== opponentId) {
    return { ok: false, status: 400, error: 'Challenge is from another player' }
  }
  return { ok: true }
}

/** A revenge win's base gold, before CHA and the other bonuses. */
export function revengeWinGold(base: number, kind: PvpMatchKind, revengeMultiplier: number): number {
  return kind === 'revenge' ? Math.floor(base * revengeMultiplier) : base
}

export interface ChallengeSide {
  level: number
  cha: number
  /** goldBonusMultiplier(user): the premium gold bonus, applied last. */
  premiumGold: number
}

export interface ChallengePay {
  gold: number
  xp: number
}

/**
 * What one side of a challenge duel earns, the same as the old accept paid:
 * win — level-scaled win gold ×1.2, CHA bonus, premium; win XP.
 * loss — level-scaled loss gold, CHA bonus, premium; loss XP.
 * No streak, first-win or event multipliers.
 */
export function challengePay(
  side: ChallengeSide,
  won: boolean,
  rewards: { PVP_WIN_BASE: number; PVP_LOSS_BASE: number; PVP_WIN_XP: number; PVP_LOSS_XP: number },
  levelScaled: (base: number, level: number) => number,
  chaGold: (gold: number, cha: number) => number,
): ChallengePay {
  if (won) {
    const base = levelScaled(rewards.PVP_WIN_BASE, side.level)
    return {
      gold: Math.floor(chaGold(Math.round(base * CHALLENGE_GOLD_MULTIPLIER), side.cha) * side.premiumGold),
      xp: levelScaled(rewards.PVP_WIN_XP, side.level),
    }
  }
  return {
    gold: Math.floor(chaGold(levelScaled(rewards.PVP_LOSS_BASE, side.level), side.cha) * side.premiumGold),
    xp: levelScaled(rewards.PVP_LOSS_XP, side.level),
  }
}
