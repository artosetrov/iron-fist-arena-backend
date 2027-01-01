// =============================================================================
// dungeon-loot.ts — what each dungeon boss drops
//
// One table for both sides: the server rolls it when a boss falls
// (rollBossTrophy) and /api/dungeons/list sends it to the app, so a boss card
// can only promise what the roll really gives. Until 2026-12-24 the cards named
// 27 items that did not exist and the server gave random gear.
//
// A boss makes two separate rolls:
//   1. its trophy, at the chance printed here (luck does not change it);
//   2. random gear for the hero's level (rollAndPersistLoot): drop_chances.*
//      plus luck. Both can land.
//
// ECONOMY_RULES R6.4: nothing under 5% without another way to get it, so 5% is
// the floor of this table.
// =============================================================================

import { Prisma, type PrismaClient } from '@prisma/client'
import { FALLEN_ITEMS, FALLEN_LOOT } from './fallen-hundred'
import { getDropChancesConfig, getDungeonLapsConfig } from './live-config'
import { rollItemStats } from './item-stats'
import type { LootResponseItem } from './loot'
import { openBag } from './bag'

export interface TrophyItem {
  catalogId: string
  name: string
  type: 'weapon' | 'chest' | 'accessory' | 'amulet' | 'necklace' | 'relic'
  rarity: 'common' | 'uncommon' | 'rare' | 'epic' | 'legendary'
  level: number
  stats: Record<string, number>
  sellPrice: number
  imageKey: string
  description: string
}

/**
 * Items that exist only as boss trophies: never in the shop, never in the
 * random pool (`drop_chance` 0). No class lock: whoever wins one can wear it.
 * The rows are inserted by migration 20261224_dungeon_trophies; a test keeps
 * the two equal. Stats sit on the catalog's curve for the slot and level.
 */
