// =============================================================================
// simulate-dungeon-loot.ts — is walking a cleared dungeon again a gold farm?
//
//   npx tsx scripts/simulate-dungeon-loot.ts            the tables, markdown
//
// Everything comes from the game's own constants and the catalog snapshot. The
// hero wins every fight, sells every item and has nothing worn that makes the
// loot filter turn drops into shards: the most a lap can pay, not the average.
// =============================================================================

import { readFileSync } from 'node:fs'
import { join } from 'node:path'
import {
  DROP_CHANCES, DUNGEON_LAPS, GOLD_REWARDS, RARITY_DISTRIBUTION, STAMINA, levelScaledReward, upgradeCost,
} from '../src/lib/game/balance'
import { FALLEN_ITEMS, FALLEN_LOOT } from '../src/lib/game/fallen-hundred'
import { bossPay } from '../src/lib/game/dungeon-pay'
import { BOSS_CURVE } from './generate-boss-curve-migration'

type Row = { id: string; rarity: string; level: number; cls: string | null; sell: number; drop: number }
const snapshot: Row[] = JSON.parse(readFileSync(join(__dirname, 'data/item-catalog.snapshot.json'), 'utf8')).items
const sellOf = new Map<string, number>([
  ...snapshot.map((i) => [i.id, i.sell] as const),
  ...FALLEN_ITEMS.map((i) => [i.catalogId, i.sellPrice] as const),
])

const FLOORS = Array.from({ length: 10 }, (_, i) => i + 1)
/** Boss levels of the three dungeons that live in the code (lib/game/dungeon.ts; that module opens a DB client on import). */
const CODE_LEVELS: Record<string, number[]> = {
  training_camp: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10],
  desecrated_catacombs: [10, 11, 12, 13, 14, 15, 16, 17, 18, 20],
  volcanic_forge: [20, 21, 22, 23, 24, 25, 26, 27, 28, 30],
}
export const bossLevel = (dungeon: string, f: number): number =>
  CODE_LEVELS[dungeon]?.[f - 1] ?? BOSS_CURVE.find((r) => r.slug === dungeon && r.floor === f)?.level ?? 1
/** What the boss on a floor pays before laps and bonuses (lib/game/dungeon-pay.ts). */
const floorGold = (dungeon: string, f: number) => bossPay({ level: bossLevel(dungeon, f), floor: f }).gold
const SLOTS = 13
const WEAR = 2 // average durability lost by each worn piece in a fight
const repairPerFight = (mult: number) => SLOTS * WEAR * 5 * mult

/** Average sale of one random drop: the rarity roll of loot.ts over its level pool. */
function randomSale(level: number, cls = 'warrior'): number {
  const bonus = (level - 1) * 0.2
  const w: Record<string, number> = {
    common: Math.max(RARITY_DISTRIBUTION.common - bonus, 10), uncommon: RARITY_DISTRIBUTION.uncommon,
    rare: RARITY_DISTRIBUTION.rare + bonus * 0.4, epic: RARITY_DISTRIBUTION.epic + bonus * 0.35,
    legendary: RARITY_DISTRIBUTION.legendary + bonus * 0.25,
  }
  const total = Object.values(w).reduce((a, b) => a + b, 0)
  const near: Record<string, string[]> = { warrior: ['warrior', 'tank'], tank: ['warrior', 'tank'], rogue: ['rogue'], mage: ['mage'] }
  let sum = 0
  for (const [rarity, weight] of Object.entries(w)) {
    const pool = snapshot.filter((i) => i.rarity === rarity && i.drop > 0 && i.level <= level + 2 && (!i.cls || near[cls].includes(i.cls)))
    const d = pool.reduce((a, i) => a + i.drop, 0)
    if (d > 0) sum += (weight / total) * pool.reduce((a, i) => a + (i.sell * i.drop) / d, 0)
  }
  return sum
}

export interface Lap { gold: number; chests: number; named: number; finds: number; total: number; named_all: number }

/** One repeated lap: `sale` is the share of the price a second copy of a named item brings. */
export function repeatLap(dungeon: string, level: number, sale = 1, pityMean = 1.35): Lap {
  const win = levelScaledReward(GOLD_REWARDS.PVP_WIN_BASE, level)
  const gold = FLOORS.reduce((s, f) => s + floorGold(dungeon, f) * DUNGEON_LAPS.REPEAT_GOLD, 0)
  const drop = randomSale(level)
  const chests = FLOORS.reduce((s, f) => {
    const c = f === 10 ? DROP_CHANCES.boss : DROP_CHANCES.dungeon_normal
    return s + c * drop + (1 - c) * floorGold(dungeon, f) * DUNGEON_LAPS.CHEST_GOLD
  }, 0)
  // Pity lifts the average chance while the hero still hunts the piece.
  const named_all = (FALLEN_LOOT[dungeon] ?? []).reduce((s, d) => s + (d.chance / 100) * (sellOf.get(d.catalogId) ?? 0), 0) * pityMean
  const named = named_all * sale
  const finds = win * DUNGEON_LAPS.REPEAT_GOLD * (5 * DUNGEON_LAPS.FIND_COINS + 3 * DUNGEON_LAPS.FIND_PURSE)
  return { gold, chests, named, named_all, finds, total: gold + chests + named + finds }
}

