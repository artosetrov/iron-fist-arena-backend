/* eslint-disable @typescript-eslint/no-explicit-any */
// The arena's 150 bots as heroes of their level: worn gear, stat points, talents
// and runes by the rules a player has, and how a typical player fares against
// them on the server's dice engine. The plan is scripts/arena_bots/plan.json;
// docs/06_game_systems/ARENA_BOTS.md. Tests that use it mock prisma and the config.
import { readFileSync } from 'node:fs'
import { join } from 'node:path'
import { diceHitProfile } from '@/lib/game/combat'
import { aggregatePassiveBonuses, getRankCosts } from '@/lib/game/passives'
import { createDiceState, rollRound, resolveRound, aiDecide, applyAction, validateAction, previewStrike } from '@/lib/game/dice'
import { RUNES, socketsForLevel } from '@/lib/game/runes'
import { weaponTrait } from '@/lib/game/weapon-traits'
import { gearPowerFor } from '@/lib/game/gear-effects'
import { setPowerFor } from '@/lib/game/brood-sets'
import { baseStatsFor, STAT_KEYS } from '@/lib/game/creation-stats'
import { TWO_HANDED_CATALOG_IDS } from '@/lib/game/item-constants'
import { canClassWear } from '@/lib/game/class-compat'
import { calculateFullStats, type StatBlock } from '@/lib/game/build-stats'
import { calculateEffectiveItemPower, sumCoreEquipmentStats } from '@/lib/game/item-stats'
import { build, by, PATH } from './talent-sim'

export const PLAN_FILE = join(__dirname, '../../../scripts/arena_bots/plan.json')
export type Gear = Record<string, [string, number]>
export interface Bot {
  was: string; name: string; gender: string; level: number; origin: any; class: string; skin: string
  hall: string | null; frame: string | null; nest: string | null; gear: Gear
  stats: StatBlock; talents: Record<string, number>; runes: { atk: (string | null)[]; grd: (string | null)[] }
  max_hp: number; armor: number; magic_resist: number; gear_score: number
  /** What a typical player of his level wins against him, by calculation. */
  win: number
  /** Among the three of his level: 0 the easy one, 2 the hard one. */
  place: number
}
interface Item { id: string; type: string; rarity: string; level: number; cls: string | null; stats: Record<string, number> }
const read = (p: string) => JSON.parse(readFileSync(join(__dirname, p), 'utf8'))
const shop: Item[] = read('../../scripts/data/item-catalog.snapshot.json').items
export const ITEMS: Record<string, Item> = Object.fromEntries([...shop, ...read('../../../scripts/arena_bots/items.json')].map((i: Item) => [i.id, i]))
export const plan = (): Bot[] => JSON.parse(readFileSync(PLAN_FILE, 'utf8'))

const rngOf = (seed: number) => { let a = seed >>> 0; return () => { a = (a + 0x6d2b79f5) | 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296 } }
export const hash = (s: string) => { let h = 2166136261; for (let i = 0; i < s.length; i++) { h ^= s.charCodeAt(i); h = Math.imul(h, 16777619) } return h >>> 0 }
const CLASSES = ['warrior', 'tank', 'rogue', 'mage']
const MAIN: any = { warrior: 'str', tank: 'str', rogue: 'agi', mage: 'int' }

/** Where /inventory/equip puts a thing: an accessory goes to the off hand, a necklace shares the amulet's place. */
const SLOT_TYPES: Record<string, string[]> = {
  weapon: ['weapon'], helmet: ['helmet'], chest: ['chest'], gloves: ['gloves'], legs: ['legs'], boots: ['boots'], belt: ['belt'],
  relic: ['relic', 'accessory'], amulet: ['amulet', 'necklace'], ring: ['ring'], ring2: ['ring'],
}
/** What no player could be wearing; empty for a legal kit. */
export function kitFaults(cls: string, level: number, gear: Gear): string[] {
  const out: string[] = []
  for (const [slot, [id]] of Object.entries(gear)) {
    const it = ITEMS[id]
    if (!it) { out.push(`${id}: not in the catalog`); continue }
    if (!SLOT_TYPES[slot]?.includes(it.type)) out.push(`${id} in ${slot}`)
    if (it.level > level) out.push(`${id} is level ${it.level}`)
    if (!canClassWear(cls, it.cls)) out.push(`${id} is for ${it.cls}`)
  }
  if (!gear.weapon) out.push('no weapon')
  else if (TWO_HANDED_CATALOG_IDS.has(gear.weapon[0]) && gear.relic) out.push('both hands taken and an off hand')
  return out
}

