// =============================================================================
// skargath/raid.ts — the hand that opens the door, and what a win gives
// =============================================================================
//
// Art, 2026-12-26:
//   - only the one who opens the door needs the hand (five finger bones);
//   - a win always gives a piece of Skargath's Hide, never one the hero has
//     while there is one he lacks: six wins, a whole set;
//   - one hand serves several wins. It holds six; every win burns one, a
//     defeat burns nothing;
//   - no daily limit. The bones are the limit.
//
// This step: one living player and three shades. The shades take nothing.
// Shut to everybody until the `skargath_raid` flag opens it. Five bosses
// give the bones (fingers.ts); the `skargath_test_bones` flag, aimed at a
// tester's account, makes the five always there. ECONOMY_RULES R24.
//
// The dice are the server's: it throws them, plays the shades and Skargath and
// sends the app only the throws up to the player's next choice. The app draws
// the same fight from them (rules.ts).

import { randomInt } from 'node:crypto'
import { Prisma } from '@prisma/client'
import { BROOD_ITEMS, type BroodItem } from '../brood-sets'
import { rollItemStats } from '../item-stats'
import type { LootResponseItem } from '../loot'
import { ORDER, type RaidState, type Rnd, type Seat, type TornPiece } from './rules'

export const RAID_FLAG = 'skargath_raid'
export const TEST_BONES_FLAG = 'skargath_test_bones'
export const RAID_GAME_TYPE = 'skargath_raid'
/** The level the Hide is worn at. */
export const RAID_LEVEL = 50
/** Wins in one hand: enough to dress one hero whole. */
export const HAND_WINS = 6
/** A raid left on the table is over after this. */
export const RAID_TTL_MS = 2 * 60 * 60 * 1000

/** The order of the app's lock. */
export const BONES = ['pinky', 'ring', 'middle', 'forefinger', 'thumb'] as const
export type Bones = Record<(typeof BONES)[number], number>

/** What the lock shows. A tester always has one of each. */
export const bonesShown = (hand: Bones | null, testBones: boolean): number[] =>
  BONES.map((b) => Math.max(testBones ? 1 : 0, hand?.[b] ?? 0))

/** A raid as it lies in `minigame_sessions.secret_data`. */
export interface RaidRow {
  seat: Seat
  state: RaidState
  /** How many choices have been taken, and what the last one brought (a lost answer is asked for again). */
  step: number
  throws: number[]
}

export const seatOf = (heroClass: string): Seat | null => ORDER.find((k) => k === heroClass) ?? null

export function parseRaid(raw: unknown): RaidRow | null {
  const r = raw as RaidRow | null
  return r && typeof r === 'object' && seatOf(r.seat) && r.state?.heroes && Number.isInteger(r.step) && Array.isArray(r.throws) ? r : null
}

/**
 * Throws are whole numbers from 0 to 59, so both a six-sided and a three-sided
 * pick are even, and the app gets the very same number back from the wire.
 */
export const THROW_SIDES = 60
export const throwValue = (t: number) => (t + 0.5) / THROW_SIDES
export function recordedDice(): { rnd: Rnd; throws: number[] } {
  const throws: number[] = []
  return {
    throws,
    rnd: () => {
      const t = randomInt(THROW_SIDES)
      throws.push(t)
      return throwValue(t)
    },
  }
}

// --- Loot --------------------------------------------------------------------

const HIDE = BROOD_ITEMS.filter((i) => i.set === 'skargaths_hide')

/** The six pieces of the Hide this class wears. */
export const hideFor = (seat: Seat): BroodItem[] => HIDE.filter((i) => i.cls === null || i.cls === seat)

/** One he lacks; the place the Hand tore first, if he lacks that. With all six, any. */
export function pickPiece(seat: Seat, owned: ReadonlySet<string>, torn: TornPiece | undefined, rnd: Rnd): BroodItem {
  const all = hideFor(seat)
  const lack = all.filter((i) => !owned.has(i.catalogId))
  const wanted = lack.find((i) => i.slot === torn)
  if (wanted) return wanted
  const from = lack.length ? lack : all
  return from[Math.min(from.length - 1, Math.floor(rnd() * from.length))]
}

