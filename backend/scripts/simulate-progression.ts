// =============================================================================
// simulate-progression.ts — a player's first months on the real item catalog
// =============================================================================
//
// Usage:
//   cd backend && tsx scripts/simulate-progression.ts
//   cd backend && tsx scripts/simulate-progression.ts --players 300 --days 90 --seed 7
//
// Why this sits next to simulate-economy.ts: that simulator spends gold by
// assumption (a share of players upgrade, a repair bill from a level formula
// the game does not charge). This one plays the game's own rules day by day
// and lets the wallet show what is left: PvP rewards from balance.ts, drops
// through the gear-aware picker, the shop stocked from the catalog at its
// stored prices, repairs at the live per-point price.
//
// What it does not model: dungeons, the Descent, the Battle Pass, gems, stat
// rolls on drops, and any effect of gear on the win rate (the win rate is an
// input). Read its numbers as "a PvP-only player who repairs and shops".
//
//   --kit     what a casual, a regular and a hardcore player wear at each level
//             (the boss curve stands on it: tests/helpers/talent-sim.ts, expectedKit)
//   --types   the same three at days 1, 7, 14, 30, 60 and 90
//   --upgrades  the same three with the anvil: never, to +5, and with the
//             upgrade moving to the next piece
//
// The catalog is a snapshot (scripts/data/item-catalog.snapshot.json): prices
// and drop weights live in the items table, not in code. Refresh the snapshot
// when the catalog changes.

import { readFileSync } from 'node:fs'
import { join } from 'node:path'
import {
  DAILY_LOGIN_REWARDS,
  DROP_CHANCES,
  FIRST_WIN_BONUS,
  GOLD_REWARDS,
  PRESTIGE,
  RARITY_DISTRIBUTION,
  STAMINA,
  UPGRADE_CHANCES,
  UPGRADE_DOWNGRADE_LEVELS,
  UPGRADE_MOVE_SHARE,
  XP_REWARDS,
  chaGoldBonus,
  levelScaledReward,
  salePrice,
  streakGoldMultiplier,
  upgradeCost,
  upgradeMoveCost,
  xpToNextLevel,
} from '../src/lib/game/balance'
import { CLASS_COMPAT } from '../src/lib/game/class-compat'
import { ITEM_TYPE_TO_SLOTS } from '../src/lib/game/equip-slots'
import { classStats, fitsWorn, lootLevelWindow, pityRarity } from '../src/lib/game/loot-fit'
import { DAILY_BONUS_REWARD } from '../src/lib/game/daily-quests'
import { MILESTONES } from '../src/lib/game/milestones'

// --- Mirrors of values that live where a pure script cannot import them -----

/** item-balance.ts `REPAIR_GOLD_PER_POINT` (that module opens a DB client on import). */
export const SIM_REPAIR_GOLD_PER_POINT = 5
/** item-balance.ts `REPAIR_RARITY_MULTIPLIERS`. */
export const SIM_REPAIR_RARITY_MULTIPLIERS: Record<Rarity, number> = {
  common: 1.0, uncommon: 1.2, rare: 1.5, epic: 1.5, legendary: 2.0,
}
/** UPGRADE_LEVEL_COSTS[n] = gold for one try at +n → +n+1 (/shop/upgrade). */
const UPGRADE_LEVEL_COSTS: readonly number[] = UPGRADE_CHANCES.map((_, level) => upgradeCost(level + 1))
/** A miss from this level up takes one level back (item_balance.upgrade_failure_downgrade_threshold). */
const UPGRADE_DOWNGRADE_FROM = Math.min(...UPGRADE_DOWNGRADE_LEVELS) - 1
/** Production drop tuning (`game_config` item_balance.*). */
const LEVEL_RARITY_BONUS_PER_LEVEL = 0.2
const LEVEL_RARITY_BONUS_SHARE = { rare: 0.4, epic: 0.35, legendary: 0.25 } as const
const LUK_DROP_BONUS_PER_POINT = 0.003
const DROP_CHANCE_CAP = 0.95
const POWER_STAT_WEIGHTS: Record<string, number> = {
  str: 1, agi: 1, int: 1, vit: 0.8, end: 0.7, wis: 0.7, luk: 0.5, cha: 0.3,
}
const POWER_RARITY_MULT: Record<Rarity, number> = {
  common: 1, uncommon: 1.3, rare: 1.6, epic: 2, legendary: 2.5,
}
/** api/quests/daily `QUEST_POOL` without shell_game_play: the mean of three quests. */
const QUESTS_GOLD_PER_DAY = 500
const QUESTS_XP_PER_DAY = 365
/**
 * One slot, three collects a day. gold-mine.ts: 40–100 a cart, chest 150 per 5 hauls = 300.
 * runaway-cart.ts: three rides at ≈ 100 gold and ≈ 13 of chest gold = 338.
 */
