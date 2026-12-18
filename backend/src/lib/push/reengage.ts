// =============================================================================
// reengage.ts — the automatic "come back" push: who gets one, and which
// =============================================================================
//
// Since launch no push had ever been sent: the only senders were admin
// campaigns. A player who closed the game had nothing to bring them back
// (first-session funnel, 2026-12-18). These rules are deliberately quiet:
// one message a day at most, three in a row at most, then silence until the
// player plays again. The cron route gathers the facts; this file decides.

export const REENGAGE = {
  /** Hours without activity before the first push. */
  INACTIVE_HOURS: 20,
  /** Hours between two automatic pushes to the same player. */
  COOLDOWN_HOURS: 23,
  /** Automatic pushes since the player's last activity before we stop. */
  MAX_UNANSWERED: 3,
  /** Players gone longer than this are left alone. */
  MAX_INACTIVE_DAYS: 7,
  /** A new account gets the day-two message while it is younger than this. */
  DAY_TWO_WINDOW_HOURS: 48,
  /** live-config switch. Off until an operator sets it to true. */
  CONFIG_KEY: 'push.reengage_enabled',
} as const

export type ReengageKind = 'day_two' | 'mine_ready' | 'stamina_full'

/**
 * The only texts this system sends. The cron also recognises its own earlier
 * pushes in push_logs by these bodies, so changing a body restarts that
 * message's count for players already pushed.
 */
export const REENGAGE_MESSAGES: Record<ReengageKind, { title: string; body: string }> = {
  day_two: { title: 'Hexbound', body: 'Your day 2 tribute is ready. Claim it before it resets.' },
  mine_ready: { title: 'Hexbound', body: 'Your mine cart is full. Come collect the gold.' },
  stamina_full: { title: 'Hexbound', body: 'Your stamina is full. The arena is waiting.' },
}

export interface ReengageCandidate {
  accountCreatedAt: Date
  /** Latest activity across the account's characters. */
  lastActiveAt: Date
  staminaFull: boolean
  mineReady: boolean
  /** Automatic pushes sent after `lastActiveAt`. */
  pushesSinceActive: number
  lastPushAt: Date | null
}

const HOUR_MS = 3_600_000

/** Which message this player should get now, or null for none. */
export function pickReengageMessage(c: ReengageCandidate, now: Date): ReengageKind | null {
  const inactiveMs = now.getTime() - c.lastActiveAt.getTime()
  if (inactiveMs < REENGAGE.INACTIVE_HOURS * HOUR_MS) return null
  if (inactiveMs > REENGAGE.MAX_INACTIVE_DAYS * 24 * HOUR_MS) return null
  if (c.pushesSinceActive >= REENGAGE.MAX_UNANSWERED) return null
  if (c.lastPushAt && now.getTime() - c.lastPushAt.getTime() < REENGAGE.COOLDOWN_HOURS * HOUR_MS) return null

  const accountAgeMs = now.getTime() - c.accountCreatedAt.getTime()
  if (c.pushesSinceActive === 0 && accountAgeMs < REENGAGE.DAY_TWO_WINDOW_HOURS * HOUR_MS) return 'day_two'
  if (c.mineReady) return 'mine_ready'
  if (c.staminaFull) return 'stamina_full'
  return null
}
