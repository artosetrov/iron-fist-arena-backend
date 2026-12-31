// =============================================================================
// item-balance.ts — Core Item Balance Engine
// All formulas read from GameConfig with hardcoded fallbacks for safety.
// =============================================================================

import { STAT_ROLL_MAX } from './item-stats'
import { getGameConfig, getGameConfigs } from './config'
import { getUpgradeChancesConfig } from './live-config'
import { GEM_COSTS, UPGRADE_MOVE_SHARE, upgradeMoveCost } from './balance'

export { UPGRADE_MOVE_SHARE, upgradeMoveCost }
import { prisma } from '@/lib/prisma'

// --- Types ---

type Rarity = 'common' | 'uncommon' | 'rare' | 'epic' | 'legendary'
type ItemType =
  | 'weapon' | 'helmet' | 'chest' | 'gloves' | 'legs' | 'boots'
  | 'accessory' | 'amulet' | 'belt' | 'relic' | 'necklace' | 'ring'

type StatKey = 'str' | 'agi' | 'vit' | 'end' | 'int' | 'wis' | 'luk' | 'cha'

interface StatBlock {
  str: number
  agi: number
  vit: number
  end: number
  int: number
  wis: number
  luk: number
  cha: number
}

interface StatRange {
  minLevel: number
  maxLevel: number
  minStat: number
  maxStat: number
}

interface ClassDamageScaling {
  stat: StatKey
  multiplier: number
  levelBonus: number
}

const STAT_KEYS: readonly StatKey[] = ['str', 'agi', 'vit', 'end', 'int', 'wis', 'luk', 'cha']
const ITEM_BALANCE_PROFILE_CACHE_TTL_MS = 60_000

function isFiniteNumber(value: unknown): value is number {
  return typeof value === 'number' && Number.isFinite(value)
}

function isStatKey(value: string): value is StatKey {
  return (STAT_KEYS as readonly string[]).includes(value)
}

function sanitizeStatWeights(
  raw: unknown,
  fallback: Record<string, number>,
): Record<string, number> {
  if (!raw || typeof raw !== 'object' || Array.isArray(raw)) {
    return { ...fallback }
  }

  const sanitized = Object.entries(raw).reduce<Record<string, number>>((acc, [key, value]) => {
    if (isStatKey(key) && isFiniteNumber(value) && value > 0) {
      acc[key] = value
    }
    return acc
  }, {})

  return Object.keys(sanitized).length > 0 ? sanitized : { ...fallback }
}

function sanitizePowerWeight(value: unknown): number {
  return isFiniteNumber(value) && value > 0 ? value : 1.0
}

function sanitizeClassDamageScalingEntry(
  raw: unknown,
  fallback: ClassDamageScaling,
): ClassDamageScaling {
  if (!raw || typeof raw !== 'object' || Array.isArray(raw)) {
    return fallback
  }

  const candidate = raw as Partial<Record<keyof ClassDamageScaling, unknown>>
  return {
    stat: typeof candidate.stat === 'string' && isStatKey(candidate.stat)
      ? candidate.stat
      : fallback.stat,
    multiplier: isFiniteNumber(candidate.multiplier) && candidate.multiplier > 0
      ? candidate.multiplier
      : fallback.multiplier,
    levelBonus: isFiniteNumber(candidate.levelBonus) && candidate.levelBonus >= 0
      ? candidate.levelBonus
      : fallback.levelBonus,
  }
}

// --- Fallback defaults (match current hardcoded values) ---

const DEFAULT_POWER_STAT_WEIGHTS: Record<string, number> = {
  str: 1.0, agi: 1.0, vit: 0.8, end: 0.7, int: 1.0, wis: 0.7, luk: 0.5, cha: 0.3,
}

const DEFAULT_RARITY_MULTIPLIERS: Record<string, number> = {
  common: 1.0, uncommon: 1.3, rare: 1.6, epic: 2.0, legendary: 2.5,
}