const MINE_GOLD_PER_DAY = 638
const MINE_UNLOCK_LEVEL = 6
/** tutorial.ts `WELCOME_GIFT.baseGold`. */
const STARTING_GOLD = 500
/** A player repairs an item once it drops below this durability. */
const REPAIR_BELOW = 40
const MAX_DURABILITY = 100

export type Rarity = 'common' | 'uncommon' | 'rare' | 'epic' | 'legendary'
const RARITIES: readonly Rarity[] = ['common', 'uncommon', 'rare', 'epic', 'legendary']

interface CatalogItem {
  id: string
  type: string
  rarity: Rarity
  level: number
  cls: string | null
  buy: number
  sell: number
  drop: number | null
  stats: Record<string, number>
}

interface Worn {
  item: CatalogItem
  durability: number
  /** Upgrade level, +0 to +10. */
  plus: number
}

export interface Scenario {
  name: string
  fightsPerDay: number
  winRate: number
  days: number
  characterClass: string
  cha: number
  luk: number
  /** 'live' = balance.ts `xpToNextLevel`; 'quadratic' = 480 + 15·L², the 90-day season draft. */
  xpCurve: 'live' | 'quadratic'
  /** Multiplier on the shop price of legendary items. */
  legendaryPriceMult: number
  /** Highest rarity the shop sells. */
  shopMaxRarity: Rarity
  repairMult: Record<Rarity, number>
  /**
   * The upgrade level the player works every worn piece up to, best piece
   * first, with what is left after repairs and the shop. 0 = never upgrades,
   * which is what the simulator assumed before 2026-12-31.
   */
  upgradeTo: number
  /** A new piece takes the old one's upgrade for the move price (/shop/upgrade/move). */
  upgradeCarries: boolean
}

export interface Checkpoint {
  day: number
  level: number
  wallet: number
  legendary: number
  epic: number
  emptySlots: number
  /** Upgrade levels on all worn pieces together. */
  plus: number
}

export interface ScenarioResult {
  name: string
  /** Mean day a level was reached; null when fewer than half the players got there. */
  dayReached: Record<number, number | null>
  checkpoints: Checkpoint[]
  goldIn: number
  spentShop: number
  spentRepair: number
  spentUpgrade: number
  spentMove: number
  /** Upgrade levels paid for and then lost with a replaced piece. */
  plusLost: number
  sinkRatio: number
  /** Items (not empty rolls) dropped per day over the last 30 days. */
  lateItemDropsPerDay: number
  /** Mean day all eleven slots held a legendary; null when fewer than half got there. */
  fullLegendaryDay: number | null
  /** What a hero wears on the day he reaches a level: mean pieces of each rarity, and the day. */
  kitAtLevel: Record<number, Record<Rarity | 'day', number>>
}

export const BASELINE: Scenario = {
  name: 'live',
  fightsPerDay: STAMINA.FREE_PVP_PER_DAY + Math.floor(STAMINA.MAX / STAMINA.PVP_COST),
  winRate: 0.75,
  days: 90,
  characterClass: 'warrior',
  cha: 10,
  luk: 10,
  xpCurve: 'live',
  legendaryPriceMult: 1,
  shopMaxRarity: 'legendary',
  repairMult: SIM_REPAIR_RARITY_MULTIPLIERS,
  upgradeTo: 0,
  upgradeCarries: false,
}

const LEVEL_MARKS = [10, 20, 30, 40, 50] as const
const DAY_MARKS = [1, 7, 14, 30, 60, 90] as const
/** Eleven slots for twelve kinds of gear (equip-slots.ts). */
const SLOT_COUNT = 11

