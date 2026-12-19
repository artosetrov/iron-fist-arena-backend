/**
 * Hero halls — the painted room a hero stands in on his card (hero page, his
 * profile as other players see it, his card on the arena). Art, 2026-12-19:
 * the room changes with the hero's level, and more rooms can be bought as
 * decoration, like portrait frames.
 *
 *  - level — free, the hero's own once he reaches the level; with no hall worn
 *            the card shows the highest one he has reached;
 *  - shop  — bought for gold or gems, owned per account (`Cosmetic`, type 'hall').
 *
 * The worn hall is per hero: `Character.heroHall` (null = by level).
 */
import type { Prisma, PrismaClient } from '@prisma/client'

export type HallSource =
  | { kind: 'level'; level: number }
  | { kind: 'shop'; currency: 'gold' | 'gems'; price: number }

export interface HeroHallDef {
  key: string
  name: string
  source: HallSource
}

// Prices sit on the frame ladder: 2,500 / 5,000 / 8,000 gold, 300 / 500 gems.
export const HERO_HALLS: readonly HeroHallDef[] = [
  { key: 'cell', name: "Prisoner's Cell", source: { kind: 'level', level: 1 } },
  { key: 'barracks', name: 'Barracks', source: { kind: 'level', level: 10 } },
  { key: 'war-chamber', name: 'War Chamber', source: { kind: 'level', level: 20 } },
  { key: 'throne', name: 'Throne Hall', source: { kind: 'level', level: 30 } },
  { key: 'hoard', name: 'Dragon Hoard', source: { kind: 'level', level: 40 } },
  { key: 'chapel', name: 'Moonlit Chapel', source: { kind: 'shop', currency: 'gold', price: 2500 } },
  { key: 'warcamp', name: "Warlord's Tent", source: { kind: 'shop', currency: 'gold', price: 5000 } },
  { key: 'crypt', name: 'Frozen Crypt', source: { kind: 'shop', currency: 'gold', price: 8000 } },
  { key: 'inferno', name: 'Infernal Forge', source: { kind: 'shop', currency: 'gems', price: 300 } },
  { key: 'sanctum', name: 'Celestial Sanctum', source: { kind: 'shop', currency: 'gems', price: 500 } },
] as const

const BY_KEY = new Map(HERO_HALLS.map((h) => [h.key, h]))

export function heroHallByKey(key: string): HeroHallDef | undefined {
  return BY_KEY.get(key)
}

/** The highest level hall this level has reached. */
export function levelHall(level: number): string {
  let best = HERO_HALLS[0].key
  for (const h of HERO_HALLS) {
    if (h.source.kind === 'level' && level >= h.source.level) best = h.key
  }
  return best
}

/**
 * The hall the card shows: the worn one when it is still valid (a level hall
 * the hero has reached, or any shop hall — ownership is checked when it is
 * worn), else the one his level has reached.
 */
export function shownHall(worn: string | null | undefined, level: number): string {
  const def = worn ? BY_KEY.get(worn) : undefined
  if (def && (def.source.kind === 'shop' || level >= def.source.level)) return def.key
  return levelHall(level)
}

type Db = Prisma.TransactionClient | PrismaClient

export async function ownedHalls(db: Db, userId: string): Promise<Set<string>> {
  const rows = await db.cosmetic.findMany({ where: { userId, type: 'hall' }, select: { refId: true } })
  return new Set(rows.map((r) => r.refId))
}
