/**
 * The team's own test heroes on the live server. They are raised by hand, so
 * they do not stand in the tables among the players (Art, 2026-12-28). Names
 * are unique; search and the arena still know them.
 */
export const TEST_HERO_NAMES: string[] = ['QATester40']

/** Prisma filter: heroes who may stand in the tables. */
export const RANKED_HEROES = { characterName: { notIn: TEST_HERO_NAMES } }

/** Prisma filter: accounts who may stand in the gold table. */
export const RANKED_ACCOUNTS = { characters: { none: { characterName: { in: TEST_HERO_NAMES } } } }