// Per-level brackets on the generator's own scale (2·L for a common item):
// min = 1.2·L (a weak type-weight slot), max = 2.8·L (legendary ×2.5 at a
// full weight before the roll). The old five flat brackets topped out at 75
// for L36–50 while the generator wrote 250 for an L50 legendary.
const DEFAULT_STAT_RANGES: StatRange[] = Array.from({ length: 50 }, (_, i) => ({
  minLevel: i + 1,
  maxLevel: i + 1,
  minStat: Math.max(1, Math.round((i + 1) * 1.2)),
  maxStat: Math.round((i + 1) * 2.8),
}))

const DEFAULT_SELL_PRICE_BY_RARITY: Record<string, number> = {
  common: 10, uncommon: 25, rare: 60, epic: 150, legendary: 400,
}

const DEFAULT_CLASS_DAMAGE_SCALING: Record<string, ClassDamageScaling> = {
  warrior: { stat: 'str', multiplier: 1.9, levelBonus: 2 }, // 2026-12-20: 1.5 → 1.9, warrior was the weakest class in dice PvP
  tank: { stat: 'str', multiplier: 1.3, levelBonus: 2 },
  rogue: { stat: 'agi', multiplier: 1.5, levelBonus: 2 },
  mage: { stat: 'int', multiplier: 1.4, levelBonus: 2 },
}

const DEFAULT_ITEM_TYPE_WEIGHTS: Record<string, Record<string, number>> = {
  weapon: { str: 1.0, agi: 0.3 },
  helmet: { vit: 0.8, wis: 0.4 },
  chest: { vit: 1.0, end: 0.5 },
  gloves: { str: 0.6, agi: 0.6 },
  legs: { vit: 0.7, end: 0.5 },
  boots: { agi: 1.0, end: 0.3 },
  accessory: { luk: 1.0, cha: 0.5 },
  amulet: { int: 1.0, wis: 0.5 },
  belt: { end: 1.0, vit: 0.3 },
  relic: { int: 0.7, wis: 0.7 },
  necklace: { cha: 1.0, luk: 0.4 },
  ring: { luk: 0.5, str: 0.5 },
}

// --- ItemBalanceProfile cache (module-level, avoids repeated DB hits per item type) ---

interface CachedProfile {
  powerWeight: number
  statWeights: Record<string, number>
  expiresAt: number
}
const _itemBalanceProfileCache = new Map<string, CachedProfile>()

export function invalidateItemBalanceProfileCache(itemType?: string): void {
  if (itemType) {
    _itemBalanceProfileCache.delete(itemType)
    return
  }
  _itemBalanceProfileCache.clear()
}

async function getItemBalanceProfile(itemType: string): Promise<CachedProfile | null> {
  const now = Date.now()
  const cached = _itemBalanceProfileCache.get(itemType)
  if (cached && cached.expiresAt > now) {
    return cached
  }
  if (cached) {
    _itemBalanceProfileCache.delete(itemType)
  }

  const fallbackWeights = DEFAULT_ITEM_TYPE_WEIGHTS[itemType] ?? { str: 1.0 }

  try {
    const profile = await prisma.itemBalanceProfile.findFirst({
      where: { itemType: itemType as never },
      select: { powerWeight: true, statWeights: true },
    })
    if (profile) {
      const cached: CachedProfile = {
        powerWeight: sanitizePowerWeight(profile.powerWeight),
        statWeights: sanitizeStatWeights(profile.statWeights, fallbackWeights),
        expiresAt: now + ITEM_BALANCE_PROFILE_CACHE_TTL_MS,
      }
      _itemBalanceProfileCache.set(itemType, cached)
      return cached
    }
  } catch {
    // fallback — don't cache misses so we retry on next call
  }
  return null
}

// --- Power Score ---