function mulberry32(seed: number): () => number {
  let a = seed >>> 0
  return () => {
    a = (a + 0x6d2b79f5) >>> 0
    let t = a
    t = Math.imul(t ^ (t >>> 15), t | 1)
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61)
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296
  }
}

export function loadCatalog(): CatalogItem[] {
  const file = join(__dirname, 'data', 'item-catalog.snapshot.json')
  const parsed = JSON.parse(readFileSync(file, 'utf8')) as { items: CatalogItem[] }
  return parsed.items
}

/** A piece's power as the class feels it (loot-fit.ts `classStats`): what the bag and the loot filter weigh. */
function power(item: CatalogItem, characterClass: string): number {
  let sum = 0
  for (const [stat, value] of Object.entries(classStats(item.stats, characterClass))) {
    sum += (POWER_STAT_WEIGHTS[stat] ?? 0) * value
  }
  return sum * POWER_RARITY_MULT[item.rarity]
}

/** The slots a piece is weighed against: a weapon against the main hand alone (equip-slots.ts `rivalSlots`). */
function slotsOf(type: string): string[] {
  return type === 'weapon' ? ['weapon'] : (ITEM_TYPE_TO_SLOTS as Record<string, string[]>)[type] ?? [type]
}

/** Where a piece of this kind would go: the first empty slot, else the one with the weakest piece. */
function placeFor(worn: Map<string, Worn>, type: string, characterClass: string): { slot: string; piece: Worn | undefined } {
  let best: { slot: string; piece: Worn | undefined } | null = null
  for (const slot of slotsOf(type)) {
    const piece = worn.get(slot)
    if (!piece) return { slot, piece: undefined }
    if (!best || power(piece.item, characterClass) < power((best.piece as Worn).item, characterClass)) best = { slot, piece }
  }
  return best as { slot: string; piece: Worn | undefined }
}

function canWear(characterClass: string, restriction: string | null): boolean {
  if (!restriction) return true
  const compat = (CLASS_COMPAT as Record<string, readonly string[]>)[characterClass] ?? [characterClass]
  return compat.includes(restriction)
}

function xpNeeded(level: number, curve: Scenario['xpCurve']): number {
  return curve === 'live' ? xpToNextLevel(level) : 480 + 15 * level * level
}

/** loot.ts `rollRarityWith` before the pity lift, which `pickDrop` adds. */
function rollRarity(level: number, rng: () => number): Rarity {
  const bonus = Math.max(0, (level - 1) * LEVEL_RARITY_BONUS_PER_LEVEL)
  const weights: Record<Rarity, number> = {
    common: Math.max(RARITY_DISTRIBUTION.common - bonus, 10),
    uncommon: RARITY_DISTRIBUTION.uncommon,
    rare: RARITY_DISTRIBUTION.rare + bonus * LEVEL_RARITY_BONUS_SHARE.rare,
    epic: RARITY_DISTRIBUTION.epic + bonus * LEVEL_RARITY_BONUS_SHARE.epic,
    legendary: RARITY_DISTRIBUTION.legendary + bonus * LEVEL_RARITY_BONUS_SHARE.legendary,
  }
  let roll = rng() * RARITIES.reduce((sum, r) => sum + weights[r], 0)
  for (const rarity of RARITIES) {
    roll -= weights[rarity]
    if (roll <= 0) return rarity
  }
  return 'common'
}

/**
 * loot.ts `pickRelevantCatalogItem`: same pools, the level window, the slot and
 * class filters of loot-fit.ts, same fallback ladder. `streak`: empty drops in a
 * row, which lift the rarity to epic at most.
 */