export const TROPHY_ITEMS: TrophyItem[] = [
  // Training Camp
  { catalogId: 'trophy_rusty_blade', name: 'Rusty Blade', type: 'weapon', rarity: 'common', level: 2, stats: { str: 3, agi: 2 }, sellPrice: 30, imageKey: 'wpn_rusty_sword', description: 'The golem wore it as a finger.' },
  { catalogId: 'trophy_venom_vial', name: 'Venom Vial', type: 'relic', rarity: 'uncommon', level: 3, stats: { agi: 2, luk: 2 }, sellPrice: 75, imageKey: 'loot-venom-vial', description: 'Still warm. Keep the cork in.' },
  { catalogId: 'trophy_bone_shield', name: 'Bone Shield', type: 'accessory', rarity: 'uncommon', level: 4, stats: { vit: 5, end: 3 }, sellPrice: 85, imageKey: 'loot-bone-shield', description: 'Ribs, wire and stubbornness.' },
  { catalogId: 'trophy_fire_scroll', name: 'Fire Scroll', type: 'relic', rarity: 'uncommon', level: 5, stats: { int: 3, wis: 2 }, sellPrice: 95, imageKey: 'loot-fire-scroll', description: 'The imp signed it. The signature is still burning.' },
  { catalogId: 'trophy_mage_wand', name: 'Mage Wand', type: 'weapon', rarity: 'rare', level: 6, stats: { int: 10, wis: 4 }, sellPrice: 225, imageKey: 'loot-mage-wand', description: 'Pulled out of a scarecrow that had ideas.' },
  { catalogId: 'trophy_arcane_scroll', name: 'Arcane Scroll', type: 'relic', rarity: 'rare', level: 6, stats: { int: 5, wis: 4, luk: 1 }, sellPrice: 240, imageKey: 'loot-arcane-scroll', description: 'Nobody taught the scarecrow to read. It read anyway.' },
  { catalogId: 'trophy_shadow_dagger', name: 'Shadow Dagger', type: 'weapon', rarity: 'rare', level: 7, stats: { agi: 9, luk: 5 }, sellPrice: 275, imageKey: 'loot-shadow-dagger', description: 'It arrives before the hand does.' },
  { catalogId: 'trophy_iron_plate', name: 'Iron Plate', type: 'chest', rarity: 'rare', level: 8, stats: { vit: 11, end: 6, str: 3 }, sellPrice: 290, imageKey: 'loot-iron-plate', description: 'The gatekeeper will not be needing it.' },
  { catalogId: 'trophy_plague_elixir', name: 'Plague Elixir', type: 'relic', rarity: 'epic', level: 9, stats: { agi: 7, luk: 6, vit: 4 }, sellPrice: 560, imageKey: 'loot-plague-elixir', description: 'Do not drink. Do not smell. Do not lose.' },
  { catalogId: 'trophy_wardens_blade', name: "Warden's Blade", type: 'weapon', rarity: 'epic', level: 10, stats: { str: 16, agi: 8, luk: 4 }, sellPrice: 625, imageKey: 'loot-wardens-blade', description: 'He taught everyone. It taught him.' },
  // Desecrated Catacombs
  { catalogId: 'trophy_crypt_sword', name: 'Crypt Sword', type: 'weapon', rarity: 'uncommon', level: 11, stats: { str: 9, agi: 3 }, sellPrice: 150, imageKey: 'loot-crypt-sword', description: 'Buried with its owner. Twice.' },
  { catalogId: 'trophy_ghoul_hide', name: 'Ghoul Hide', type: 'chest', rarity: 'rare', level: 12, stats: { vit: 12, end: 6, str: 4 }, sellPrice: 390, imageKey: 'loot-ghoul-hide', description: 'Tough, warm and still a little hungry.' },
  { catalogId: 'trophy_wail_scroll', name: 'Wail Scroll', type: 'relic', rarity: 'uncommon', level: 13, stats: { int: 5, wis: 3 }, sellPrice: 165, imageKey: 'loot-wail-scroll', description: 'Read it quietly. It will not return the favour.' },
  { catalogId: 'trophy_knights_edge', name: "Knight's Edge", type: 'weapon', rarity: 'rare', level: 14, stats: { str: 14, agi: 6 }, sellPrice: 420, imageKey: 'loot-knights-edge', description: 'The knight fell. The edge did not.' },
  { catalogId: 'trophy_death_thread', name: 'Death Thread', type: 'necklace', rarity: 'rare', level: 15, stats: { wis: 6, int: 5, vit: 5 }, sellPrice: 430, imageKey: 'loot-death-thread', description: 'The Weaver sews with nothing else.' },
  { catalogId: 'trophy_wraith_blade', name: 'Wraith Blade', type: 'weapon', rarity: 'epic', level: 16, stats: { agi: 19, luk: 9, str: 8 }, sellPrice: 840, imageKey: 'loot-wraith-blade', description: 'You feel the cold first and the cut later.' },
  { catalogId: 'trophy_bone_armor', name: 'Bone Armor', type: 'chest', rarity: 'epic', level: 17, stats: { vit: 18, end: 9, str: 6 }, sellPrice: 890, imageKey: 'loot-bone-armor', description: 'One hundred men stand between you and the next blow.' },
  { catalogId: 'trophy_necrotic_tome', name: 'Necrotic Tome', type: 'relic', rarity: 'epic', level: 18, stats: { int: 12, wis: 8, luk: 3 }, sellPrice: 820, imageKey: 'loot-necrotic-tome', description: 'The pages turn when the room is empty.' },
  { catalogId: 'trophy_lich_scythe', name: 'Lich Scythe', type: 'weapon', rarity: 'legendary', level: 20, stats: { int: 33, wis: 15, luk: 10 }, sellPrice: 2500, imageKey: 'loot-lich-scythe', description: 'Verath harvested a kingdom with it. The field is yours now.' },
  // Volcanic Forge
  { catalogId: 'trophy_ember_rune', name: 'Ember Rune', type: 'amulet', rarity: 'uncommon', level: 21, stats: { vit: 6, str: 5 }, sellPrice: 210, imageKey: 'loot-ember-rune', description: 'A spark that forgot to go out.' },
  { catalogId: 'trophy_slag_plate', name: 'Slag Plate', type: 'chest', rarity: 'rare', level: 22, stats: { vit: 15, end: 9, str: 4 }, sellPrice: 640, imageKey: 'loot-slag-plate', description: 'Ugly. Heavy. Works.' },
  { catalogId: 'trophy_hound_fang', name: 'Hound Fang', type: 'weapon', rarity: 'rare', level: 23, stats: { agi: 17, luk: 8, str: 3 }, sellPrice: 620, imageKey: 'loot-hound-fang', description: 'It still pulls toward the smell of blood.' },
  { catalogId: 'trophy_lava_scroll', name: 'Lava Burst Scroll', type: 'relic', rarity: 'uncommon', level: 24, stats: { int: 7, wis: 4 }, sellPrice: 230, imageKey: 'loot-lava-scroll', description: 'Written on stone. Paper kept leaving.' },
  { catalogId: 'trophy_obsidian_blade', name: 'Obsidian Blade', type: 'weapon', rarity: 'epic', level: 25, stats: { str: 30, agi: 13, luk: 6 }, sellPrice: 1250, imageKey: 'loot-obsidian-blade', description: 'Black glass with a grudge.' },
  { catalogId: 'trophy_magma_core', name: 'Magma Core', type: 'amulet', rarity: 'epic', level: 26, stats: { vit: 13, str: 8, cha: 6 }, sellPrice: 1050, imageKey: 'loot-magma-core', description: 'The worm had one heart. It beats at your throat now.' },
  { catalogId: 'trophy_cinder_mail', name: 'Cinder Mail', type: 'chest', rarity: 'epic', level: 27, stats: { vit: 25, end: 13, str: 8 }, sellPrice: 1400, imageKey: 'loot-cinder-mail', description: 'Every ring was quenched in someone.' },
  { catalogId: 'trophy_titan_hammer', name: 'Titan Hammer', type: 'weapon', rarity: 'epic', level: 28, stats: { str: 34, vit: 12, end: 8 }, sellPrice: 1450, imageKey: 'loot-titan-hammer', description: 'The mountain used it to knock.' },
  { catalogId: 'trophy_pyrox_greatsword', name: 'Pyrox Greatsword', type: 'weapon', rarity: 'legendary', level: 30, stats: { str: 42, agi: 16, vit: 12, luk: 8 }, sellPrice: 3750, imageKey: 'loot-pyrox-greatsword', description: 'The Eternal ended. This did not.' },
]

