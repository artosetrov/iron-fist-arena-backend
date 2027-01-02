/**
 * The arena's own fighters: heroes in the database that no player stands behind.
 * Their accounts were made with this provider. The app draws an eye over every rival:
 * drowned for a bot, open or shut for a living player who is here or away (Art, 2026-12-29).
 */
export const BOT_PROVIDER = 'bot'

/** For a Prisma select of a character: enough to tell whose hero this is. */
export const OWNER_KIND = { user: { select: { authProvider: true } } } as const

export const isBotAccount = (user: { authProvider?: string | null } | null | undefined): boolean =>
  user?.authProvider === BOT_PROVIDER

/** A player is here for this long after his hero last asked for something. */
export const ONLINE_MS = 15 * 60_000

/** For a Prisma select of a character: whose hero he is and when he was last here. */
export const RIVAL_EYE = { ...OWNER_KIND, lastActiveAt: true, lastPlayed: true } as const

type Seen = { user?: { authProvider?: string | null } | null; lastActiveAt?: Date | null; lastPlayed?: Date | null }

/** What the app draws the eye from. The times themselves stay on the server. */
export function rivalEye(hero: Seen | null | undefined, now = Date.now()): { isBot: boolean; isOnline: boolean | null } {
  const isBot = isBotAccount(hero?.user)
  if (isBot || !hero) return { isBot, isOnline: null }
  const seen = Math.max(hero.lastActiveAt?.getTime() ?? 0, hero.lastPlayed?.getTime() ?? 0)
  return { isBot, isOnline: now - seen < ONLINE_MS }
}

/** Nobody reads a bot's letters and nobody accepts for him (Art, 2026-12-28). */
export const BOT_TAKES_NO_LETTERS = "This is the arena's own fighter. He does not read letters."
export const BOT_TAKES_NO_ALLIES = "This is the arena's own fighter. He takes no allies."
/** A challenge costs stamina and waits a day for an answer that never comes. */
export const BOT_TAKES_NO_CHALLENGES = "This is the arena's own fighter. Meet him in the arena."

type Owned = { user?: { authProvider?: string | null } | null }

/**
 * A hero for the Guild Hall, without his account; null for the arena's own fighter.
 * No bots in the guild (Art, 2026-12-30): requests and letters sent to them before the
 * refusals above are still in the database and are left out of its lists.
 */
export function guildHero<T extends Owned>(hero: T): Omit<T, 'user'> | null {
  const { user, ...rest } = hero
  return isBotAccount(user) ? null : rest
}