/**
 * Calculate the Item Power Score.
 * Power = sum(stat * weight) * rarityMult * (1 + upgradeLevel * upgradeMult) * itemTypePowerWeight
 */
export async function calculateItemPowerScore(
  baseStats: Record<string, number>,
  rarity: Rarity,
  upgradeLevel: number = 0,
  itemType?: ItemType,
): Promise<number> {
  const [powerWeights, rarityMults, upgradeMult] = await loadPowerConfigs()

  // Item type power weight — use module-level cache (no DB hit on repeated calls)
  const typePowerWeights: Record<string, number> = {}
  if (itemType) {
    const profile = await getItemBalanceProfile(itemType)
    if (profile) typePowerWeights[itemType] = profile.powerWeight
  }

  return itemPowerScoreWith(
    { powerWeights, rarityMults, upgradeMult, typePowerWeights },
    baseStats,
    rarity,
    upgradeLevel,
    itemType,
  )
}

function loadPowerConfigs(): Promise<[Record<string, number>, Record<string, number>, number]> {
  return Promise.all([
    getGameConfig<Record<string, number>>('item_balance.power_stat_weights', DEFAULT_POWER_STAT_WEIGHTS),
    getGameConfig<Record<string, number>>('item_balance.power_rarity_multipliers', DEFAULT_RARITY_MULTIPLIERS),
    getGameConfig<number>('item_balance.power_upgrade_multiplier', 0.05),
  ])
}

/**
 * Everything the power score reads from config and item balance profiles,
 * loaded up front so the score itself is plain arithmetic.
 *
 * Why this exists: the loot pipeline scores every equipped item and every
 * candidate inside an interactive transaction. `calculateItemPowerScore`
 * reads config and profiles through the global Prisma client, not the
 * transaction, so on a cold cache those reads queue for a pool connection
 * while the transaction holds one. On 2026-11-15 that wait outlived the
 * 5 s transaction timeout and /pvp/match/complete died with P2028
 * ("Transaction not found") on a won fight. Load this before opening the
 * transaction and score with `itemPowerScoreWith` inside it.
 */
export interface ItemPowerContext {
  powerWeights: Record<string, number>
  rarityMults: Record<string, number>
  upgradeMult: number
  /** itemType → powerWeight; a type without a profile scores at 1.0. */
  typePowerWeights: Record<string, number>
}

export async function loadItemPowerContext(): Promise<ItemPowerContext> {
  const [powerWeights, rarityMults, upgradeMult] = await loadPowerConfigs()

  // One query refreshes every profile when any known type is stale, instead
  // of one query per type as the per-item cache would do.
  const now = Date.now()
  const knownTypes = Object.keys(DEFAULT_ITEM_TYPE_WEIGHTS)
  const stale = knownTypes.some((t) => {
    const hit = _itemBalanceProfileCache.get(t)
    return !hit || hit.expiresAt <= now
  })
  if (stale) {
    try {
      const rows = await prisma.itemBalanceProfile.findMany({
        select: { itemType: true, powerWeight: true, statWeights: true },
      })
      for (const row of rows) {
        const fallbackWeights = DEFAULT_ITEM_TYPE_WEIGHTS[row.itemType] ?? { str: 1.0 }
        _itemBalanceProfileCache.set(row.itemType, {
          powerWeight: sanitizePowerWeight(row.powerWeight),
          statWeights: sanitizeStatWeights(row.statWeights, fallbackWeights),
          expiresAt: now + ITEM_BALANCE_PROFILE_CACHE_TTL_MS,
        })
      }
    } catch {
      // Same as getItemBalanceProfile: fall back to whatever is cached / 1.0.
    }
  }

  // Expired entries are left out, like getItemBalanceProfile drops them: a
  // profile deleted in admin (or a failed refresh) scores at 1.0, not at its
  // last cached weight forever.
  const typePowerWeights: Record<string, number> = {}
  for (const [itemType, profile] of _itemBalanceProfileCache) {
    if (profile.expiresAt > now) typePowerWeights[itemType] = profile.powerWeight
  }
  return { powerWeights, rarityMults, upgradeMult, typePowerWeights }
}