function pickDrop(
  catalog: CatalogItem[],
  rolled: Rarity,
  type: string,
  level: number,
  characterClass: string,
  worn: Map<string, Worn>,
  rng: () => number,
  streak: number = 0,
): CatalogItem | null {
  const rarity = pityRarity(rolled, streak >= 10 ? 2 : streak >= 5 ? 1 : 0)
  const window = lootLevelWindow(level)
  const tryPool = (r: Rarity, t: string | null): CatalogItem | null => {
    const passing = catalog.filter((c) => {
      if (c.rarity !== r || (t !== null && c.type !== t)) return false
      if (c.level < window.min || c.level > window.max || (c.drop ?? 0) <= 0 || !canWear(characterClass, c.cls)) return false
      const equipped = placeFor(worn, c.type, characterClass).piece
      return fitsWorn(power(c, characterClass), equipped ? power(equipped.item, characterClass) : 0)
    })
    if (passing.length === 0) return null
    let roll = rng() * passing.reduce((sum, c) => sum + (c.drop ?? 1), 0)
    for (const c of passing) {
      roll -= c.drop ?? 1
      if (roll <= 0) return c
    }
    return passing[passing.length - 1] ?? null
  }
  const start = RARITIES.indexOf(rarity)
  let found = tryPool(rarity, type) ?? tryPool(rarity, null)
  for (let i = start - 1; i >= 0 && !found; i--) found = tryPool(RARITIES[i] as Rarity, type)
  for (let i = start - 1; i >= 0 && !found; i--) found = tryPool(RARITIES[i] as Rarity, null)
  return found
}

interface PlayerRun {
  dayReached: Map<number, number>
  checkpoints: Map<number, Checkpoint>
  goldIn: number
  spentShop: number
  spentRepair: number
  spentUpgrade: number
  spentMove: number
  plusLost: number
  lateItemDrops: number
  fullLegendaryDay: number | null
  kitAtLevel: Map<number, Record<Rarity | 'day', number>>
}