export const worth = (cls: string, [id, up]: [string, number]) => {
  const s = sumCoreEquipmentStats(ITEMS[id].stats, null, up, 1)
  return s[MAIN[cls] as keyof typeof s] * 1.9 + s.vit + s.end + (s.luk + s.agi) * 0.4
}

/**
 * The stat points of a level (or a share of them), on top of what class and origin
 * give. Below 0 the hero is weaker than a new one by that share: only for the bots
 * of the first levels, whom a newcomer in two rags has to beat.
 */
export function spend(cls: string, origin: any, level: number, share: number, mix: [number, number]): StatBlock {
  const s: any = baseStatsFor(cls as any, origin), P = Math.round(3 * (level - 1) * Math.max(0, share))
  if (share < 0) for (const k of STAT_KEYS) s[k] = Math.max(1, Math.round(s[k] * (1 + share)))
  const a = Math.round(P * mix[0]), v = Math.round(P * mix[1])
  s[MAIN[cls]] += a; s.vit += v; s.end += P - a - v
  return s
}

const memo = new Map<string, Promise<Record<string, number>>>()
const rarityAt = (L: number) => (L < 10 ? 'uncommon' : L < 15 ? 'rare' : L < 35 ? 'epic' : 'legendary')
export function talentsFor(cls: string, level: number, sp: number, path: number): Promise<Record<string, number>> {
  const key = `${cls}_${level}_${sp}_${path % 3}`
  if (!memo.has(key)) memo.set(key, build(cls, Object.values<string[]>(PATH[cls])[path % 3], sp, level, rarityAt(level)))
  return memo.get(key)!
}
export const talentCost = (b: Record<string, number>) =>
  Object.entries(b).reduce((s, [k, r]) => s + getRankCosts(by[k].cost).slice(0, r).reduce((x, y) => x + y, 0), 0)

/** The runes his talents grant, in the sockets his level opens. */
export function runesFor(cls: string, level: number, talents: Record<string, number>): Bot['runes'] {
  const out: any = { atk: Array(6).fill(null), grd: Array(6).fill(null) }, sock: any = socketsForLevel(level), rank: any = { great: 0, path: 1, lesser: 2 }
  for (const d of ['atk', 'grd']) {
    RUNES.filter((r) => r.class === cls && r.die === d && talents[r.nodeKey]).sort((x, y) => rank[x.tier] - rank[y.tier])
      .slice(0, sock[d]).forEach((r, i) => { out[d][[0, 2, 4, 1, 3, 5][i]] = r.key })
  }
  return out
}

export interface Kit { cls: string; level: number; stats: StatBlock; gear: Gear; talents: Record<string, number>; runes: Bot['runes'] }
/** A fighter as the server loads him: attributes with gear, stored HP and armor, traits, effects, set. */
export async function fighter(k: Kit): Promise<any> {
  const passive = aggregatePassiveBonuses(Object.entries(k.talents).map(([key, r]) => ({ bonusType: by[key].bt, bonusStat: by[key].bs, bonusValue: by[key].v * r })))
  const worn = Object.values(k.gear), sum: any = Object.fromEntries(STAT_KEYS.map((s) => [s, 0]))
  let score = 0
  for (const [id, up] of worn) {
    for (const [s, v] of Object.entries(sumCoreEquipmentStats(ITEMS[id].stats, null, up, 1))) sum[s] += v
    score += calculateEffectiveItemPower(ITEMS[id].stats, null, up, 1)
  }
  const full = await calculateFullStats(k.stats, sum, passive, 0)
  const items = worn.map(([id]) => ITEMS[id])
  return {
    id: 'x', name: 'x', class: k.cls, level: k.level, ...full.totalStats, maxHp: full.maxHp, armor: full.armor, magicResist: full.magicResist,
    passiveBonuses: passive, combatStance: { attack: 'chest', defense: 'chest' }, gearScore: score, runes: k.runes,
    trait: weaponTrait(items.find((i) => i.type === 'weapon')?.id), gear: gearPowerFor(items.map((i) => ({ itemType: i.type, rarity: i.rarity }))), set: setPowerFor(items.map((i) => i.id)),
  }
}

// --- the typical player --------------------------------------------------------