/**
 * Power = sum(stat * weight) * rarityMult * (1 + upgradeLevel * upgradeMult) * itemTypePowerWeight
 * Synchronous, no I/O — safe inside a transaction.
 */
export function itemPowerScoreWith(
  ctx: ItemPowerContext,
  baseStats: Record<string, number>,
  rarity: string,
  upgradeLevel: number = 0,
  itemType?: string,
): number {
  let statSum = 0
  for (const [stat, value] of Object.entries(baseStats)) {
    statSum += value * (ctx.powerWeights[stat] ?? 0.5)
  }
  const rarityMult = ctx.rarityMults[rarity] ?? 1.0
  const upgradeBonus = 1 + upgradeLevel * ctx.upgradeMult
  const typePowerWeight = itemType ? (ctx.typePowerWeights[itemType] ?? 1.0) : 1.0
  return Math.round(statSum * rarityMult * upgradeBonus * typePowerWeight)
}

// --- Stat Ranges ---

/**
 * Get the allowed stat range for a given item level.
 */
export async function getStatRangeForLevel(itemLevel: number): Promise<StatRange> {
  const ranges = await getGameConfig<StatRange[]>('item_balance.stat_ranges', DEFAULT_STAT_RANGES)

  for (const range of ranges) {
    if (itemLevel >= range.minLevel && itemLevel <= range.maxLevel) {
      return range
    }
  }

  // If level exceeds all ranges, extrapolate from last range
  const last = ranges[ranges.length - 1]
  if (last && itemLevel > last.maxLevel) {
    const scaleFactor = itemLevel / last.maxLevel
    return {
      minLevel: last.maxLevel + 1,
      maxLevel: itemLevel,
      minStat: Math.round(last.minStat * scaleFactor),
      maxStat: Math.round(last.maxStat * scaleFactor),
    }
  }

  return { minLevel: 1, maxLevel: 5, minStat: 1, maxStat: 8 }
}

// --- Expected Power for a level + rarity ---

/**
 * Calculate the expected power score for an item at a given level and rarity.
 * Used by validation to detect OP or weak items.
 */
export async function getExpectedPower(itemLevel: number, rarity: Rarity, itemType?: ItemType): Promise<number> {
  // Same number the generator writes, plus the midpoint of the drop roll
  // (0–STAT_ROLL_MAX, uniform) that `rollItemStats` adds on top of it.
  const rollMid = (STAT_ROLL_MAX[rarity] ?? STAT_ROLL_MAX.common) / 2
  const avgStat = (await generatorBaseValue(itemLevel, rarity)) * (1 + rollMid)

  // Get item type weights to estimate number of stats — use module-level cache
  let weights: Record<string, number> = { str: 1.0 }
  if (itemType) {
    const profile = await getItemBalanceProfile(itemType)
    if (profile) {
      weights = profile.statWeights
    } else {
      weights = DEFAULT_ITEM_TYPE_WEIGHTS[itemType] ?? { str: 1.0 }
    }
  }

  // Build expected stats
  const expectedStats: Record<string, number> = {}
  for (const [stat, weight] of Object.entries(weights)) {
    expectedStats[stat] = Math.round(avgStat * weight)
  }

  return calculateItemPowerScore(expectedStats, rarity, 0, itemType)
}

// --- Base Stat Generation ---

/**
 * Generate base stats for a new item, reading all config from DB.
 * Replaces the hardcoded generateBaseStats in loot.ts.
 */