/** The old trophies and the 66 things of the fallen. */
export const TROPHY_CATALOG_IDS: string[] = [...TROPHY_ITEMS, ...FALLEN_ITEMS].map((i) => i.catalogId)
const TROPHY_ID_SET = new Set(TROPHY_CATALOG_IDS)

/** A boss trophy is won, never bought. */
export function isTrophyItem(catalogId: string): boolean {
  return TROPHY_ID_SET.has(catalogId)
}

export interface BossDrop {
  /** Boss number, 1…10. */
  floor: number
  catalogId: string
  /** Percent, exactly what the app prints. */
  chance: number
}

const drop = (floor: number, catalogId: string, chance: number): BossDrop => ({ floor, catalogId, chance })

/**
 * dungeon slug → its bosses' trophies: every boss of the ten dungeons keeps the
 * thing of one hero he has killed (fallen-hundred.ts). Until 2026-12-26 the
 * later dungeons dropped level 15–22 gear from the shop, and two dropped nothing.
 */
export const DUNGEON_LOOT: Record<string, BossDrop[]> = FALLEN_LOOT

export function bossDrops(dungeonId: string, floor: number): BossDrop[] {
  return (DUNGEON_LOOT[dungeonId] ?? []).filter((d) => d.floor === floor)
}

/** Laps without each trophy; HAD once the hero has had it. */
export type TrophyMisses = Record<string, number>
export const HAD = -1

/**
 * The first boss a hero ever fells always gives his trophy, until the hero has
 * had it: a first chest that opened on nothing in every second game taught that
 * chests are empty. A common-level pair of gloves, no weight in the economy.
 */
export const SURE_FIRST_TROPHY = 'fallen_practice_wraps'

/** The chance now: the printed one, plus `pity` points for every lap without it. */
export function trophyChance(drop: BossDrop, misses: TrophyMisses, pity: number): number {
  if (drop.catalogId === SURE_FIRST_TROPHY && misses[drop.catalogId] !== HAD) return 100
  return Math.min(100, drop.chance + Math.max(0, misses[drop.catalogId] ?? 0) * pity)
}

/** One roll for the boss: at most one trophy, each at its chance. */
export function pickBossTrophy(
  dungeonId: string,
  floor: number,
  rng: () => number = Math.random,
  chance: (d: BossDrop) => number = (d) => d.chance,
): BossDrop | null {
  let roll = rng() * 100
  for (const d of bossDrops(dungeonId, floor)) {
    if (roll < chance(d)) return d
    roll -= chance(d)
  }
  return null
}

