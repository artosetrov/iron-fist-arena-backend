// =============================================================================
// loot.ts — Catalog-based item drop system (Loot Relevance v1)
//
// Items are NEVER procedurally generated. All drops come from the Item catalog.
// Each catalog item has a dropChance weight (0 = shop-only, >0 = droppable).
//
// Relevance filters (Phase 5):
//   1. Strict class filter via compatibility matrix
//        warrior ↔ tank (physical / str-vit armored classes share gear)
//        rogue   isolated (agi-based)
//        mage    isolated (int-based)
//        classRestriction = NULL → universal, always allowed
//   2. Gear-aware filter at α = 0.9 — a candidate must not be weaker than
//      0.9 × the power of what the hero wears in the slot it would take, both
//      weighed for his class (loot-fit.ts, equip-slots.ts). An empty slot
//      always passes.
//   2b. Level window (2026-12-29): no more than LOOT_LEVEL_BAND under the
//      lower of the hero's level and the monster's, no more than two above.
//      A boss of 20 handed out level-1 chains before.
//   3. Pity thresholds: trashLootStreak counter on Character increments every
//      time a roll fails all filters (and gets shard-converted). At thresholds
//      5 / 10 / 15 the *next* roll gets rarity bumps (+1 / +2 / +2), to epic
//      at most. Streak resets to 0 on any accepted item drop.
//   4. Shard fallback (Phase 6): when no catalog item passes filters even
//      after rarity bumps, convert to a rarity-matched shard currency tick
//      instead of an empty drop.
//
// Image fallback still works the same way (own art → sibling art).
// =============================================================================

import { getDropChancesConfig, getRarityDistributionConfig } from './live-config';
import { PrismaClient, CharacterClass, Prisma } from '@prisma/client';
import { openBag, type OpenBag } from './bag';

/**
 * Accepts either a full PrismaClient or a transaction client (the arg of
 * prisma.$transaction). Every helper that touches Prisma models in this file
 * takes this type so the whole loot pipeline can run inside one transaction.
 */
type PrismaLike = PrismaClient | Prisma.TransactionClient;
import {
  getDropTuningConfig,
  itemPowerScoreWith,
  loadItemPowerContext,
  type ItemPowerContext,
} from './item-balance';
import { rollItemStats } from './item-stats';
import { effectiveGearLevel } from './gear-level';
import { CLASS_COMPAT } from './class-compat';
import { classStats, fitsWorn, lootLevelWindow, pityRarity, rivalPower, wornPowerBySlot } from './loot-fit';

// --- Types ---

export type Rarity = 'common' | 'uncommon' | 'rare' | 'epic' | 'legendary';

export type ItemType =
  | 'weapon'
  | 'helmet'
  | 'chest'
  | 'gloves'
  | 'legs'
  | 'boots'
  | 'accessory'
  | 'amulet'
  | 'belt'
  | 'relic'
  | 'necklace'
  | 'ring';

export interface DroppedItem {
  rarity: Rarity;
  itemType: ItemType;
}

export type LootShardTier = 'common' | 'rare' | 'epic' | 'legendary';

export interface LootResponseItem {
  id: string;
  name: string;
  type: string;
  item_type: string;
  rarity: string;
  item_level: number;
  upgrade_level: number;
  base_stats: Record<string, number>;
  /** Per-copy bonus rolled at drop time (item-stats.ts rollItemStats). Empty for shop copies. */
  rolled_stats: Record<string, number>;
  image_key: string | null;
  image_url: string | null;
  sell_price: number;
  /** Shard fallback marker — when set, client should show shard UI instead of an item card. */
  shard?: { tier: LootShardTier; amount: number } | null;
  /** The bag as a grid: the thing is the hero's but found no cells, it waits at his feet. */
  no_room?: boolean;
}

// Ordered rarities for the distribution roll (low → high)
const RARITIES: Rarity[] = ['common', 'uncommon', 'rare', 'epic', 'legendary'];

// All possible equipment slot types (consumables excluded — never dropped)
const ITEM_TYPES: ItemType[] = [
  'weapon',
  'helmet',
  'chest',
  'gloves',
  'legs',
  'boots',
  'accessory',
  'amulet',
  'belt',
  'relic',
  'necklace',
  'ring',
];

// --- Class compatibility matrix ---
//
// Lives in class-compat.ts so equip and the shop use the same matrix as loot.
// Re-exported here because admin tools / balance sims import it from loot.
export { CLASS_COMPAT };

