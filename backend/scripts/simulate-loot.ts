// =============================================================================
// simulate-loot.ts — what a drop turns into for a hero in the gear of his level
//
//   npx tsx scripts/simulate-loot.ts                 the table, before and now
//   npx tsx scripts/simulate-loot.ts --drops 50000 --seed 7
//
// The picker of loot.ts on the catalog snapshot: the rarity roll, the pity
// streak, the level window, the slot and class filters (the real functions of
// loot-fit.ts), the fallback ladder, the shard. "before" is the picker until
// 2026-12-29: no level floor, worn gear weighed by its kind, any class's stats
// counted in full, the pity lift up to legendary.
//
// The hero wears the kit of his level (tests/helpers/talent-sim.ts, expectedKit):
// by slot, the best piece for his class of the rarity that level wears.
// =============================================================================

import { readFileSync } from 'node:fs'
import { join } from 'node:path'
import { RARITY_DISTRIBUTION } from '../src/lib/game/balance'
import { CLASS_COMPAT } from '../src/lib/game/class-compat'
import { ITEM_TYPE_TO_SLOTS } from '../src/lib/game/equip-slots'
import {
  GEAR_AWARE_ALPHA, classStats, fitsWorn, lootLevelWindow, pityRarity, rivalPower, type LootRarity,
} from '../src/lib/game/loot-fit'

interface CatalogItem { id: string; type: string; rarity: LootRarity; level: number; cls: string | null; sell: number; drop: number | null; stats: Record<string, number> }
const catalog: CatalogItem[] = JSON.parse(readFileSync(join(__dirname, 'data/item-catalog.snapshot.json'), 'utf8')).items

const RARITIES: LootRarity[] = ['common', 'uncommon', 'rare', 'epic', 'legendary']
const TYPES = ['weapon', 'helmet', 'chest', 'gloves', 'legs', 'boots', 'accessory', 'amulet', 'belt', 'relic', 'necklace', 'ring']
const SLOTS = ['weapon', 'helmet', 'chest', 'gloves', 'legs', 'boots', 'amulet', 'belt', 'relic', 'ring', 'ring2']
/** Production item power (`game_config` item_balance.*). */
const STAT_WEIGHTS: Record<string, number> = { str: 1, agi: 1, int: 1, vit: 0.8, end: 0.7, wis: 0.7, luk: 0.5, cha: 0.3 }
const RARITY_MULT: Record<LootRarity, number> = { common: 1, uncommon: 1.3, rare: 1.6, epic: 2, legendary: 2.5 }
const LEVEL_RARITY_BONUS = 0.2
const BONUS_SHARE = { rare: 0.4, epic: 0.35, legendary: 0.25 }

const power = (stats: Record<string, number>, rarity: LootRarity) =>
  Object.entries(stats).reduce((sum, [stat, value]) => sum + (STAT_WEIGHTS[stat] ?? 0.5) * value, 0) * RARITY_MULT[rarity]
const wears = (cls: string, restriction: string | null) =>
  !restriction || ((CLASS_COMPAT as Record<string, readonly string[]>)[cls] ?? [cls]).includes(restriction)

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

/** The share of epic and legendary slots a level wears (talent-sim.ts, expectedKit). */
export const kitShares = (level: number) => {
  const legendary = Math.max(0, Math.min(0.5, (level - 29) * 0.0233))
  const epic = level >= 26 ? 1 : Math.max(0, Math.min(0.92, (level - 7) / 10))
  return { epic: Math.min(epic, 1 - legendary), legendary }
}