/**
 * The primary stat value the generator hands an item of this level and
 * rarity before type weights and the drop roll. ONE formula, read by both
 * `generateBalancedBaseStats` and `getExpectedPower`: until 2026-10-16 the
 * validator measured items against bracket midpoints (L36–50 = 51.5) while
 * the generator wrote 2·L·rarity (L50 legendary = 250), so the generator's
 * own output was flagged "overpowered" from L46 and Tier-6 items had no
 * growth in the validator's eyes (balance audit §3).
 */
export async function generatorBaseValue(itemLevel: number, rarity: Rarity): Promise<number> {
  const [rarityMults, formula, scalingBase, exponent] = await Promise.all([
    getGameConfig<Record<string, number>>('item_balance.rarity_multipliers', DEFAULT_RARITY_MULTIPLIERS),
    getGameConfig<string>('item_balance.level_scaling_formula', 'linear'),
    getGameConfig<number>('item_balance.level_scaling_base', 2),
    getGameConfig<number>('item_balance.level_scaling_exponent', 1.0),
  ])
  const mult = rarityMults[rarity] ?? 1.0
  switch (formula) {
    case 'exponential':
      return Math.max(1, Math.round(Math.pow(itemLevel, exponent) * scalingBase * mult))
    case 'logarithmic':
      return Math.max(1, Math.round(Math.log2(itemLevel + 1) * scalingBase * mult * 3))
    case 'linear':
    default:
      return Math.max(1, Math.round(itemLevel * scalingBase * mult))
  }
}

export async function generateBalancedBaseStats(
  itemType: ItemType,
  rarity: Rarity,
  itemLevel: number,
): Promise<Record<string, number>> {
  const baseValue = await generatorBaseValue(itemLevel, rarity)

  // Get item type stat weights from ItemBalanceProfile
  const profile = await getItemBalanceProfile(itemType)
  const statWeights = profile
    ? profile.statWeights
    : (DEFAULT_ITEM_TYPE_WEIGHTS[itemType] ?? { str: 1.0 })

  // Generate stats based on weights
  const stats: Record<string, number> = {}
  for (const [stat, weight] of Object.entries(statWeights)) {
    stats[stat] = Math.max(1, Math.round(baseValue * weight))
  }

  return stats
}

// --- Economy ---

/**
 * Calculate sell price based on rarity and item level.
 */
export async function calculateSellPrice(
  rarity: Rarity,
  itemLevel: number,
): Promise<number> {
  const sellPriceByRarity = await getGameConfig<Record<string, number>>(
    'item_balance.sell_price_by_rarity',
    DEFAULT_SELL_PRICE_BY_RARITY,
  )
  const basePrice = sellPriceByRarity[rarity] ?? 10
  return basePrice * itemLevel
}

/**
 * Calculate buy price from sell price.
 */
export async function calculateBuyPrice(sellPrice: number): Promise<number> {
  const multiplier = await getGameConfig<number>('item_balance.buy_price_multiplier', 4)
  return Math.round(sellPrice * multiplier)
}

/**
 * Calculate sell price from power score (alternative formula).
 */
export async function calculatePricefromPower(powerScore: number): Promise<{ sellPrice: number; buyPrice: number }> {
  const [ratio, buyMult] = await Promise.all([
    getGameConfig<number>('item_balance.power_to_price_ratio', 5),
    getGameConfig<number>('item_balance.buy_price_multiplier', 4),
  ])
  const sellPrice = Math.round(powerScore * ratio)
  return { sellPrice, buyPrice: Math.round(sellPrice * buyMult) }
}

// --- Repair ---

/** Gold per missing durability point, before the rarity multiplier. */
export const REPAIR_GOLD_PER_POINT = 5
// 2026-12-18: epic 2.0 -> 1.5, legendary 3.0 -> 2.0. On the catalog simulator
// (scripts/simulate-progression.ts) a full-stamina player in bought gear paid
// 48% of everything earned in 90 days to repairs; ECONOMY_RULES R7.1 asks for
// 25-35%. With these two steps the same player pays 33%. The client reads this
// table from /api/game/init, so the price it shows follows without an update.
export const REPAIR_RARITY_MULTIPLIERS: Record<string, number> = {
  common: 1.0, uncommon: 1.2, rare: 1.5, epic: 1.5, legendary: 2.0,
}