// --- Pity thresholds ---
//
// When the trashLootStreak reaches one of these, the NEXT rarity roll is
// bumped up by the corresponding number of tiers (clamped to legendary).
// Defaults: 5 → +1, 10 → +2, 15 → +2 (15 is the escalation plateau — if a
// player is still getting irrelevant loot 15 rolls in a row, the shard
// fallback kicks in and starts paying out in the highest tier available).
const PITY_THRESHOLDS: Array<{ streak: number; rarityBump: number }> = [
  { streak: 15, rarityBump: 2 },
  { streak: 10, rarityBump: 2 },
  { streak: 5, rarityBump: 1 },
];

// --- Helpers ---

function pickRandom<T>(arr: T[]): T {
  return arr[Math.floor(Math.random() * arr.length)];
}

/** The pity lift: up the rarities, to epic at most (loot-fit.ts). */
function bumpRarity(rarity: Rarity, bump: number): Rarity {
  return pityRarity(rarity, bump);
}

function pityBumpForStreak(streak: number): number {
  for (const tier of PITY_THRESHOLDS) {
    if (streak >= tier.streak) return tier.rarityBump;
  }
  return 0;
}

function rarityToShardTier(rarity: Rarity): LootShardTier {
  // uncommon folds into common (no dedicated shard sink)
  switch (rarity) {
    case 'common':
    case 'uncommon':
      return 'common';
    case 'rare':
      return 'rare';
    case 'epic':
      return 'epic';
    case 'legendary':
      return 'legendary';
  }
}

function shardColumnForTier(tier: LootShardTier): 'shardsCommon' | 'shardsRare' | 'shardsEpic' | 'shardsLegendary' {
  switch (tier) {
    case 'common':
      return 'shardsCommon';
    case 'rare':
      return 'shardsRare';
    case 'epic':
      return 'shardsEpic';
    case 'legendary':
      return 'shardsLegendary';
  }
}

/**
 * Roll a rarity taking player level AND pity streak into account.
 * The player-level bonus tilts the base distribution toward higher rarities;
 * the pity bump is then applied on top as a flat tier shift.
 */
async function rollRarity(playerLevel: number, trashStreak: number): Promise<Rarity> {
  const [dropTuning, rarityDist] = await Promise.all([
    getDropTuningConfig(),
    getRarityDistributionConfig(),
  ]);
  return rollRarityWith(dropTuning, rarityDist, playerLevel, trashStreak);
}

type DropTuning = Awaited<ReturnType<typeof getDropTuningConfig>>;
type RarityDistribution = Awaited<ReturnType<typeof getRarityDistributionConfig>>;

/** Same roll as `rollRarity`, from configs loaded up front. No I/O. */
function rollRarityWith(
  dropTuning: DropTuning,
  rarityDist: RarityDistribution,
  playerLevel: number,
  trashStreak: number,
): Rarity {
  const levelBonus = Math.max(0, (playerLevel - 1) * dropTuning.levelRarityBonusPerLevel);
  const distribution = dropTuning.levelRarityBonusDistribution;

  const weights: Record<Rarity, number> = {
    common: Math.max(rarityDist.common - levelBonus, 10),
    uncommon: rarityDist.uncommon,
    rare: rarityDist.rare + levelBonus * (distribution.rare ?? 0.4),
    epic: rarityDist.epic + levelBonus * (distribution.epic ?? 0.35),
    legendary: rarityDist.legendary + levelBonus * (distribution.legendary ?? 0.25),
  };

  const totalWeight = Object.values(weights).reduce((a, b) => a + b, 0);
  let roll = Math.random() * totalWeight;
  let rolled: Rarity = 'common';
  for (const rarity of RARITIES) {
    roll -= weights[rarity];
    if (roll <= 0) {
      rolled = rarity;
      break;
    }
  }

  // Pity bump on top of the base roll
  const bump = pityBumpForStreak(trashStreak);
  return bumpRarity(rolled, bump);
}

/**
 * Pick a random item type. Uniform — class filter happens at the catalog
 * query stage, so biasing here would double-dip on class preference.
 */
function rollItemType(): ItemType {
  return ITEM_TYPES[Math.floor(Math.random() * ITEM_TYPES.length)];
}

// --- What the hero wears, by slot, weighed for his class ---

/** A piece's power as this class feels it: another class's attack stat counts for a quarter. */
function classPower(
  powerCtx: ItemPowerContext,
  baseStats: unknown,
  rarity: string,
  upgradeLevel: number,
  itemType: string,
  characterClass: string,
): number {
  return itemPowerScoreWith(
    powerCtx,
    classStats((baseStats as Record<string, number>) ?? {}, characterClass),
    rarity,
    upgradeLevel,
    itemType,
  );
}

