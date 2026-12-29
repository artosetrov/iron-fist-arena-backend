/**
 * The arena's own fighters: heroes in the database that no player stands behind.
 * Their accounts were made with this provider. The app marks them with an eye and the
 * living with nothing (Art, 2026-12-29).
 */
export const BOT_PROVIDER = 'bot'

/** For a Prisma select of a character: enough to tell whose hero this is. */
export const OWNER_KIND = { user: { select: { authProvider: true } } } as const

export const isBotAccount = (user: { authProvider?: string | null } | null | undefined): boolean =>
  user?.authProvider === BOT_PROVIDER

/** Nobody reads a bot's letters and nobody accepts for him (Art, 2026-12-28). */
export const BOT_TAKES_NO_LETTERS = "This is the arena's own fighter. He does not read letters."
export const BOT_TAKES_NO_ALLIES = "This is the arena's own fighter. He takes no allies."
/** A challenge costs stamina and waits a day for an answer that never comes. */
export const BOT_TAKES_NO_CHALLENGES = "This is the arena's own fighter. Meet him in the arena."