/**
 * How long the hero has gone without each of these trophies. One lying in the
 * bag counts as had, whatever the notes say: they began on 2026-12-25.
 */
export async function loadTrophyMisses(
  prisma: PrismaClient,
  characterId: string,
  dungeonId: string,
  catalogIds: string[],
): Promise<TrophyMisses> {
  if (catalogIds.length === 0) return {}
  const [row, held] = await Promise.all([
    prisma.dungeonProgress.findUnique({
      where: { characterId_dungeonId: { characterId, dungeonId } },
      select: { trophyMisses: true },
    }),
    prisma.equipmentInventory.findMany({
      where: { characterId, item: { catalogId: { in: catalogIds } } },
      select: { item: { select: { catalogId: true } } },
    }),
  ])
  const misses = { ...((row?.trophyMisses as TrophyMisses | null) ?? {}) }
  for (const h of held) misses[h.item.catalogId] = HAD
  return misses
}

/**
 * Roll the boss's trophy and put it in the bag. Null when it did not drop. A
 * full bag turns it into a shard of its rarity, like any other drop. A lap
 * without it raises the chance of the next one, until the hero has had it.
 */
export async function rollBossTrophy(
  prisma: PrismaClient,
  characterId: string,
  dungeonId: string,
  floor: number,
  rng: () => number = Math.random,
): Promise<LootResponseItem | null> {
  const drops = bossDrops(dungeonId, floor)
  if (drops.length === 0) return null
  const [misses, laps] = await Promise.all([
    loadTrophyMisses(prisma, characterId, dungeonId, drops.map((d) => d.catalogId)),
    getDungeonLapsConfig(),
  ])
  const won = pickBossTrophy(dungeonId, floor, rng, (d) => trophyChance(d, misses, laps.PITY_POINTS))
  const given = won ? await grantCatalogItem(prisma, characterId, won.catalogId) : null

  // A shard from a full bag is not the trophy: the wait goes on.
  for (const d of drops) {
    if (given && !given.shard && d.catalogId === won?.catalogId) misses[d.catalogId] = HAD
    else if (misses[d.catalogId] !== HAD) misses[d.catalogId] = (misses[d.catalogId] ?? 0) + 1
  }
  await prisma.dungeonProgress
    .updateMany({ where: { characterId, dungeonId }, data: { trophyMisses: misses } })
    .catch((error) => console.error('trophy misses:', error))
  return given
}

/**
 * Put one catalog item in the bag, with rolled stats. A full bag turns it into
 * a shard of its rarity. Shared by boss trophies and world beasts.
 */
export async function grantCatalogItem(
  prisma: PrismaClient,
  characterId: string,
  catalogId: string,
): Promise<LootResponseItem | null> {
  return prisma.$transaction((tx) => putCatalogItem(tx, characterId, catalogId), { maxWait: 5_000, timeout: 10_000 })
}