/** What the hero wears, by slot. */
export function kitOf(cls: string, level: number, rng: () => number): Record<string, CatalogItem> {
  const { epic, legendary } = kitShares(level)
  const order = SLOTS.map((slot) => [rng(), slot] as const).sort((a, b) => a[0] - b[0]).map((x) => x[1])
  const worn: Record<string, CatalogItem> = {}
  order.forEach((slot, i) => {
    const cap: LootRarity = i < Math.round(legendary * SLOTS.length) ? 'legendary' : i < Math.round((legendary + epic) * SLOTS.length) ? 'epic' : level >= 6 ? 'rare' : 'uncommon'
    const kinds = TYPES.filter((type) => (ITEM_TYPE_TO_SLOTS as Record<string, string[]>)[type]?.[0] === slot || (type === 'ring' && slot === 'ring2'))
    const best = catalog
      .filter((c) => kinds.includes(c.type) && c.level <= level && RARITIES.indexOf(c.rarity) <= RARITIES.indexOf(cap) && wears(cls, c.cls) && !Object.values(worn).includes(c))
      .sort((a, b) => power(classStats(b.stats, cls), b.rarity) - power(classStats(a.stats, cls), a.rarity))[0]
    if (best) worn[slot] = best
  })
  return worn
}

export type Rules = 'before' | 'now'
export type Drop = { item: CatalogItem; verdict: 'better' | 'fills' | 'same' } | { shard: LootRarity }

/** One drop. `streak`: empty drops in a row before it (the pity of loot.ts). */
export function rollDrop(cls: string, level: number, source: number, worn: Record<string, CatalogItem>, rules: Rules, streak: number, rng: () => number): Drop {
  const bonus = Math.max(0, (level - 1) * LEVEL_RARITY_BONUS)
  const weights: Record<LootRarity, number> = {
    common: Math.max(RARITY_DISTRIBUTION.common - bonus, 10), uncommon: RARITY_DISTRIBUTION.uncommon,
    rare: RARITY_DISTRIBUTION.rare + bonus * BONUS_SHARE.rare, epic: RARITY_DISTRIBUTION.epic + bonus * BONUS_SHARE.epic,
    legendary: RARITY_DISTRIBUTION.legendary + bonus * BONUS_SHARE.legendary,
  }
  let roll = rng() * RARITIES.reduce((sum, r) => sum + weights[r], 0), rolled: LootRarity = 'common'
  for (const r of RARITIES) { roll -= weights[r]; if (roll <= 0) { rolled = r; break } }
  const bump = streak >= 10 ? 2 : streak >= 5 ? 1 : 0
  const rarity = rules === 'now' ? pityRarity(rolled, bump) : RARITIES[Math.min(4, RARITIES.indexOf(rolled) + bump)]
  const type = TYPES[Math.floor(rng() * TYPES.length)]
  const window = rules === 'now' ? lootLevelWindow(level, source) : { min: 0, max: level + 2 }

  const felt = (c: CatalogItem) => power(rules === 'now' ? classStats(c.stats, cls) : c.stats, c.rarity)
  const bySlot = Object.fromEntries(Object.entries(worn).map(([slot, c]) => [slot, felt(c)]))
  const rival = (c: CatalogItem): number => {
    if (rules === 'now') return rivalPower(bySlot, c.type)
    const same = Object.values(worn).filter((w) => w.type === c.type)
    return same.length ? Math.max(...same.map(felt)) : 0
  }
  const fits = (c: CatalogItem) => rules === 'now' ? fitsWorn(felt(c), rival(c)) : rival(c) <= 0 || felt(c) >= GEAR_AWARE_ALPHA * rival(c)
  const tryPool = (r: LootRarity, t: string | null): CatalogItem | null => {
    const passing = catalog.filter((c) => c.rarity === r && (t === null || c.type === t) && c.level >= window.min && c.level <= window.max && (c.drop ?? 0) > 0 && wears(cls, c.cls) && fits(c))
    if (!passing.length) return null
    let x = rng() * passing.reduce((sum, c) => sum + (c.drop ?? 1), 0)
    for (const c of passing) { x -= c.drop ?? 1; if (x <= 0) return c }
    return passing[passing.length - 1]
  }
  const at = RARITIES.indexOf(rarity)
  let found = tryPool(rarity, type) ?? tryPool(rarity, null)
  for (let i = at - 1; i >= 0 && !found; i--) found = tryPool(RARITIES[i], type)
  for (let i = at - 1; i >= 0 && !found; i--) found = tryPool(RARITIES[i], null)
  if (!found) return { shard: rolled }

  // Judged as the hero would: for his class, against the slot it takes.
  const mine = (c: CatalogItem) => power(classStats(c.stats, cls), c.rarity)
  const slots = found.type === 'weapon' ? ['weapon'] : (ITEM_TYPE_TO_SLOTS as Record<string, string[]>)[found.type] ?? [found.type]
  const there = slots.map((slot) => worn[slot])
  const verdict = there.some((w) => !w) ? 'fills' : mine(found) > Math.min(...there.map((w) => mine(w))) * 1.001 ? 'better' : 'same'
  return { item: found, verdict }
}