/** The `equipment` select every loot reader uses. */
const WORN_SELECT = {
  where: { isEquipped: true },
  select: {
    upgradeLevel: true,
    equippedSlot: true,
    item: { select: { itemType: true, rarity: true, baseStats: true } },
  },
} as const;

type WornRow = {
  upgradeLevel: number;
  equippedSlot: string | null;
  item: { itemType: string; rarity: string; baseStats: unknown };
};

/** Power of the worn gear by the slot it sits in. */
function wornBySlot(equipment: WornRow[], powerCtx: ItemPowerContext, characterClass: string): Record<string, number> {
  return wornPowerBySlot(equipment.map((eq) => ({
    slot: eq.equippedSlot,
    itemType: eq.item.itemType,
    power: classPower(powerCtx, eq.item.baseStats, eq.item.rarity, eq.upgradeLevel, eq.item.itemType, characterClass),
  })));
}

// --- Class-compatible catalog item picker ---

/**
 * Find a droppable catalog item that:
 *   - matches (or is compatible with) the character's class
 *   - matches the rolled itemType (with broader fallbacks)
 *   - is within the player's level band
 *   - passes the gear-aware α filter vs currently equipped item in that slot
 *
 * Fallback chain (each step loosens one constraint):
 *   1. Exact match:   class-compat + same rarity + same itemType + gear-aware pass
 *   2. Same rarity,   any equipment type (class-compat + gear-aware pass)
 *   3. Lower rarity,  same itemType (class-compat + gear-aware pass)
 *   4. Any rarity,    any type, class-compat only
 *
 * Returns null if nothing passes — caller should convert to shard.
 */
async function pickRelevantCatalogItem(
  prisma: PrismaLike,
  rarity: Rarity,
  itemType: ItemType,
  playerLevel: number,
  characterClass: CharacterClass,
  equippedPowerBySlot: Record<string, number>,
  powerCtx: ItemPowerContext,
  sourceLevel?: number | null,
) {
  const levels = lootLevelWindow(playerLevel, sourceLevel);
  const compatClasses = CLASS_COMPAT[characterClass] ?? [characterClass];

  // Fallback ladder: each entry is a where clause. We iterate in order and
  // try the gear-aware filter against each candidate pool.
  type LootCandidate = {
    id: string;
    catalogId: string;
    itemName: string;
    itemType: string;
    rarity: string;
    itemLevel: number;
    baseStats: unknown;
    imageKey: string | null;
    imageUrl: string | null;
    sellPrice: number;
    dropChance: number | null;
  };

  type PoolFilter = {
    rarity: Rarity;
    itemType?: ItemType;
  };

  const tryPool = async (filter: PoolFilter): Promise<LootCandidate | null> => {
    // classRestriction is a plain string column (not enum) — include NULL via OR.
    // We must NOT exclude consumables when a concrete itemType is requested —
    // passing `itemType: 'weapon'` is already narrower than `{ not: 'consumable' }`.
    const pool = await prisma.item.findMany({
      where: {
        rarity: filter.rarity,
        ...(filter.itemType
          ? { itemType: filter.itemType }
          : { itemType: { not: 'consumable' } }),
        itemLevel: { gte: levels.min, lte: levels.max },
        dropChance: { gt: 0 },
        OR: [
          { classRestriction: null },
          { classRestriction: { in: compatClasses as unknown as string[] } },
        ],
      },
      select: {
        id: true,
        catalogId: true,
        itemName: true,
        itemType: true,
        rarity: true,
        itemLevel: true,
        baseStats: true,
        imageKey: true,
        imageUrl: true,
        sellPrice: true,
        dropChance: true,
      },
    });

    if (pool.length === 0) return null;

    // Gear-aware filter — keep candidates whose power >= α × what is worn in
    // the slot they would take. An empty slot always passes.
    const passing: LootCandidate[] = [];
    for (const c of pool) {
      const rival = rivalPower(equippedPowerBySlot, c.itemType);
      if (fitsWorn(classPower(powerCtx, c.baseStats, c.rarity, 0, c.itemType, characterClass), rival)) {
        passing.push(c);
      }
    }
    if (passing.length === 0) return null;

    // Weighted pick by dropChance
    const totalWeight = passing.reduce((sum, c) => sum + (c.dropChance ?? 1), 0);
    let roll = Math.random() * totalWeight;
    for (const c of passing) {
      roll -= c.dropChance ?? 1;
      if (roll <= 0) return c;
    }
    return passing[passing.length - 1];
  };

  // 1. Exact
  let result = await tryPool({ rarity, itemType });
  if (result) return result;

  // 2. Same rarity, any slot
  result = await tryPool({ rarity });
  if (result) return result;

  // 3. Lower rarity, same slot (step down one tier at a time)
  const rarityIdx = RARITIES.indexOf(rarity);
  for (let i = rarityIdx - 1; i >= 0; i--) {
    result = await tryPool({ rarity: RARITIES[i], itemType });
    if (result) return result;
  }

  // 4. Lower rarity, any slot — last gasp before shard fallback
  for (let i = rarityIdx - 1; i >= 0; i--) {
    result = await tryPool({ rarity: RARITIES[i] });
    if (result) return result;
  }

  return null;
}

