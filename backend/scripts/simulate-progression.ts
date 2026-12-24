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
  XP_REWARDS,
  chaGoldBonus,
  levelScaledReward,
  streakGoldMultiplier,
  xpToNextLevel,
} from '../src/lib/game/balance'
import { CLASS_COMPAT } from '../src/lib/game/class-compat'
import { DAILY_BONUS_REWARD } from '../src/lib/game/daily-quests'
import { MILESTONES } from '../src/lib/game/milestones'

// --- Mirrors of values that live where a pure script cannot import them -----

/** item-balance.ts `REPAIR_GOLD_PER_POINT` (that module opens a DB client on import). */
export const SIM_REPAIR_GOLD_PER_POINT = 5
/** item-balance.ts `REPAIR_RARITY_MULTIPLIERS`. */
export const SIM_REPAIR_RARITY_MULTIPLIERS: Record<Rarity, number> = {
  common: 1.0, uncommon: 1.2, rare: 1.5, epic: 1.5, legendary: 2.0,
}
/** loot.ts `GEAR_AWARE_ALPHA`: a drop must reach this share of the worn item's power. */
const GEAR_AWARE_ALPHA = 0.9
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
}

export interface Checkpoint {
  day: number
  level: number
  wallet: number
  legendary: number
  epic: number
  emptySlots: number
}

export interface ScenarioResult {
  name: string
  /** Mean day a level was reached; null when fewer than half the players got there. */
  dayReached: Record<number, number | null>
  checkpoints: Checkpoint[]
  goldIn: number
  spentShop: number
  spentRepair: number
  sinkRatio: number
  /** Items (not empty rolls) dropped per day over the last 30 days. */
  lateItemDropsPerDay: number
  /** Mean day all 12 slots held a legendary; null when fewer than half got there. */
  fullLegendaryDay: number | null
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
}

const LEVEL_MARKS = [10, 20, 30, 40, 50] as const
const DAY_MARKS = [7, 30, 90] as const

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

function power(item: CatalogItem): number {
  let sum = 0
  for (const [stat, value] of Object.entries(item.stats)) {
    sum += (POWER_STAT_WEIGHTS[stat] ?? 0) * value
  }
  return sum * POWER_RARITY_MULT[item.rarity]
}

function canWear(characterClass: string, restriction: string | null): boolean {
  if (!restriction) return true
  const compat = (CLASS_COMPAT as Record<string, readonly string[]>)[characterClass] ?? [characterClass]
  return compat.includes(restriction)
}

function xpNeeded(level: number, curve: Scenario['xpCurve']): number {
  return curve === 'live' ? xpToNextLevel(level) : 480 + 15 * level * level
}

/** loot.ts `rollRarityWith`, without the pity bump. */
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

/** loot.ts `pickRelevantCatalogItem`: same pools, same gear-aware filter, same fallback ladder. */
function pickDrop(
  catalog: CatalogItem[],
  rarity: Rarity,
  type: string,
  level: number,
  characterClass: string,
  worn: Map<string, Worn>,
  rng: () => number,
): CatalogItem | null {
  const tryPool = (r: Rarity, t: string | null): CatalogItem | null => {
    const passing = catalog.filter((c) => {
      if (c.rarity !== r || (t !== null && c.type !== t)) return false
      if (c.level > level + 2 || (c.drop ?? 0) <= 0 || !canWear(characterClass, c.cls)) return false
      const equipped = worn.get(c.type)
      const equippedPower = equipped ? power(equipped.item) : 0
      return equippedPower <= 0 || power(c) >= GEAR_AWARE_ALPHA * equippedPower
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
  lateItemDrops: number
  fullLegendaryDay: number | null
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
  const run: PlayerRun = {
    dayReached: new Map(), checkpoints: new Map(), goldIn: STARTING_GOLD,
    spentShop: 0, spentRepair: 0, lateItemDrops: 0, fullLegendaryDay: null,
  }

  const equip = (item: CatalogItem): void => {
    const old = worn.get(item.type)
    if (old) {
      gold += old.item.sell
      run.goldIn += old.item.sell
    }
    worn.set(item.type, { item, durability: MAX_DURABILITY })
    owned.add(item.id)
  }

  // Starter kit: a common weapon and chest piece (ECONOMY_RULES R15).
  for (const type of ['weapon', 'chest']) {
    const starter = catalog.find((c) => c.type === type && c.rarity === 'common' && canWear(s.characterClass, c.cls))
    if (starter) worn.set(type, { item: starter, durability: MAX_DURABILITY })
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
        const item = pickDrop(catalog, rollRarity(level, rng), type, level, s.characterClass, worn, rng)
        if (item) {
          if (day > s.days - 30) run.lateItemDrops++
          const current = worn.get(item.type)
          if (!current || power(item) > power(current.item)) {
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
    const byPower = [...worn.values()].sort((a, b) => power(b.item) - power(a.item))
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
        const current = worn.get(c.type)
        const currentPower = current ? power(current.item) : 0
        const gain = power(c) - currentPower
        if (gain <= currentPower * 0.05) continue
        const score = gain / price
        if (!best || score > best.score) best = { item: c, price, score }
      }
      if (!best) break
      gold -= best.price
      run.spentShop += best.price
      equip(best.item)
    }

    const rarities = [...worn.values()].map((slot) => slot.item.rarity)
    const legendary = rarities.filter((r) => r === 'legendary').length
    if (run.fullLegendaryDay === null && legendary === types.length) run.fullLegendaryDay = day
    if ((DAY_MARKS as readonly number[]).includes(day)) {
      run.checkpoints.set(day, {
        day, level, wallet: gold, legendary,
        epic: rarities.filter((r) => r === 'epic').length,
        emptySlots: types.length - worn.size,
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
    })
  }
  const goldIn = mean(runs.map((r) => r.goldIn))
  const spentShop = mean(runs.map((r) => r.spentShop))
  const spentRepair = mean(runs.map((r) => r.spentRepair))
  const full = runs.flatMap((r) => (r.fullLegendaryDay === null ? [] : [r.fullLegendaryDay]))
  return {
    name: s.name,
    dayReached,
    checkpoints,
    goldIn: Math.round(goldIn),
    spentShop: Math.round(spentShop),
    spentRepair: Math.round(spentRepair),
    sinkRatio: goldIn > 0 ? (spentShop + spentRepair) / goldIn : 0,
    lateItemDropsPerDay: mean(runs.map((r) => r.lateItemDrops)) / Math.min(30, s.days),
    fullLegendaryDay: full.length * 2 >= runs.length ? Math.round(mean(full)) : null,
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

function main(): void {
  const players = argNumber('--players', 200)
  const seed = argNumber('--seed', 20261218)
  const days = argNumber('--days', BASELINE.days)
  const winRate = argNumber('--wr', BASELINE.winRate)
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