export interface LootTable {
  drops: number
  /** Shares of all drops, 0…1. */
  shard: number; better: number; fills: number; same: number
  byRarity: Record<LootRarity, number>
  /** Items more than six levels under the lower of hero and boss. */
  farBelow: number
  /** Mean sale of a drop, gold (a shard sells for nothing). */
  sale: number
}

/** A long run of drops for one hero, the pity streak carried along. */
export function lootTable(cls: string, level: number, source: number, rules: Rules, drops = 20000, seed = 7): LootTable {
  const rng = mulberry32(seed * 7919 + level * 977 + source * 31 + (rules === 'now' ? 1 : 0))
  const kits = Array.from({ length: 12 }, (_, i) => kitOf(cls, level, mulberry32(seed * 131 + i + 1)))
  const out: LootTable = { drops, shard: 0, better: 0, fills: 0, same: 0, byRarity: { common: 0, uncommon: 0, rare: 0, epic: 0, legendary: 0 }, farBelow: 0, sale: 0 }
  let streak = 0
  for (let i = 0; i < drops; i++) {
    const d = rollDrop(cls, level, source, kits[i % kits.length], rules, streak, rng)
    if ('shard' in d) { out.shard++; streak = Math.min(15, streak + 1); continue }
    streak = 0
    out[d.verdict]++
    out.byRarity[d.item.rarity]++
    out.sale += d.item.sell
    if (d.item.level < Math.min(level, source) - 6) out.farBelow++
  }
  for (const key of ['shard', 'better', 'fills', 'same', 'farBelow', 'sale'] as const) out[key] /= drops
  for (const r of RARITIES) out.byRarity[r] /= drops
  return out
}

function main(): void {
  const arg = (flag: string, fallback: number) => { const i = process.argv.indexOf(flag); const v = i >= 0 ? Number(process.argv[i + 1]) : NaN; return Number.isFinite(v) ? v : fallback }
  const drops = arg('--drops', 20000), seed = arg('--seed', 7)
  const pct = (x: number) => `${(100 * x).toFixed(1)}%`
  console.log(`${drops} drops a cell, seed ${seed}. A hero in the kit of his level; "boss" is the level of what he beat.\n`)
  console.log('| Hero | Boss | Rules | A piece of gear | of them better for him | far under his level | Shard | Epic | Legendary | Mean sale |')
  console.log('|---|---|---|---|---|---|---|---|---|---|')
  for (const cls of ['warrior', 'mage', 'rogue', 'tank']) {
    for (const [level, source] of [[10, 10], [14, 14], [14, 20], [20, 20], [24, 24], [30, 30], [40, 40], [50, 50], [30, 20]]) {
      for (const rules of ['before', 'now'] as const) {
        const t = lootTable(cls, level, source, rules, drops, seed)
        console.log(`| ${cls} ${level} | ${source} | ${rules} | ${pct(1 - t.shard)} | ${pct(t.better)} | ${pct(t.farBelow)} | ${pct(t.shard)} | ${pct(t.byRarity.epic)} | ${pct(t.byRarity.legendary)} | ${t.sale.toFixed(0)} |`)
      }
    }
  }
}

if (process.argv[1]?.endsWith('simulate-loot.ts')) main()