// --- Image resolver ---

export interface ResolvedImage {
  imageKey: string | null;
  imageUrl: string | null;
}

/**
 * Resolve art for an item. Checks imageKey first, then imageUrl.
 * If the item has its own art — use it. Otherwise, borrow from a
 * sibling of the same type+rarity that already has art uploaded.
 * Last resort: any item of the same type with art (any rarity).
 */
export async function resolveImage(
  prisma: PrismaLike,
  item: { imageKey: string | null; imageUrl: string | null; itemType: string; rarity: string },
): Promise<ResolvedImage> {
  if (item.imageKey && item.imageUrl) {
    return { imageKey: item.imageKey, imageUrl: item.imageUrl };
  }

  let resolvedKey = item.imageKey;
  let resolvedUrl = item.imageUrl;

  if (!resolvedKey || !resolvedUrl) {
    const siblings = await prisma.item.findMany({
      where: {
        itemType: item.itemType as ItemType,
        rarity: item.rarity as Rarity,
        OR: [{ imageKey: { not: null } }, { imageUrl: { not: null } }],
      },
      select: { imageKey: true, imageUrl: true },
    });

    if (siblings.length > 0) {
      const donor = pickRandom(siblings);
      if (!resolvedKey) resolvedKey = donor.imageKey;
      if (!resolvedUrl) resolvedUrl = donor.imageUrl;
    }

    if (!resolvedKey && !resolvedUrl) {
      const anyRarity = await prisma.item.findMany({
        where: {
          itemType: item.itemType as ItemType,
          OR: [{ imageKey: { not: null } }, { imageUrl: { not: null } }],
        },
        select: { imageKey: true, imageUrl: true },
      });

      if (anyRarity.length > 0) {
        const donor = pickRandom(anyRarity);
        if (!resolvedKey) resolvedKey = donor.imageKey;
        if (!resolvedUrl) resolvedUrl = donor.imageUrl;
      }
    }
  }

  return { imageKey: resolvedKey, imageUrl: resolvedUrl };
}

/** @deprecated Use resolveImage() instead — kept for backwards compatibility */
export async function resolveImageKey(
  prisma: PrismaLike,
  item: { imageKey: string | null; itemType: string; rarity: string },
): Promise<string | null> {
  const resolved = await resolveImage(prisma, { ...item, imageUrl: null });
  return resolved.imageKey;
}

// --- Public API ---

/**
 * Attempt a drop after an activity. Returns a DroppedItem with rarity + type
 * if the RNG check passes, or null if nothing drops. Pity is NOT applied here
 * — pity only affects rarity once a drop is guaranteed to happen.
 */
export async function rollDropChance(
  playerLevel: number,
  difficulty: string,
  luk: number = 0,
): Promise<DroppedItem | null> {
  if (Math.random() > (await dropChance(difficulty, luk))) {
    return null;
  }

  return certainDrop(playerLevel);
}

/** drop_chances.<difficulty> plus luck, under the cap. */
export async function dropChance(difficulty: string, luk: number = 0): Promise<number> {
  const [dropTuning, dropChances] = await Promise.all([getDropTuningConfig(), getDropChancesConfig()]);
  const baseChance = dropChances[difficulty as keyof typeof dropChances] ?? 0;
  return Math.min(baseChance + luk * dropTuning.lukBonusPerPoint, dropTuning.dropChanceCap);
}

async function certainDrop(playerLevel: number): Promise<DroppedItem> {
  // Pity-aware rarity roll happens inside rollAndPersistLoot where we have
  // the character's trashLootStreak. Here we just return a placeholder type
  // and rarity is overridden downstream.
  const rarity = await rollRarity(playerLevel, 0);
  const itemType = rollItemType();

  return { rarity, itemType };
}

/**
 * Pick a class-relevant, gear-aware catalog item and add it to the
 * character's inventory. Returns null on inventory full / character not found
 * / no matching item (caller should then shard-fallback).
 *
 * NOTE: this function does NOT manage trashLootStreak — that's the job of
 * rollAndPersistLoot so the state machine lives in one place.
 */