function simulatePlayer(s: Scenario, catalog: CatalogItem[], types: string[], rng: () => number): PlayerRun {
  const worn = new Map<string, Worn>()
  const owned = new Set<string>()
  const milestoneGold = new Map<number, number>(MILESTONES.map((m) => [m.level, m.reward.gold]))
  const shopMaxIndex = RARITIES.indexOf(s.shopMaxRarity)
  const dropChance = Math.min(DROP_CHANCES.pvp + s.luk * LUK_DROP_BONUS_PER_POINT, DROP_CHANCE_CAP)
  const loginGoldPerDay =
    DAILY_LOGIN_REWARDS.reduce((sum, r) => sum + (r.type === 'gold' ? r.amount : 0), 0) / DAILY_LOGIN_REWARDS.length

  let level = 1
  let xp = 0
  let gold = STARTING_GOLD
  let winStreak = 0
  // loot.ts trashLootStreak: empty drops in a row.
  let emptyDrops = 0
  const run: PlayerRun = {
    dayReached: new Map(), checkpoints: new Map(), goldIn: STARTING_GOLD,
    spentShop: 0, spentRepair: 0, spentUpgrade: 0, spentMove: 0, plusLost: 0, lateItemDrops: 0, fullLegendaryDay: null, kitAtLevel: new Map(),
  }

  const equip = (item: CatalogItem): void => {
    const { slot, piece: old } = placeFor(worn, item.type, s.characterClass)
    let plus = 0
    if (old) {
      // The blacksmith moves the upgrade over when the rules let him and the
      // purse covers it; otherwise the levels go with the old piece, and its
      // sale pays a part of them back (balance.ts salePrice).
      const moveCost = upgradeMoveCost(UPGRADE_LEVEL_COSTS, old.plus, UPGRADE_MOVE_SHARE)
      if (s.upgradeCarries && old.plus > 0 && moveCost <= gold) {
        gold -= moveCost
        run.spentMove += moveCost
        plus = old.plus
        old.plus = 0
      }
      run.plusLost += old.plus
      const sale = salePrice(old.item.sell, old.plus)
      gold += sale
      run.goldIn += sale
    }
    worn.set(slot, { item, durability: MAX_DURABILITY, plus })
    owned.add(item.id)
  }

  // Starter kit: a common weapon and chest piece (ECONOMY_RULES R15).
  for (const type of ['weapon', 'chest']) {
    const starter = catalog.find((c) => c.type === type && c.rarity === 'common' && canWear(s.characterClass, c.cls))
    if (starter) worn.set(type, { item: starter, durability: MAX_DURABILITY, plus: 0 })
  }

  for (let day = 1; day <= s.days; day++) {
    let wonToday = false
    for (let fight = 0; fight < s.fightsPerDay; fight++) {
      const won = rng() < s.winRate
      let fightGold = chaGoldBonus(
        levelScaledReward(won ? GOLD_REWARDS.PVP_WIN_BASE : GOLD_REWARDS.PVP_LOSS_BASE, level),
        s.cha,
      )
      let fightXp = levelScaledReward(won ? XP_REWARDS.PVP_WIN_XP : XP_REWARDS.PVP_LOSS_XP, level)
      if (won) {
        const streakBonus = streakGoldMultiplier(winStreak + 1)
        if (streakBonus > 0) fightGold = Math.floor(fightGold * (1 + streakBonus))
        if (!wonToday) {
          fightGold *= FIRST_WIN_BONUS.GOLD_MULT
          fightXp *= FIRST_WIN_BONUS.XP_MULT
          wonToday = true
        }
        winStreak++
      } else {
        winStreak = 0
      }
      gold += fightGold
      run.goldIn += fightGold
      xp += fightXp

      for (const slot of worn.values()) {
        slot.durability = Math.max(0, slot.durability - (1 + Math.floor(rng() * 3)))
      }

      if (won && rng() < dropChance) {
        const type = types[Math.floor(rng() * types.length)] as string
        const item = pickDrop(catalog, rollRarity(level, rng), type, level, s.characterClass, worn, rng, emptyDrops)
        emptyDrops = item ? 0 : Math.min(15, emptyDrops + 1)
        if (item) {
          if (day > s.days - 30) run.lateItemDrops++
          const current = placeFor(worn, item.type, s.characterClass).piece
          if (!current || power(item, s.characterClass) > power(current.item, s.characterClass)) {
            equip(item)
          } else {
            gold += item.sell
            run.goldIn += item.sell
          }
        }
      }
    }

    const dailyGold =
      QUESTS_GOLD_PER_DAY + DAILY_BONUS_REWARD.gold + loginGoldPerDay + (level >= MINE_UNLOCK_LEVEL ? MINE_GOLD_PER_DAY : 0)
    gold += dailyGold
    run.goldIn += dailyGold
    xp += QUESTS_XP_PER_DAY + DAILY_BONUS_REWARD.xp

    while (level < PRESTIGE.MAX_LEVEL && xp >= xpNeeded(level, s.xpCurve)) {
      xp -= xpNeeded(level, s.xpCurve)
      level++
      const bonus = milestoneGold.get(level) ?? 0
      gold += bonus
      run.goldIn += bonus
      if ((LEVEL_MARKS as readonly number[]).includes(level)) run.dayReached.set(level, day)
    }

    // Repairs first, best gear first: a broken item gives no stats.
    const byPower = [...worn.values()].sort((a, b) => power(b.item, s.characterClass) - power(a.item, s.characterClass))
    for (const slot of byPower) {
      if (slot.durability >= REPAIR_BELOW) continue
      const cost = Math.ceil(
        (MAX_DURABILITY - slot.durability) * SIM_REPAIR_GOLD_PER_POINT * s.repairMult[slot.item.rarity],
      )
      if (cost > gold) continue
      gold -= cost
      run.spentRepair += cost
      slot.durability = MAX_DURABILITY
    }

    // Shop: buy the best power-per-gold upgrade the wallet covers, until none is left.
    for (let purchases = 0; purchases < types.length; purchases++) {
      let best: { item: CatalogItem; price: number; score: number } | null = null
      for (const c of catalog) {
        if (c.level > level + 2 || owned.has(c.id) || !canWear(s.characterClass, c.cls)) continue
        if (RARITIES.indexOf(c.rarity) > shopMaxIndex) continue
        const price = Math.round(c.buy * (c.rarity === 'legendary' ? s.legendaryPriceMult : 1))
        if (price <= 0 || price > gold) continue
        const current = placeFor(worn, c.type, s.characterClass).piece
        const currentPower = current ? power(current.item, s.characterClass) : 0
        const gain = power(c, s.characterClass) - currentPower
        if (gain <= currentPower * 0.05) continue
        const score = gain / price
        if (!best || score > best.score) best = { item: c, price, score }
      }
      if (!best) break
      gold -= best.price
      run.spentShop += best.price
      equip(best.item)
    }

    // The anvil, with what the shop left: best piece first, one level at a
    // time, no protection scroll (a miss from +8 up takes a level back).
    if (s.upgradeTo > 0) {
      for (const slot of [...worn.values()].sort((a, b) => power(b.item, s.characterClass) - power(a.item, s.characterClass))) {
        for (let tries = 0; tries < 200 && slot.plus < Math.min(s.upgradeTo, UPGRADE_CHANCES.length); tries++) {
          const cost = UPGRADE_LEVEL_COSTS[slot.plus] as number
          if (cost > gold) break
          gold -= cost
          run.spentUpgrade += cost
          if (rng() * 100 < (UPGRADE_CHANCES[slot.plus] as number)) slot.plus += 1
          else if (slot.plus >= UPGRADE_DOWNGRADE_FROM) slot.plus -= 1
        }
      }
    }

    const rarities = [...worn.values()].map((slot) => slot.item.rarity)
    const legendary = rarities.filter((r) => r === 'legendary').length
    // The kit a level is first seen in, after that day's shopping.
    for (let l = (run.kitAtLevel.size ? Math.max(...run.kitAtLevel.keys()) : 0) + 1; l <= level; l++) {
      const kit = { day, common: 0, uncommon: 0, rare: 0, epic: 0, legendary: 0 }
      for (const r of rarities) kit[r]++
      run.kitAtLevel.set(l, kit)
    }
    if (run.fullLegendaryDay === null && legendary === SLOT_COUNT) run.fullLegendaryDay = day
    if ((DAY_MARKS as readonly number[]).includes(day)) {
      run.checkpoints.set(day, {
        day, level, wallet: gold, legendary,
        epic: rarities.filter((r) => r === 'epic').length,
        emptySlots: SLOT_COUNT - worn.size,
        plus: [...worn.values()].reduce((sum, slot) => sum + slot.plus, 0),
      })
    }
  }
  return run
}