/**
 * Gold to restore an item to full durability. The only formula: /shop/repair
 * charges it and /game/init sends its inputs so the client shows this price.
 */
export function repairCost(missingDurability: number, rarity: string | null | undefined): number {
  const mult = REPAIR_RARITY_MULTIPLIERS[rarity ?? 'common'] ?? 1.0
  return Math.ceil(Math.max(0, missingDurability) * REPAIR_GOLD_PER_POINT * mult)
}

// --- Upgrades ---

/**
 * Get the gold cost for an upgrade attempt.
 */
export async function getUpgradeCost(currentUpgradeLevel: number): Promise<number> {
  const [formula, base, exponent] = await Promise.all([
    getGameConfig<string>('item_balance.upgrade_cost_formula', 'exponential'),
    getGameConfig<number>('item_balance.upgrade_cost_base', 150),
    getGameConfig<number>('item_balance.upgrade_cost_exponent', 1.4),
  ])

  const level = currentUpgradeLevel + 1

  switch (formula) {
    case 'exponential':
      return Math.round(base * Math.pow(level, exponent))
    case 'linear':
    default:
      return level * base
  }
}

/**
 * Get the success chance for an upgrade attempt (0-100).
 */
export async function getUpgradeSuccessChance(currentUpgradeLevel: number): Promise<number> {
  // One table. This used to carry its own v2 fallback (…25, 15) while
  // live-config's getUpgradeChancesConfig — the one shipped to the client in
  // /game/init — fell back to v3 (…30, 20). With `upgrade_chances` unseeded the
  // UI advertised 30/20 and the server rolled 25/15.
  const chances = await getUpgradeChancesConfig()
  if (currentUpgradeLevel >= chances.length) return 0
  if (currentUpgradeLevel < 0) return chances[0] ?? 0
  return chances[currentUpgradeLevel] ?? 0
}

/**
 * Get the upgrade protection scroll gem cost.
 */
export async function getUpgradeProtectionCost(): Promise<number> {
  return getGameConfig<number>('item_balance.upgrade_protection_gem_cost', GEM_COSTS.UPGRADE_PROTECTION)
}

/**
 * Get the upgrade level threshold at which failure causes downgrade.
 *
 * Economy v3 (2026-04-13): default raised 5 → 8. In the route, comparison is
 * `currentLevel >= threshold`, where `currentLevel` is the level BEFORE the
 * attempt. So threshold=8 means downgrade kicks in when attempting +9 or +10
 * — matching ECONOMY_RULES.md R7.3 ("downgrade-by-1 failure at +9/+10").
 *
 * Prod GameConfig override (`item_balance.upgrade_failure_downgrade_threshold`)
 * MUST be updated to 8 in the admin panel as part of the v3 rollout — fresh
 * environments inherit 8 from this default, but existing prod still has 5
 * until explicitly changed.
 */
export async function getUpgradeDowngradeThreshold(): Promise<number> {
  return getGameConfig<number>('item_balance.upgrade_failure_downgrade_threshold', 8)
}

export async function getUpgradeMoveShare(): Promise<number> {
  return getGameConfig<number>('item_balance.upgrade_move_share', UPGRADE_MOVE_SHARE)
}

export async function getUpgradeMoveCost(levels: number): Promise<number> {
  const [share, costs] = await Promise.all([
    getUpgradeMoveShare(),
    Promise.all(Array.from({ length: Math.max(0, levels) }, (_, level) => getUpgradeCost(level))),
  ])
  return upgradeMoveCost(costs, levels, share)
}

/**
 * Get the stat bonus added per upgrade level per stat.
 */
export async function getUpgradeStatBonus(): Promise<number> {
  return getGameConfig<number>('item_balance.upgrade_stat_bonus_per_level', 1)
}