export async function persistLoot(
  prisma: PrismaLike,
  characterId: string,
  drop: DroppedItem,
  playerLevel: number,
  powerCtx: ItemPowerContext,
  sourceLevel?: number | null,
  openedBag?: OpenBag,
): Promise<LootResponseItem | null> {
  // Fetch character with class + trashLootStreak + equipped items so we can
  // apply the relevance filters. One query with includes vs N queries later.
  const character = await prisma.character.findUnique({
    where: { id: characterId },
    select: {
      id: true,
      class: true,
      prestigeLevel: true,
      inventorySlots: true,
      bagGrid: true,
      bagRows: true,
      trashLootStreak: true,
      equipment: WORN_SELECT,
    },
  });
  if (!character) return null;

  // Off the grid a full bag ends it here, as always. On the grid the size of
  // the thing decides, so the question waits until the thing is picked.
  const bag = openedBag ?? await openBag(prisma, characterId, character);
  if (bag.full) {
    return null; // Inventory full
  }

  // What he wears, by slot: an empty slot lets anything in, a filled one only
  // what is nearly as good for his class.
  const equippedPowerBySlot = wornBySlot(character.equipment, powerCtx, character.class);

  // Apply pity bump to drop.rarity BEFORE looking up candidates.
  const pityBump = pityBumpForStreak(character.trashLootStreak);
  const effectiveRarity = bumpRarity(drop.rarity, pityBump);

  // A prestiged character is level 1 again on paper but has earned the whole
  // ladder once; dropping it L1 whites would all be shard-converted by the
  // gear-aware filter anyway. Roll against the level it can actually equip.
  const catalogItem = await pickRelevantCatalogItem(
    prisma,
    effectiveRarity,
    drop.itemType,
    effectiveGearLevel(playerLevel, character.prestigeLevel),
    character.class,
    equippedPowerBySlot,
    powerCtx,
    sourceLevel,
  );

  if (!catalogItem) {
    // No relevant item found — caller handles shard fallback.
    return null;
  }

  // Resolve art (own → same type+rarity sibling → any rarity sibling)
  const resolvedImage = await resolveImage(prisma, {
    imageKey: catalogItem.imageKey,
    imageUrl: catalogItem.imageUrl,
    itemType: catalogItem.itemType,
    rarity: catalogItem.rarity,
  });

  const rolledStats = rollItemStats(catalogItem.baseStats, catalogItem.rarity);

  // On the grid: its cells, or a place at the hero's feet; neither, and the
  // caller makes it a shard, as a full bag always did.
  const room = bag.room(catalogItem.itemType, catalogItem.catalogId);
  const spot = room ?? bag.atFeet();
  if (!spot) return null;

  const equipment = await prisma.equipmentInventory.create({
    data: {
      characterId,
      itemId: catalogItem.id,
      upgradeLevel: 0,
      durability: 100,
      maxDurability: 100,
      isEquipped: false,
      rolledStats: Object.keys(rolledStats).length > 0 ? rolledStats : Prisma.JsonNull,
      ...spot,
    },
  });

  return {
    id: equipment.id,
    name: catalogItem.itemName,
    type: catalogItem.itemType,
    item_type: catalogItem.itemType,
    rarity: catalogItem.rarity,
    item_level: catalogItem.itemLevel,
    upgrade_level: 0,
    base_stats: (catalogItem.baseStats as Record<string, number>) ?? {},
    rolled_stats: rolledStats,
    image_key: resolvedImage.imageKey,
    image_url: resolvedImage.imageUrl,
    sell_price: catalogItem.sellPrice,
    shard: null,
    ...(room ? {} : { no_room: true }),
  };
}

/**
 * Max value for trashLootStreak. Beyond 15, pity behavior doesn't change
 * (the +2 rarity bump is already at its plateau), so we clamp to prevent
 * the counter from growing unbounded. Also keeps analytics histograms
 * bounded for future telemetry work.
 */
const STREAK_CAP = 15;

/**
 * Roll for loot, apply all relevance filters, and either grant an item or
 * convert to a shard tick. Updates trashLootStreak accordingly.
 *
 * Wrapped in prisma.$transaction so the read (findUnique), the conditional
 * write (persistLoot OR shard increment), and the streak update are atomic.
 * Prevents race conditions between concurrent fight requests from the same
 * character (double pity bump, lost streak reset, stale-read desync).
 *
 * Signature unchanged — all existing callers keep working.
 */
export async function rollAndPersistLoot(
  prisma: PrismaClient,
  characterId: string,
  playerLevel: number,
  difficulty: string,
  luk: number = 0,
  sourceLevel?: number | null,
): Promise<LootResponseItem | null> {
  const drop = await rollDropChance(playerLevel, difficulty, luk);
  return drop ? persistDrop(prisma, characterId, playerLevel, drop, sourceLevel) : null;
}