function mean(values: number[]): number {
  return values.length === 0 ? 0 : values.reduce((a, b) => a + b, 0) / values.length
}

function median(values: number[]): number {
  if (values.length === 0) return 0
  const sorted = [...values].sort((a, b) => a - b)
  return sorted[Math.floor(sorted.length / 2)] as number
}

export function runScenario(s: Scenario, opts: { players: number; seed: number }): ScenarioResult {
  const catalog = loadCatalog()
  const types = [...new Set(catalog.map((c) => c.type))].sort()
  const rng = mulberry32(opts.seed)
  const runs: PlayerRun[] = []
  for (let i = 0; i < opts.players; i++) runs.push(simulatePlayer(s, catalog, types, rng))

  const dayReached: Record<number, number | null> = {}
  for (const mark of LEVEL_MARKS) {
    const days = runs.flatMap((r) => (r.dayReached.has(mark) ? [r.dayReached.get(mark) as number] : []))
    dayReached[mark] = days.length * 2 >= runs.length ? Math.round(mean(days)) : null
  }
  const checkpoints: Checkpoint[] = []
  for (const mark of DAY_MARKS) {
    const at = runs.flatMap((r) => (r.checkpoints.has(mark) ? [r.checkpoints.get(mark) as Checkpoint] : []))
    if (at.length === 0) continue
    checkpoints.push({
      day: mark,
      level: Math.round(mean(at.map((c) => c.level))),
      wallet: Math.round(median(at.map((c) => c.wallet))),
      legendary: Math.round(mean(at.map((c) => c.legendary)) * 10) / 10,
      epic: Math.round(mean(at.map((c) => c.epic)) * 10) / 10,
      emptySlots: Math.round(mean(at.map((c) => c.emptySlots)) * 10) / 10,
      plus: Math.round(mean(at.map((c) => c.plus)) * 10) / 10,
    })
  }
  const goldIn = mean(runs.map((r) => r.goldIn))
  const spentShop = mean(runs.map((r) => r.spentShop))
  const spentRepair = mean(runs.map((r) => r.spentRepair))
  const spentUpgrade = mean(runs.map((r) => r.spentUpgrade))
  const spentMove = mean(runs.map((r) => r.spentMove))
  const full = runs.flatMap((r) => (r.fullLegendaryDay === null ? [] : [r.fullLegendaryDay]))
  const kitAtLevel: ScenarioResult['kitAtLevel'] = {}
  for (let l = 1; l <= PRESTIGE.MAX_LEVEL; l++) {
    const at = runs.flatMap((r) => (r.kitAtLevel.has(l) ? [r.kitAtLevel.get(l) as Record<Rarity | 'day', number>] : []))
    if (at.length * 2 < runs.length) continue
    kitAtLevel[l] = Object.fromEntries((['day', ...RARITIES] as const).map((key) => [key, Math.round(mean(at.map((x) => x[key])) * 10) / 10])) as Record<Rarity | 'day', number>
  }
  return {
    name: s.name,
    dayReached,
    checkpoints,
    goldIn: Math.round(goldIn),
    spentShop: Math.round(spentShop),
    spentRepair: Math.round(spentRepair),
    spentUpgrade: Math.round(spentUpgrade),
    spentMove: Math.round(spentMove),
    plusLost: Math.round(mean(runs.map((r) => r.plusLost)) * 10) / 10,
    sinkRatio: goldIn > 0 ? (spentShop + spentRepair + spentUpgrade + spentMove) / goldIn : 0,
    lateItemDropsPerDay: mean(runs.map((r) => r.lateItemDrops)) / Math.min(30, s.days),
    fullLegendaryDay: full.length * 2 >= runs.length ? Math.round(mean(full)) : null,
    kitAtLevel,
  }
}

