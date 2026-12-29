// =============================================================================
// dungeon-room.ts — what lies in a slain boss's room (Art, 2026-12-25)
//
//   grave  half of the boss's gold and his trophy, every lap
//   chest  random gear, every lap: none, one or two; without a piece of gear
//          (empty, or only a shard) some gold
//   sack   the other half of the gold, only the first time
//   gems   one crystal at three bosses of a dungeon, once per account
//
// Everything is in the bag the moment he falls. The app is told where each
// thing lies and shows it by a tap, so a closed app loses nothing.
//
// The economy stays where it was: grave + sack are the old boss gold, the chest
// is the old random drop with the same average. New are only the gold of an
// empty chest and the crystals (30 per account over ten dungeons).
// =============================================================================

import type { PrismaClient } from '@prisma/client'
import { dropChance, persistCertainLoot, type LootResponseItem } from './loot'

/** Bosses with a crystal in their room. */
export const CRYSTAL_FLOORS = [3, 6, 10]

/** How many items a chest holds, for a roll of 0…1. The average is `chance`. */
export function chestCount(roll: number, chance: number, two: number): 0 | 1 | 2 {
  const both = Math.min(two, chance / 2)
  if (roll < both) return 2
  return roll < chance - both ? 1 : 0
}

export async function openChest(
  prisma: PrismaClient,
  hero: { id: string; level: number; luk: number },
  chest: { difficulty: string; isFinal: boolean; bossLevel?: number | null },
  laps: { CHEST_TWO: number; CHEST_TWO_FINAL: number },
  rng: () => number = Math.random,
): Promise<LootResponseItem[]> {
  const chance = await dropChance(chest.isFinal ? 'boss' : `dungeon_${chest.difficulty}`, hero.luk)
  const count = chestCount(rng(), chance, chest.isFinal ? laps.CHEST_TWO_FINAL : laps.CHEST_TWO)
  const items: LootResponseItem[] = []
  // One after the other: the second must see the slot the first has taken.
  for (let i = 0; i < count; i++) {
    // Gear from the levels around the boss and the hero (loot-fit.ts): a boss
    // far under him drops nothing he would wear.
    const item = await persistCertainLoot(prisma, hero.id, hero.level, chest.bossLevel)
    if (item) items.push(item)
  }
  return items
}

/** Where the boss's gold lies. An odd coin stays in the grave. */
export function splitGold(gold: number, hasSack: boolean): { grave: number; sack: number } {
  const sack = hasSack ? Math.floor(gold / 2) : 0
  return { grave: gold - sack, sack }
}

/** Whether the chest held gear. A shard is not gear: the chest's gold lies under it. */
export const chestHasGear = (items: LootResponseItem[]): boolean => items.some((item) => item.type !== 'shard')