/** What selling an item at +n brings over selling it at +0, after paying for the upgrades. */
export function upgradeFlip(base: number, n: number, rule: 'old' | 'new'): number {
  let spent = 0
  for (let i = 1; i <= n; i++) spent += upgradeCost(i)
  const bonus = rule === 'old' ? base * 0.1 * n : Math.min(base * 0.1 * n, spent * 0.5)
  return Math.round(bonus - spent)
}

const LEVEL: Record<string, number> = {
  training_camp: 10, desecrated_catacombs: 20, volcanic_forge: 30, fungal_grotto: 34, scorched_mines: 39,
  frozen_abyss: 44, clockwork_citadel: 46, realm_of_light: 49, shadow_realm: 50, infernal_throne: 50,
}

if (require.main === module) {
  const r = Math.round
  console.log('## A repeated lap at the dungeon\'s own level\n')
  console.log('| Dungeon | L | Boss gold | Chests | Named (sold) | Finds | Lap | Per stamina, entry only | Per stamina, now | Arena per stamina | Wake price |')
  console.log('|---|---|---|---|---|---|---|---|---|---|---|')
  for (const [id, level] of Object.entries(LEVEL)) {
    const lap = repeatLap(id, level)
    const win = levelScaledReward(GOLD_REWARDS.PVP_WIN_BASE, level), loss = levelScaledReward(GOLD_REWARDS.PVP_LOSS_BASE, level)
    console.log(`| ${id} | ${level} | ${r(lap.gold)} | ${r(lap.chests)} | ${r(lap.named)} | ${r(lap.finds)} | ${r(lap.total)} | ${r(lap.total / STAMINA.DUNGEON_NORMAL)} | ${r(lap.total / (STAMINA.DUNGEON_NORMAL + 10 * DUNGEON_LAPS.REPEAT_STAMINA))} | ${r((win * 0.55 + loss * 0.45) / STAMINA.PVP_COST)} | ${r(win * DUNGEON_LAPS.WAKE_WINS)} |`)
  }
  console.log('\n## A day at L50: every free lap of ten dungeons\n')
  const ids = Object.keys(LEVEL)
  const day = ids.reduce((s, id) => s + repeatLap(id, 50).total, 0)
  const lapStamina = STAMINA.DUNGEON_NORMAL + 10 * DUNGEON_LAPS.REPEAT_STAMINA
  const day2 = ids.reduce((s, id) => s + repeatLap(id, 50).total - levelScaledReward(GOLD_REWARDS.PVP_WIN_BASE, 50) * DUNGEON_LAPS.WAKE_WINS, 0)
  for (const [n, m] of [['legendary', 2], ['rare/epic', 1.5], ['common', 1], ['nothing worn', 0]] as const) {
    console.log(`- ${n}: ${r(day)} − repairs ${r(repairPerFight(m) * 100)} = **${r(day - repairPerFight(m) * 100)}** for ${STAMINA.DUNGEON_NORMAL * 10} stamina when only the entry was paid, ${lapStamina * 10} now`)
  }
  console.log(`- all ten woken for gold as well: ${r(day2)} more before repairs`)
  const arena = 18 * (levelScaledReward(150, 50) * 0.55 + levelScaledReward(50, 50) * 0.45)
  console.log(`- the arena on 180 stamina at 55% wins: ${r(arena)}, repairs in legendary gear ${r(18 * repairPerFight(2))}`)
  console.log('\n## Upgrade and sell\n\n| Sale at +0 | +1 | +2 | +3 | +4 | +5 | new +1 | new +3 | new +5 |\n|---|---|---|---|---|---|---|---|---|')
  for (const p of [500, 1000, 1500, 2500, 5000, 8000]) {
    console.log(`| ${p} | ${[1, 2, 3, 4, 5].map((n) => upgradeFlip(p, n, 'old')).join(' | ')} | ${[1, 3, 5].map((n) => upgradeFlip(p, n, 'new')).join(' | ')} |`)
  }
}