// --- CLI ---------------------------------------------------------------------

function argNumber(flag: string, fallback: number): number {
  const index = process.argv.indexOf(flag)
  const value = index >= 0 ? Number(process.argv[index + 1]) : NaN
  return Number.isFinite(value) ? value : fallback
}

function k(value: number): string {
  return `${Math.round(value / 1000)}k`
}

function printResult(r: ScenarioResult): void {
  const levels = LEVEL_MARKS.map((mark) => r.dayReached[mark] ?? '-').join('/')
  const marks = r.checkpoints
    .map((c) => `d${c.day}: L${c.level} ${k(c.wallet)} leg ${c.legendary} epic ${c.epic}`)
    .join(' | ')
  const shop = r.goldIn > 0 ? Math.round((100 * r.spentShop) / r.goldIn) : 0
  const repair = r.goldIn > 0 ? Math.round((100 * r.spentRepair) / r.goldIn) : 0
  console.log(
    `${r.name.padEnd(26)} L10..50 day ${levels.padEnd(16)} ${marks}\n` +
      `${''.padEnd(26)} in ${k(r.goldIn)}  shop ${shop}%  repair ${repair}%  sink ${Math.round(r.sinkRatio * 100)}%` +
      `  drops/day late ${r.lateItemDropsPerDay.toFixed(2)}  full legendary day ${r.fullLegendaryDay ?? '-'}`,
  )
}

/** `--kit`: what heroes of three kinds wear at each level. The boss curve stands on it (lib/game/expected-gear.ts). */
function printKits(players: number, seed: number, days: number): void {
  for (const [name, fightsPerDay, winRate] of [['casual', 8, 0.6], ['regular', 14, 0.7], ['hardcore', BASELINE.fightsPerDay, 0.75]] as const) {
    const r = runScenario({ ...BASELINE, name, fightsPerDay, winRate, days }, { players, seed })
    console.log(`\n=== ${name}: ${fightsPerDay} fights/day, win rate ${winRate}, ${players} players, seed ${seed}\nlevel  day  common uncommon rare epic legendary`)
    for (const [level, kit] of Object.entries(r.kitAtLevel)) {
      if (Number(level) % 2 === 0 || Number(level) === 1) console.log(`${level.padStart(5)} ${String(kit.day).padStart(5)} ${RARITIES.map((x) => String(kit[x]).padStart(6)).join(' ')}`)
    }
  }
}

/** `--types`: a casual, a regular and a hardcore player at days 1, 7, 14, 30, 60 and 90. */
function printTypes(players: number, seed: number): void {
  console.log('| Player | Day | Level | Gold in the purse | Epics worn | Legendaries worn | Empty slots |\n|---|---|---|---|---|---|---|')
  for (const [name, fightsPerDay, winRate] of [['casual', 8, 0.6], ['regular', 14, 0.7], ['hardcore', BASELINE.fightsPerDay, 0.75]] as const) {
    const r = runScenario({ ...BASELINE, name, fightsPerDay, winRate, days: 90 }, { players, seed })
    for (const c of r.checkpoints) console.log(`| ${name}, ${fightsPerDay} fights a day, ${Math.round(winRate * 100)}% won | ${c.day} | ${c.level} | ${c.wallet} | ${c.epic} | ${c.legendary} | ${c.emptySlots} |`)
    console.log(`| ${name}: level 10/20/30/40/50 on day | ${LEVEL_MARKS.map((m) => r.dayReached[m] ?? 'not in 90').join(' / ')} | | gold in ${r.goldIn} | shop ${Math.round(100 * r.spentShop / r.goldIn)}% | repair ${Math.round(100 * r.spentRepair / r.goldIn)}% | all legendary on day ${r.fullLegendaryDay ?? 'not in 90'} |`)
  }
}

