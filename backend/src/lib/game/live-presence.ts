// Who is in the game right now, and whose call still rings (the rules of the
// table itself are in live-duel.ts). Nothing is imported here, so a route that
// only asks "is he online?" does not carry the dice with it.

/** A hero is "in the game" this long after his last presence call. */
export const ONLINE_MS = 15_000
/** `last_active_at` is not rewritten more often than this. */
export const PRESENCE_WRITE_MS = 4_000
/** A fresh challenge rings on the defender's screen this long; after it, it is a letter like any other. */
export const RING_MS = 45_000
/** How often the app is asked to say "I am here" (the answer to each call carries it). */
export const PRESENCE_EVERY_MS = 5_000
/** …and how often while live duels are shut for the player: nothing can ring, so it only asks whether that changed. */
export const PRESENCE_SHUT_EVERY_MS = 60_000

export function isOnline(lastActiveAt: Date | null | undefined, now: number): boolean {
  return !!lastActiveAt && now - lastActiveAt.getTime() <= ONLINE_MS
}

/** A challenge sent a moment ago by somebody still in the game rings; later it is a letter. */
export function challengeRings(
  challenge: { createdAt: Date; expiresAt: Date; status: string },
  challengerLastActiveAt: Date | null | undefined,
  now: number,
): boolean {
  return challenge.status === 'pending'
    && challenge.expiresAt.getTime() > now
    && now - challenge.createdAt.getTime() <= RING_MS
    && isOnline(challengerLastActiveAt, now)
}