// --- Derived Stats ---

/** The coefficients of maxHp, armor and magicResist, as GameConfig has them. */
export interface DerivedStatsConfig {
  hpBase: number
  hpPerVit: number
  hpPerEnd: number
  armorPerEnd: number
  armorPerStr: number
  mrPerWis: number
  mrPerInt: number
}

/** One config read for any number of `derivedStatsWith` calls (never read config in a loop). */
export async function loadDerivedStatsConfig(): Promise<DerivedStatsConfig> {
  const cfg = await getGameConfigs({
    'item_balance.hp_base': 80,
    'item_balance.hp_per_vit': 5,
    'item_balance.hp_per_end': 3,
    'item_balance.armor_per_end': 2,
    'item_balance.armor_per_str': 0.5,
    'item_balance.mr_per_wis': 2,
    'item_balance.mr_per_int': 0.5,
  })

  return {
    hpBase: cfg['item_balance.hp_base'] as number,
    hpPerVit: cfg['item_balance.hp_per_vit'] as number,
    hpPerEnd: cfg['item_balance.hp_per_end'] as number,
    armorPerEnd: cfg['item_balance.armor_per_end'] as number,
    armorPerStr: cfg['item_balance.armor_per_str'] as number,
    mrPerWis: cfg['item_balance.mr_per_wis'] as number,
    mrPerInt: cfg['item_balance.mr_per_int'] as number,
  }
}

/** maxHp, armor and magicResist of total stats, with coefficients already loaded. */
export function derivedStatsWith(
  cfg: DerivedStatsConfig,
  stats: StatBlock,
): { maxHp: number; armor: number; magicResist: number } {
  return {
    maxHp: Math.round(cfg.hpBase + stats.vit * cfg.hpPerVit + stats.end * cfg.hpPerEnd),
    armor: Math.floor(stats.end * cfg.armorPerEnd + stats.str * cfg.armorPerStr),
    magicResist: Math.floor(stats.wis * cfg.mrPerWis + stats.int * cfg.mrPerInt),
  }
}

/**
 * Calculate derived stats (maxHp, armor, magicResist) from total stats.
 * Reads formula coefficients from GameConfig.
 */
export async function calculateDerivedStatsFromConfig(
  stats: StatBlock,
): Promise<{ maxHp: number; armor: number; magicResist: number }> {
  return derivedStatsWith(await loadDerivedStatsConfig(), stats)
}

// --- Combat ---

/**
 * Get the damage formula for a character class from config.
 */
export async function getClassDamageFormula(
  characterClass: string,
): Promise<ClassDamageScaling> {
  const scaling = await getGameConfig<Record<string, unknown>>(
    'item_balance.class_damage_scaling',
    DEFAULT_CLASS_DAMAGE_SCALING,
  )
  const fallback = DEFAULT_CLASS_DAMAGE_SCALING[characterClass] ?? DEFAULT_CLASS_DAMAGE_SCALING.warrior

  if (!scaling || typeof scaling !== 'object' || Array.isArray(scaling)) {
    return fallback
  }

  return sanitizeClassDamageScalingEntry(
    scaling[characterClass],
    fallback,
  )
}

// --- Drop Tuning ---

/**
 * Get drop tuning configuration values.
 */
export async function getDropTuningConfig(): Promise<{
  lukBonusPerPoint: number
  dropChanceCap: number
  levelRarityBonusPerLevel: number
  levelRarityBonusDistribution: Record<string, number>
  levelVariance: number
}> {
  const cfg = await getGameConfigs({
    'item_balance.luk_drop_bonus_per_point': 0.003,
    'item_balance.drop_chance_cap': 0.95,
    'item_balance.level_rarity_bonus_per_level': 0.2,
    'item_balance.level_rarity_bonus_distribution': { rare: 0.4, epic: 0.35, legendary: 0.25 },
    'item_balance.level_variance': 2,
  })

  return {
    lukBonusPerPoint: cfg['item_balance.luk_drop_bonus_per_point'] as number,
    dropChanceCap: cfg['item_balance.drop_chance_cap'] as number,
    levelRarityBonusPerLevel: cfg['item_balance.level_rarity_bonus_per_level'] as number,
    levelRarityBonusDistribution: cfg['item_balance.level_rarity_bonus_distribution'] as Record<string, number>,
    levelVariance: cfg['item_balance.level_variance'] as number,
  }
}