type Tx = Prisma.TransactionClient

/** The Hide this hero holds: in his bag, on him, or in the account's shared chest. */
export async function ownedHide(tx: Tx, characterId: string, userId: string): Promise<Set<string>> {
  const ids = { in: HIDE.map((i) => i.catalogId) }
  const [bag, chest] = await Promise.all([
    tx.equipmentInventory.findMany({ where: { characterId, item: { catalogId: ids } }, select: { item: { select: { catalogId: true } } } }),
    tx.stashItem.findMany({ where: { userId, item: { catalogId: ids } }, select: { item: { select: { catalogId: true } } } }),
  ])
  return new Set([...bag, ...chest].map((r) => r.item.catalogId))
}

/**
 * Puts the piece in the bag. Unlike other drops it never turns into a shard:
 * a win always gives its piece, so a bag that filled up meanwhile takes one
 * more. A raid does not start with a full bag.
 */
export async function grantPiece(tx: Tx, characterId: string, piece: BroodItem): Promise<LootResponseItem> {
  const item = await tx.item.findUnique({ where: { catalogId: piece.catalogId } })
  if (!item) throw new Error(`${piece.catalogId} is not in the catalog`)
  const rolled = rollItemStats(item.baseStats, item.rarity)
  const row = await tx.equipmentInventory.create({
    data: {
      characterId, itemId: item.id, upgradeLevel: 0, durability: 100, maxDurability: 100, isEquipped: false,
      rolledStats: Object.keys(rolled).length > 0 ? rolled : Prisma.JsonNull,
    },
  })
  return {
    id: row.id, name: item.itemName, type: item.itemType, item_type: item.itemType, rarity: item.rarity,
    item_level: item.itemLevel, upgrade_level: 0, base_stats: (item.baseStats as Record<string, number>) ?? {},
    rolled_stats: rolled, image_key: item.imageKey, image_url: item.imageUrl, sell_price: item.sellPrice, shard: null,
  }
}

// --- Errors of the routes ----------------------------------------------------

export const RAID_ERRORS: Record<string, [status: number, message: string]> = {
  NOT_FOUND: [404, 'Character not found'],
  FORBIDDEN: [403, 'Forbidden'],
  LOCKED: [403, `Skargath waits for level ${RAID_LEVEL}`],
  NO_BONES: [409, 'The lock wants all five bones'],
  HAND_WHOLE: [409, 'The hand still holds'],
  NO_HAND: [409, 'The lock wants a hand'],
  BAG_FULL: [409, 'Make room in your bag first. He always leaves something.'],
  NO_RAID: [404, 'This raid is not on the table'],
  RAID_OVER: [409, 'This raid is over'],
  OUT_OF_STEP: [409, 'The table has moved on'],
  NOT_NOW: [409, 'Not now'],
}

/** The hero, locked for the length of the transaction, and checked to be the caller's and grown enough. */
export async function lockHero(tx: Tx, characterId: string, userId: string) {
  const [hero] = await tx.$queryRaw<Array<{ user_id: string; level: number; class: string; inventory_slots: number; bag_grid?: boolean; bag_rows?: number }>>`
    SELECT user_id, level, class::text AS class, inventory_slots, bag_grid, bag_rows FROM characters WHERE id = ${characterId} FOR UPDATE`
  if (!hero) throw new Error('NOT_FOUND')
  if (hero.user_id !== userId) throw new Error('FORBIDDEN')
  const seat = seatOf(hero.class)
  if (hero.level < RAID_LEVEL || !seat) throw new Error('LOCKED')
  return { seat, slots: hero.inventory_slots, bagGrid: hero.bag_grid ?? false, bagRows: hero.bag_rows ?? 0 }
}