/** An item that has already been won (the chest rolls how many it holds). */
export async function persistCertainLoot(
  prisma: PrismaClient,
  characterId: string,
  playerLevel: number,
  sourceLevel?: number | null,
): Promise<LootResponseItem | null> {
  return persistDrop(prisma, characterId, playerLevel, await certainDrop(playerLevel), sourceLevel);
}

async function persistDrop(
  prisma: PrismaClient,
  characterId: string,
  playerLevel: number,
  drop: DroppedItem,
  sourceLevel?: number | null,
): Promise<LootResponseItem | null> {

  // Config + item balance profiles are read through the global client, so
  // they are loaded here, before the transaction holds a connection. Reading
  // them inside it starved the pool past the transaction timeout (P2028 on
  // /pvp/match/complete, 2026-11-15). Inside the callback: tx queries only.
  const powerCtx = await loadItemPowerContext();

  // Narrow PrismaClient here (not PrismaLike) because $transaction is only
  // on the full client. All helpers below accept PrismaLike so they work
  // with the tx client inside the callback.
  return prisma.$transaction(async (tx) => {
    // Read character + inventory count inside the tx so we see consistent
    // state and concurrent writers are serialized by row-level locks on
    // the character row (implicit via the update below).
    const character = await tx.character.findUnique({
      where: { id: characterId },
      select: { inventorySlots: true, bagGrid: true, bagRows: true, trashLootStreak: true },
    });
    if (!character) return null;

    const bag = await openBag(tx, characterId, character);
    const inventoryFull = bag.full;

    // --- Try to grant an actual item first ---
    if (!inventoryFull) {
      const item = await persistLoot(tx, characterId, drop, playerLevel, powerCtx, sourceLevel, bag);
      if (item) {
        // Accepted drop → reset streak (only write if we actually need to,
        // to avoid unnecessary row-version bumps on the hot path)
        if (character.trashLootStreak > 0) {
          await tx.character.update({
            where: { id: characterId },
            data: { trashLootStreak: 0 },
          });
        }
        return item;
      }
    }

    // --- Phase 6: shard fallback ---
    // persistLoot returned null due to no relevant item (or inventory full).
    // Convert to a rarity-matched shard tick and bump the streak, clamped
    // at STREAK_CAP so we don't grow unbounded.
    const tier = rarityToShardTier(drop.rarity);
    const shardColumn = shardColumnForTier(tier);
    const shardAmount = 1;
    const nextStreak = Math.min(STREAK_CAP, character.trashLootStreak + 1);

    await tx.character.update({
      where: { id: characterId },
      data: {
        [shardColumn]: { increment: shardAmount },
        trashLootStreak: { set: nextStreak },
      },
    });

    return {
      id: `shard-${tier}-${Date.now()}`,
      name: `${tier.charAt(0).toUpperCase() + tier.slice(1)} Shard`,
      type: 'shard',
      item_type: 'shard',
      rarity: tier,
      item_level: playerLevel,
      upgrade_level: 0,
      base_stats: {},
      rolled_stats: {},
      image_key: null,
      image_url: null,
      sell_price: 0,
      shard: { tier, amount: shardAmount },
    };
  }, { maxWait: 5_000, timeout: 10_000 });
}

// =============================================================================
// Deferred loot (Dungeon Rush v2 "The Descent")
//
// In the Descent, finds sit in a bag that can be lost, so the item is chosen
// when it drops (the player sees what they found) but only becomes an
// inventory row when the bag is claimed (stash at a campfire, climb out,
// victory, or the surviving half on death). Same relevance pipeline as
// rollAndPersistLoot: global rarity table (R14.1) + pity + class/gear filters,
// shard fallback when nothing relevant exists or the inventory is full.
// =============================================================================

export type PreviewedLoot =
  | {
      kind: 'item';
      catalogItemId: string;
      name: string;
      itemType: string;
      rarity: string;
      itemLevel: number;
      baseStats: Record<string, number>;
      rolledStats: Record<string, number>;
      imageKey: string | null;
      imageUrl: string | null;
      sellPrice: number;
    }
  | { kind: 'shard'; tier: LootShardTier; amount: number; rarity: string };

/**
 * Everything `previewLootDrop` reads from config: item power plus the rarity
 * roll. It runs inside transactions (the Descent act, Fortune's Table
 * settling), and these reads go through the global client, so load this
 * before opening the transaction. See backend/CLAUDE.md, "tx queries only".
 */
export interface LootRollContext extends ItemPowerContext {
  dropTuning: DropTuning;
  rarityDist: RarityDistribution;
}

