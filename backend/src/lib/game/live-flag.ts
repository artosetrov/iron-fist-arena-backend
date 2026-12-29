// Live duels (live-duel.ts) are shut until the `live_duel` feature flag opens
// them (Art, 2026-12-29: shut while the waiting screen and the Ready of both
// fighters are not built). Shut is the default: a missing flag, an inactive
// one, or one aimed at other players keeps every duel as it was, fought
// against the rival's shadow.
//
// A live duel takes two: a chair is kept, and a call rings, only between two
// players the flag is open for. Aimed at a few accounts, the flag lets them
// call each other and leaves everybody else untouched.
//
// What reads it: /pvp/match/start (whether a chair is kept), /pvp/live/presence
// (whether anything rings, and how often the app asks), `defenderOnline` of
// /social/challenges and `online` of /social/duel-link (whether the app waits
// for an answer at the curtain). The routes of a duel already at the table do
// not read it: a duel that began live is fought out live.

import { isFeatureOpen } from './feature-flags'

export const LIVE_DUEL_FLAG = 'live_duel'

/** Live duels are open for this player. */
export const liveDuelsOpen = (userId: string): Promise<boolean> => isFeatureOpen(LIVE_DUEL_FLAG, userId)

/** …and for both of them: the only case in which one waits for the other. */
export async function liveDuelsOpenForBoth(userId: string, rivalUserId: string | null | undefined): Promise<boolean> {
  if (!rivalUserId) return false
  const [mine, theirs] = await Promise.all([liveDuelsOpen(userId), liveDuelsOpen(rivalUserId)])
  return mine && theirs
}
