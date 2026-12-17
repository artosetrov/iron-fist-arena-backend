import type { Prisma, PrismaClient } from '@prisma/client'
import { minRatingForTier, type TierKey, type TierRange } from './tier'

// Prices sit on the skin ladder (prisma/seed-appearances.ts SKIN_PRICING):
// uncommon 2,500 gold · rare 8,000 gold · epic 400 gems.

/**
 * Portrait frames — cosmetic arches drawn around the hero's portrait in the
 * dice duel (docs/06_game_systems/PORTRAIT_FRAMES.md).
 *
 * Ownership is per account: a `Cosmetic` row with `type = frame` and
 * `refId = <key>`. The worn frame is per hero: `Character.portraitFrame`
 * (null = the plain code-drawn ring every hero starts with).
 *
 * Three ways in:
 *  - shop    — bought from the frame picker for gold or gems;
 *  - dungeon — granted the moment a hero clears the dungeon's last boss;
 *  - rank    — granted once any hero of the account reaches the arena tier.
 *
 * The server owns the catalog and the prices; the client only knows how to
 * draw a key it has an asset for.
 */

export type FrameSource =
  | { kind: 'shop'; currency: 'gold' | 'gems'; price: number }
  | { kind: 'dungeon'; dungeonSlug: string; dungeonName: string }
  | { kind: 'rank'; tier: Exclude<TierKey, 'challenger'>; tierName: string }

export interface PortraitFrameDef {
  key: string
  name: string
  source: FrameSource
}

export const PORTRAIT_FRAMES: readonly PortraitFrameDef[] = [
  { key: 'iron-warden', name: 'Iron Warden', source: { kind: 'shop', currency: 'gold', price: 2500 } },
  { key: 'bone-carver', name: 'Bone Carver', source: { kind: 'shop', currency: 'gold', price: 8000 } },
  { key: 'dragon-hoard', name: 'Dragon Hoard', source: { kind: 'shop', currency: 'gems', price: 400 } },
  { key: 'fungal-grotto', name: 'Fungal Grotto', source: { kind: 'dungeon', dungeonSlug: 'fungal_grotto', dungeonName: 'Fungal Grotto' } },
  { key: 'frozen-abyss', name: 'Frozen Abyss', source: { kind: 'dungeon', dungeonSlug: 'frozen_abyss', dungeonName: 'Frozen Abyss' } },
  { key: 'infernal-throne', name: 'Infernal Throne', source: { kind: 'dungeon', dungeonSlug: 'infernal_throne', dungeonName: 'Infernal Throne' } },
  { key: 'arena-gold', name: 'Gilded Laurel', source: { kind: 'rank', tier: 'gold', tierName: 'Gold' } },
  { key: 'arena-diamond', name: 'Diamond Edge', source: { kind: 'rank', tier: 'diamond', tierName: 'Diamond' } },
  { key: 'arena-grandmaster', name: 'Crowned Skull', source: { kind: 'rank', tier: 'grandmaster', tierName: 'Grandmaster' } },
] as const

const BY_KEY = new Map(PORTRAIT_FRAMES.map((f) => [f.key, f]))

export function portraitFrameByKey(key: string): PortraitFrameDef | undefined {
  return BY_KEY.get(key)
}

/** A worn frame the client can draw, or null (unknown / retired keys read as none). */
export function wearableFrame(key: string | null | undefined): string | null {
  return key && BY_KEY.has(key) ? key : null
}

type Db = Prisma.TransactionClient | PrismaClient

async function grantMissing(db: Db, userId: string, keys: string[]): Promise<string[]> {
  if (keys.length === 0) return []
  const have = await db.cosmetic.findMany({
    where: { userId, type: 'frame', refId: { in: keys } },
    select: { refId: true },
  })
  const owned = new Set(have.map((c) => c.refId))
  const fresh = keys.filter((k) => !owned.has(k))
  if (fresh.length > 0) {
    await db.cosmetic.createMany({
      data: fresh.map((refId) => ({ userId, type: 'frame' as const, refId })),
    })
  }
  return fresh
}

/** Frames whose rank this rating has reached. `ranges` = the live ladder (getPvpLadderRanges). */
export function rankFramesForRating(rating: number, ranges?: readonly TierRange[]): string[] {
  return PORTRAIT_FRAMES.filter(
    (f) => f.source.kind === 'rank' && rating >= minRatingForTier(f.source.tier, ranges),
  ).map((f) => f.key)
}

/** The frame a dungeon pays for a full clear, if it has one. */
export function dungeonFrameFor(dungeonSlug: string): string | null {
  const f = PORTRAIT_FRAMES.find((d) => d.source.kind === 'dungeon' && d.source.dungeonSlug === dungeonSlug)
  return f?.key ?? null
}

/** Grant the dungeon's frame on a full clear. Safe to call on every clear. Returns newly granted keys. */
export async function grantDungeonClearFrame(db: Db, userId: string, dungeonSlug: string): Promise<string[]> {
  const key = dungeonFrameFor(dungeonSlug)
  return key ? grantMissing(db, userId, [key]) : []
}

/** Grant every rank frame this rating has reached. Returns newly granted keys. */
export async function grantRankFrames(
  db: Db,
  userId: string,
  rating: number,
  ranges?: readonly TierRange[],
): Promise<string[]> {
  return grantMissing(db, userId, rankFramesForRating(rating, ranges))
}

/**
 * Catch-up for heroes who earned a frame before frames existed (or on a path
 * that has no hook): rank frames from each hero's peak rating, dungeon
 * frames from a completed DungeonProgress row. Called from /game/init and the
 * frame list. Returns the account's full owned set.
 */
export async function syncEarnedFrames(
  db: Db,
  userId: string,
  ranges?: readonly TierRange[],
): Promise<Set<string>> {
  const heroes = await db.character.findMany({
    where: { userId },
    select: { id: true, pvpRating: true, highestPvpRank: true },
  })
  // highestPvpRank is the hero's peak rating: a frame once reached stays earned.
  const topRating = heroes.reduce((m, h) => Math.max(m, h.pvpRating, h.highestPvpRank), 0)
  const dungeonSlugs = PORTRAIT_FRAMES.flatMap((f) => (f.source.kind === 'dungeon' ? [f.source.dungeonSlug] : []))
  const cleared = heroes.length
    ? await db.dungeonProgress.findMany({
        where: { characterId: { in: heroes.map((h) => h.id) }, completed: true, dungeonId: { in: dungeonSlugs } },
        select: { dungeonId: true },
      })
    : []
  const earned = new Set<string>(rankFramesForRating(topRating, ranges))
  for (const row of cleared) {
    const key = dungeonFrameFor(row.dungeonId)
    if (key) earned.add(key)
  }
  await grantMissing(db, userId, [...earned])
  const all = await db.cosmetic.findMany({ where: { userId, type: 'frame' }, select: { refId: true } })
  return new Set(all.map((c) => c.refId))
}