export async function loadLootRollContext(): Promise<LootRollContext> {
  const [power, dropTuning, rarityDist] = await Promise.all([
    loadItemPowerContext(),
    getDropTuningConfig(),
    getRarityDistributionConfig(),
  ]);
  return { ...power, dropTuning, rarityDist };
}

/**
 * Choose a drop for the character without writing an inventory row.
 * Updates trashLootStreak exactly like rollAndPersistLoot would.
 * Only `prisma` queries inside; config comes from `ctx` (loadLootRollContext).
 */
export async function previewLootDrop(
  prisma: PrismaLike,
  characterId: string,
  playerLevel: number,
  ctx: LootRollContext,
): Promise<PreviewedLoot | null> {
  const powerCtx = ctx;
  const character = await prisma.character.findUnique({
    where: { id: characterId },
    select: {
      id: true,
      class: true,
      prestigeLevel: true,
      trashLootStreak: true,
      equipment: WORN_SELECT,
    },
  });
  if (!character) return null;

  const equippedPowerBySlot = wornBySlot(character.equipment, powerCtx, character.class);

  const baseRarity = rollRarityWith(ctx.dropTuning, ctx.rarityDist, playerLevel, 0);
  const effectiveRarity = bumpRarity(baseRarity, pityBumpForStreak(character.trashLootStreak));
  const catalogItem = await pickRelevantCatalogItem(
    prisma,
    effectiveRarity,
    rollItemType(),
    effectiveGearLevel(playerLevel, character.prestigeLevel),
    character.class,
    equippedPowerBySlot,
    powerCtx,
  );

  if (catalogItem) {
    const resolvedImage = await resolveImage(prisma, {
      imageKey: catalogItem.imageKey,
      imageUrl: catalogItem.imageUrl,
      itemType: catalogItem.itemType,
      rarity: catalogItem.rarity,
    });
    if (character.trashLootStreak > 0) {
      await prisma.character.update({ where: { id: characterId }, data: { trashLootStreak: 0 } });
    }
    return {
      kind: 'item',
      catalogItemId: catalogItem.id,
      name: catalogItem.itemName,
      itemType: catalogItem.itemType,
      rarity: catalogItem.rarity,
      itemLevel: catalogItem.itemLevel,
      baseStats: (catalogItem.baseStats as Record<string, number>) ?? {},
      rolledStats: rollItemStats(catalogItem.baseStats, catalogItem.rarity),
      imageKey: resolvedImage.imageKey,
      imageUrl: resolvedImage.imageUrl,
      sellPrice: catalogItem.sellPrice,
    };
  }

  const tier = rarityToShardTier(baseRarity);
  await prisma.character.update({
    where: { id: characterId },
    data: { trashLootStreak: { set: Math.min(STREAK_CAP, character.trashLootStreak + 1) } },
  });
  return { kind: 'shard', tier, amount: 1, rarity: baseRarity };
}

/**
 * Turn previewed loot into inventory rows / shard ticks. An item that no longer
 * fits (inventory full) or whose catalog entry vanished becomes a shard.
 * Must run inside the caller's transaction.
 */
export async function claimPreviewedLoot(
  tx: Prisma.TransactionClient,
  characterId: string,
  entries: readonly PreviewedLoot[],
): Promise<LootResponseItem[]> {
  if (entries.length === 0) return [];
  const character = await tx.character.findUnique({
    where: { id: characterId },
    select: { inventorySlots: true, bagGrid: true, bagRows: true, level: true },
  });
  if (!character) return [];
  const bag = await openBag(tx, characterId, character);

  const granted: LootResponseItem[] = [];
  const shardTicks: Record<string, number> = {};
  const addShard = (tier: LootShardTier, amount: number) => {
    const col = shardColumnForTier(tier);
    shardTicks[col] = (shardTicks[col] ?? 0) + amount;
    granted.push({
      id: `shard-${tier}-${Date.now()}-${granted.length}`,
      name: `${tier.charAt(0).toUpperCase() + tier.slice(1)} Shard`,
      type: 'shard',
      item_type: 'shard',
      rarity: tier,
      item_level: character.level,
      upgrade_level: 0,
      base_stats: {},
      rolled_stats: {},
      image_key: null,
      image_url: null,
      sell_price: 0,
      shard: { tier, amount },
    });
  };

  for (const entry of entries) {
    if (entry.kind === 'shard') {
      addShard(entry.tier, entry.amount);
      continue;
    }
    const exists = await tx.item.findUnique({ where: { id: entry.catalogItemId }, select: { id: true, catalogId: true } });
    // Its cells, or on the grid a place at the hero's feet; neither, and it is a shard.
    const room = exists ? bag.room(entry.itemType, exists.catalogId) : null;
    const spot = room ?? (exists ? bag.atFeet() : null);
    if (!exists || !spot) {
      addShard(rarityToShardTier(entry.rarity as Rarity), 1);
      continue;
    }
    const row = await tx.equipmentInventory.create({
      data: {
        characterId,
        itemId: entry.catalogItemId,
        upgradeLevel: 0,
        durability: 100,
        maxDurability: 100,
        isEquipped: false,
        rolledStats: Object.keys(entry.rolledStats).length > 0 ? entry.rolledStats : Prisma.JsonNull,
        ...spot,
      },
    });
    granted.push({
      id: row.id,
      name: entry.name,
      type: entry.itemType,
      item_type: entry.itemType,
      rarity: entry.rarity,
      item_level: entry.itemLevel,
      upgrade_level: 0,
      base_stats: entry.baseStats,
      rolled_stats: entry.rolledStats,
      image_key: entry.imageKey,
      image_url: entry.imageUrl,
      sell_price: entry.sellPrice,
      shard: null,
      ...(room ? {} : { no_room: true }),
    });
  }

  const shardData: Record<string, { increment: number }> = {};
  for (const [col, n] of Object.entries(shardTicks)) shardData[col] = { increment: n };
  if (Object.keys(shardData).length > 0) {
    await tx.character.update({ where: { id: characterId }, data: shardData as Prisma.CharacterUpdateInput });
  }
  return granted;
}