/** The same inside a transaction the caller already has open. */
export async function putCatalogItem(
  tx: Prisma.TransactionClient,
  characterId: string,
  catalogId: string,
): Promise<LootResponseItem | null> {
  const item = await tx.item.findUnique({ where: { catalogId } })
  if (!item) {
    console.error(`drop ${catalogId} is not in the catalog`)
    return null
  }
  const rolledStats = rollItemStats(item.baseStats, item.rarity)

  // The hero's row is locked so two drops cannot share the last free slot.
  const [hero] = await tx.$queryRaw<Array<{ inventory_slots: number; bag_grid?: boolean; bag_rows?: number }>>`
    SELECT inventory_slots, bag_grid, bag_rows FROM characters WHERE id = ${characterId} FOR UPDATE`
  if (!hero) return null
  const bag = await openBag(tx, characterId, { inventorySlots: hero.inventory_slots, bagGrid: hero.bag_grid, bagRows: hero.bag_rows })
  // Its cells, or on the grid a place at the hero's feet; neither, and it is a shard.
  const room = bag.room(item.itemType, item.catalogId)
  const spot = room ?? bag.atFeet()

  if (!spot) {
    const tier = item.rarity === 'uncommon' ? 'common' : item.rarity
    const column = {
      common: 'shardsCommon', rare: 'shardsRare', epic: 'shardsEpic', legendary: 'shardsLegendary',
    }[tier] as 'shardsCommon' | 'shardsRare' | 'shardsEpic' | 'shardsLegendary'
    await tx.character.update({ where: { id: characterId }, data: { [column]: { increment: 1 } } })
    return {
      id: `shard-${tier}-trophy-${Date.now()}`,
      name: `${tier.charAt(0).toUpperCase() + tier.slice(1)} Shard`,
      type: 'shard', item_type: 'shard', rarity: tier, item_level: item.itemLevel, upgrade_level: 0,
      base_stats: {}, rolled_stats: {}, image_key: null, image_url: null, sell_price: 0,
      shard: { tier, amount: 1 },
    }
  }

  const row = await tx.equipmentInventory.create({
    data: {
      characterId,
      itemId: item.id,
      upgradeLevel: 0,
      durability: 100,
      maxDurability: 100,
      isEquipped: false,
      rolledStats: Object.keys(rolledStats).length > 0 ? rolledStats : Prisma.JsonNull,
      ...spot,
    },
  })
  return {
    ...(room ? {} : { no_room: true }),
    id: row.id,
    name: item.itemName,
    type: item.itemType,
    item_type: item.itemType,
    rarity: item.rarity,
    item_level: item.itemLevel,
    upgrade_level: 0,
    base_stats: (item.baseStats as Record<string, number>) ?? {},
    rolled_stats: rolledStats,
    image_key: item.imageKey,
    image_url: item.imageUrl,
    sell_price: item.sellPrice,
    shard: null,
  }
}

/** `loadTrophyMisses` for every dungeon at once. */
async function allTrophyMisses(prisma: PrismaClient, characterId: string, catalogIds: string[]) {
  const [rows, held] = await Promise.all([
    prisma.dungeonProgress.findMany({ where: { characterId }, select: { dungeonId: true, trophyMisses: true } }),
    prisma.equipmentInventory.findMany({
      where: { characterId, item: { catalogId: { in: catalogIds } } },
      select: { item: { select: { catalogId: true } } },
    }),
  ])
  const had: TrophyMisses = Object.fromEntries(held.map((h) => [h.item.catalogId, HAD]))
  const byDungeon = new Map(rows.map((r) => [r.dungeonId, (r.trophyMisses as TrophyMisses | null) ?? {}]))
  return (dungeonId: string): TrophyMisses => ({ ...byDungeon.get(dungeonId), ...had })
}

/**
 * The table for the app: every dungeon with its bosses' trophies and the chance
 * of random gear. Trophies missing from the catalog are left out, so the card
 * never promises one the roll cannot give.
 *
 * With `characterId` the chances are that hero's own: the wake sheet sold a lap
 * with a 13% blade, and the boss's card went on saying 8% (QA 2026-12-28).
 */
export async function dungeonLootTables(prisma: PrismaClient, characterId?: string | null) {
  const ids = [...new Set(Object.values(DUNGEON_LOOT).flat().map((d) => d.catalogId))]
  const [rows, chances, misses, laps] = await Promise.all([
    prisma.item.findMany({ where: { catalogId: { in: ids } } }),
    getDropChancesConfig(),
    characterId ? allTrophyMisses(prisma, characterId, ids) : null,
    characterId ? getDungeonLapsConfig() : null,
  ])
  const byId = new Map(rows.map((r) => [r.catalogId, r]))
  const percent = (v: number) => Math.round(v * 100)

  return Object.entries(DUNGEON_LOOT).map(([dungeonId, drops]) => ({
    dungeon_id: dungeonId,
    // The app opens every run on `normal`; the last boss pays the boss chance.
    gear_chance: percent(chances.dungeon_normal),
    final_gear_chance: percent(chances.boss),
    drops: drops.flatMap((d) => {
      const item = byId.get(d.catalogId)
      if (!item) return []
      return [{
        floor: d.floor,
        chance: misses && laps ? trophyChance(d, misses(dungeonId), laps.PITY_POINTS) : d.chance,
        catalog_id: d.catalogId,
        name: item.itemName,
        type: item.itemType,
        rarity: item.rarity,
        level: item.itemLevel,
        base_stats: (item.baseStats as Record<string, number>) ?? {},
        class_restriction: item.classRestriction,
        image_url: item.imageUrl,
        image_key: item.imageKey,
        description: item.description,
      }]
    }),
  }))
}