/** `--upgrades`: what the anvil takes when players use it, and what moving the upgrade changes. */
function printUpgrades(players: number, seed: number, days: number): void {
  console.log('| Player | Rules | Purse d30 | Purse d90 | Shop | Repair | Anvil | Moves | All sinks | Levels worn d30 / d90 | Levels lost |\n|---|---|---|---|---|---|---|---|---|---|---|')
  for (const [name, fightsPerDay, winRate] of [['casual', 8, 0.6], ['regular', 14, 0.7], ['hardcore', BASELINE.fightsPerDay, 0.75]] as const) {
    const base: Scenario = { ...BASELINE, fightsPerDay, winRate, days }
    for (const scenario of [
      { ...base, name: 'never upgrades' },
      { ...base, name: 'to +5, upgrade dies with the piece', upgradeTo: 5 },
      { ...base, name: 'to +5, upgrade moves', upgradeTo: 5, upgradeCarries: true },
      { ...base, name: 'to +8, upgrade moves', upgradeTo: 8, upgradeCarries: true },
      { ...base, name: 'to +10, upgrade moves', upgradeTo: 10, upgradeCarries: true },
    ] satisfies Scenario[]) {
      const r = runScenario(scenario, { players, seed })
      const share = (x: number): string => `${r.goldIn > 0 ? Math.round((100 * x) / r.goldIn) : 0}%`
      const at = (day: number): Checkpoint | undefined => r.checkpoints.find((c) => c.day === day)
      console.log(`| ${name} | ${scenario.name} | ${at(30)?.wallet ?? '-'} | ${at(90)?.wallet ?? '-'} | ${share(r.spentShop)} | ${share(r.spentRepair)} | ${share(r.spentUpgrade)} | ${share(r.spentMove)} | ${Math.round(r.sinkRatio * 100)}% | ${at(30)?.plus ?? '-'} / ${at(90)?.plus ?? '-'} | ${r.plusLost} |`)
    }
  }
}

function main(): void {
  const players = argNumber('--players', 200)
  const seed = argNumber('--seed', 20261218)
  const days = argNumber('--days', BASELINE.days)
  const winRate = argNumber('--wr', BASELINE.winRate)
  if (process.argv.includes('--kit')) return printKits(players, seed, days)
  if (process.argv.includes('--types')) return printTypes(players, seed)
  if (process.argv.includes('--upgrades')) return printUpgrades(players, seed, days)
  // The rules before 2026-12-18, kept as what-ifs: legendary gear at a third of
  // today's shop price, and repairs at epic x2 / legendary x3.
  const oldRepair: Record<Rarity, number> = { ...SIM_REPAIR_RARITY_MULTIPLIERS, epic: 2, legendary: 3 }

  for (const fightsPerDay of [argNumber('--fights', BASELINE.fightsPerDay), 8]) {
    const base: Scenario = { ...BASELINE, fightsPerDay, days, winRate }
    const scenarios: Scenario[] = [
      { ...base, name: 'live' },
      { ...base, name: 'old legendary price', legendaryPriceMult: 1 / 3 },
      { ...base, name: 'old repair multipliers', repairMult: oldRepair },
      { ...base, name: 'old price + old repair', legendaryPriceMult: 1 / 3, repairMult: oldRepair },
      { ...base, name: 'no legendary in shop', shopMaxRarity: 'epic' },
      { ...base, name: 'quadratic xp', xpCurve: 'quadratic' },
    ]
    console.log(`\n=== ${fightsPerDay} fights/day, win rate ${winRate}, ${players} players, ${days} days, seed ${seed}`)
    for (const scenario of scenarios) printResult(runScenario(scenario, { players, seed }))
  }
}

if (process.argv[1]?.endsWith('simulate-progression.ts')) main()