/**
 * Get rarity multipliers for stat generation.
 */
export async function getRarityMultipliers(): Promise<Record<string, number>> {
  return getGameConfig<Record<string, number>>('item_balance.rarity_multipliers', DEFAULT_RARITY_MULTIPLIERS)
}

// --- Bulk Power Score Calculation ---

/**
 * Calculate power scores for all items in the catalog.
 * Returns array of items with their actual and expected power scores.
 */
export async function calculateAllItemPowerScores(filters?: {
  itemType?: string
  rarity?: string
  minLevel?: number
  maxLevel?: number
  sortBy?: 'deviation' | 'power' | 'level'
  limit?: number
  offset?: number
}): Promise<{
  items: Array<{
    id: string
    catalogId: string
    itemName: string
    itemType: string
    rarity: string
    itemLevel: number
    baseStats: Record<string, number>
    powerScore: number
    expectedPower: number
    deviation: number
    deviationPercent: number
    status: 'ok' | 'overpowered' | 'underpowered'
  }>
  total: number
}> {
  const where: Record<string, unknown> = {}
  if (filters?.itemType) where.itemType = filters.itemType
  if (filters?.rarity) where.rarity = filters.rarity
  if (filters?.minLevel || filters?.maxLevel) {
    where.itemLevel = {
      ...(filters?.minLevel ? { gte: filters.minLevel } : {}),
      ...(filters?.maxLevel ? { lte: filters.maxLevel } : {}),
    }
  }

  const [items, total] = await Promise.all([
    prisma.item.findMany({
      where: where as never,
      orderBy: { itemLevel: 'asc' },
      take: filters?.limit ?? 100,
      skip: filters?.offset ?? 0,
    }),
    prisma.item.count({ where: where as never }),
  ])

  const threshold = await getGameConfig<number>('item_balance.validation_power_deviation_threshold', 0.3)

  const results = await Promise.all(
    items.map(async (item) => {
      const baseStats = (item.baseStats as Record<string, number>) ?? {}
      const powerScore = await calculateItemPowerScore(
        baseStats,
        item.rarity as Rarity,
        0,
        item.itemType as ItemType,
      )
      const expectedPower = await getExpectedPower(
        item.itemLevel,
        item.rarity as Rarity,
        item.itemType as ItemType,
      )
      const deviation = expectedPower > 0 ? (powerScore - expectedPower) / expectedPower : 0
      const deviationPercent = Math.round(deviation * 100)

      let status: 'ok' | 'overpowered' | 'underpowered' = 'ok'
      if (deviation > threshold) status = 'overpowered'
      else if (deviation < -threshold) status = 'underpowered'

      return {
        id: item.id,
        catalogId: item.catalogId,
        itemName: item.itemName,
        itemType: item.itemType,
        rarity: item.rarity,
        itemLevel: item.itemLevel,
        baseStats,
        powerScore,
        expectedPower,
        deviation: Math.round(deviation * 1000) / 1000,
        deviationPercent,
        status,
      }
    }),
  )

  // Sort
  if (filters?.sortBy === 'deviation') {
    results.sort((a, b) => Math.abs(b.deviation) - Math.abs(a.deviation))
  } else if (filters?.sortBy === 'power') {
    results.sort((a, b) => b.powerScore - a.powerScore)
  }

  return { items: results, total }
}