// =============================================================================
// Secret chests (Gold Mine's Runaway Cart)
// =============================================================================

/**
 * Put one piece of gear of the given rarity into the character's bag.
 *
 * The rarity was promised by the chest, so unlike a fight's drop this never
 * turns into a shard: a piece that beats the worn one is preferred, any piece
 * the class can wear is accepted, and a full bag takes it anyway (one item
 * over; the bag then stays closed for buying until there is room). Steps down
 * a rarity only when the catalog has nothing at this level.
 * `tx` queries only; load `powerCtx` before the transaction.
 */
export async function grantChestGear(
  tx: Prisma.TransactionClient,
  characterId: string,
  rarity: 'rare' | 'epic' | 'legendary',
  powerCtx: ItemPowerContext,
): Promise<LootResponseItem | null> {
  const character = await tx.character.findUnique({
    where: { id: characterId },
    select: {
      class: true,
      level: true,
      prestigeLevel: true,
      equipment: WORN_SELECT,
    },
  });
  if (!character) return null;

  const wornPower = wornBySlot(character.equipment, powerCtx, character.class);

  const ladder = RARITIES.slice(0, RARITIES.indexOf(rarity) + 1).reverse();
  const pool = await tx.item.findMany({
    where: {
      rarity: { in: ladder },
      itemType: { not: 'consumable' },
      itemLevel: { lte: effectiveGearLevel(character.level, character.prestigeLevel) + 2 },
      dropChance: { gt: 0 },
      OR: [
        { classRestriction: null },
        { classRestriction: { in: CLASS_COMPAT[character.class] as unknown as string[] } },
      ],
    },
  });
  const tier = ladder.find((r) => pool.some((item) => item.rarity === r));
  if (!tier) return null;

  const ofTier = pool.filter((item) => item.rarity === tier);
  const useful = ofTier.filter((item) =>
    fitsWorn(
      classPower(powerCtx, item.baseStats, item.rarity, 0, item.itemType, character.class),
      rivalPower(wornPower, item.itemType),
    ));
  const choices = useful.length > 0 ? useful : ofTier;
  const picked = choices[Math.floor(Math.random() * choices.length)];

  const image = await resolveImage(tx, {
    imageKey: picked.imageKey,
    imageUrl: picked.imageUrl,
    itemType: picked.itemType,
    rarity: picked.rarity,
  });
  const rolledStats = rollItemStats(picked.baseStats, picked.rarity);
  const row = await tx.equipmentInventory.create({
    data: {
      characterId,
      itemId: picked.id,
      upgradeLevel: 0,
      durability: 100,
      maxDurability: 100,
      isEquipped: false,
      rolledStats: Object.keys(rolledStats).length > 0 ? rolledStats : Prisma.JsonNull,
    },
  });
  return {
    id: row.id,
    name: picked.itemName,
    type: picked.itemType,
    item_type: picked.itemType,
    rarity: picked.rarity,
    item_level: picked.itemLevel,
    upgrade_level: 0,
    base_stats: (picked.baseStats as Record<string, number>) ?? {},
    rolled_stats: rolledStats,
    image_key: image.imageKey,
    image_url: image.imageUrl,
    sell_price: picked.sellPrice,
    shard: null,
  };
}