/** How much of his gear is of each rarity: fits the two grown heroes of production (L13, score 153; L21, score 278). */
const between = (L: number, a: number, x: number, b: number, y: number) => (L <= a ? x : L >= b ? y : x + ((y - x) * (L - a)) / (b - a))
export function typicalGear(cls: string, level: number, seed: number): Gear {
  const r = rngOf(hash(`${cls}${level}_${seed}`)), out: Gear = {}
  const slots = level < 2 ? ['weapon', 'chest'] : level < 3 ? ['weapon', 'chest', 'legs']
    : level < 5 ? ['weapon', 'chest', 'legs', 'gloves', 'boots', 'belt', 'ring'] : Object.keys(SLOT_TYPES)
  const legendary = level < 30 ? 0 : between(level, 30, 0.05, 50, 0.5), epic = level < 10 ? 0 : between(level, 10, 0.1, 25, 0.85), rare = level < 6 ? 0 : between(level, 6, 0.3, 10, 1)
  const up = Math.max(0, Math.floor((level - 5) / 10))
  for (const slot of slots) {
    if (slot === 'relic' && TWO_HANDED_CATALOG_IDS.has(out.weapon[0])) continue
    const cap = r() < legendary ? 4 : r() < epic ? 3 : r() < rare ? 2 : level < 3 ? 0 : level < 5 && r() < 0.6 ? 0 : 1
    const RANK: any = { common: 0, uncommon: 1, rare: 2, epic: 3, legendary: 4 }
    const pool = shop.filter((i) => SLOT_TYPES[slot].includes(i.type) && i.level <= level && RANK[i.rarity] <= cap && canClassWear(cls, i.cls) && out.ring?.[0] !== i.id)
      .sort((a, b) => worth(cls, [b.id, 0]) - worth(cls, [a.id, 0]))
    if (pool.length) out[slot] = [pool[Math.min(pool.length - 1, r() < 0.7 ? 0 : 1)].id, up]
  }
  return out
}
/** Two heroes of every class, all their points spent, each on another talent path. */
export async function typicalHeroes(level: number, perClass = 3): Promise<any[]> {
  const out: any[] = []
  for (const cls of CLASSES) for (let i = 0; i < perClass; i++) {
    const talents = await talentsFor(cls, level, level - 1, i)
    out.push(await fighter({ cls, level, stats: spend(cls, 'human', level, 1, [0.5, 0.4]), gear: typicalGear(cls, level, i), talents, runes: runesFor(cls, level, talents) }))
  }
  return out
}

// --- the fight -----------------------------------------------------------------

export type Play = 'auto' | 'hand'
/** Win % of `me` as the one who called the fight. `auto` is the app's AUTO (runAuto), `hand` spends Focus as well as the bot does. */
export async function winRate(me: any, foe: any, play: Play, n: number, seed = 0): Promise<number> {
  const [a, b] = [await diceHitProfile(me, foe), await diceHitProfile(foe, me)]
  const side = (h: any, p: any) => ({ id: h.id, name: h.id, maxHp: h.maxHp, hit: p.hit, lifesteal: p.lifesteal, agi: h.agi, trait: h.trait, gear: h.gear, set: h.set, ...h.runes })
  let won = 0
  for (let i = 0; i < n; i++) {
    const r = rngOf(i * 7919 + 13 + seed * 104729), s = createDiceState(side(me, a), side(foe, b))
    rollRound(s, r)
    for (let g = 0; !s.finished && g < 60; g++) {
      const can = s.p.focus >= s.cfg.REROLL_COST
      const act: any = play === 'hand' ? aiDecide(s, 'p')
        : can && !s.p.frozen && previewStrike(s, 'p').out === 'blocked' ? { type: 'reroll', die: 'a' }
        : can && previewStrike(s, 'o').out === 'crit' ? { type: 'reroll', die: 'd' } : null
      if (act && !validateAction(s, 'p', act)) applyAction(s, 'p', act, r)
      resolveRound(s, r, r)
    }
    if (s.winner === 'p') won++
  }
  return (100 * won) / n
}
/** A typical player's win % against this fighter: every class, half the fights on AUTO. */
export async function oddsAgainst(foe: any, heroes: any[], n: number): Promise<number> {
  let sum = 0
  for (const [i, h] of heroes.entries()) sum += (await winRate(h, foe, 'auto', n, i)) + (await winRate(h, foe, 'hand', n, i + 50))
  return sum / heroes.length / 2
}

// --- the plan ------------------------------------------------------------------

/**
 * What a typical player should win against the bot, by level and by his place
 * among the three of his level (0 the weakest, 2 the strongest: by rating).
 */
export function target(level: number, place: number): number {
  const mid = level < 3 ? 85 : level < 5 ? 80 : between(level, 5, 75, 12, 63)
  const step = level < 5 ? 0 : between(level, 5, 6, 12, 12)
  return mid + step * (1 - place)
}
