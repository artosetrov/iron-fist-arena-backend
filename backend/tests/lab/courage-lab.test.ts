/* eslint-disable @typescript-eslint/no-explicit-any */
// How much a weaker hero wins by playing well, with and without Courage
// (docs/06_game_systems/COURAGE_2026-12-29.md). `npm run sim:courage`; several
// minutes, not a test: it only prints. COURAGE_FIGHTS sets the fights a pair.
import { describe, it, vi } from 'vitest'

vi.mock('@/lib/prisma', () => ({ prisma: {} }))
vi.mock('../../src/lib/game/config', () => ({
  getGameConfig: async (_k: string, fallback: unknown) => fallback,
  getGameConfigs: async (defaults: Record<string, unknown>) => defaults,
}))

import { fighter, ITEMS, plan, runesFor, spend, talentsFor, typicalGear, worth, type Gear } from '../helpers/arena-bots'
import { arenaOdds } from '@/lib/game/arena-odds'
import { COURAGE } from '@/lib/game/balance'
import { canClassWear } from '@/lib/game/class-compat'
import { diceHitProfile } from '@/lib/game/combat'
import { courage, withCourage } from '@/lib/game/courage'
import { aiDecide, applyAction, createDiceState, previewStrike, resolveRound, rollRound, validateAction, zoneOf, type DiceAction, type DiceState } from '@/lib/game/dice'
import { TWO_HANDED_CATALOG_IDS } from '@/lib/game/item-constants'

const FIGHTS = Number(process.env.COURAGE_FIGHTS ?? 100)
const CLASSES = ['warrior', 'tank', 'rogue', 'mage']
const RANK: Record<string, number> = { common: 0, uncommon: 1, rare: 2, epic: 3, legendary: 4 }
const SLOTS: Record<string, string[]> = {
  weapon: ['weapon'], helmet: ['helmet'], chest: ['chest'], gloves: ['gloves'], legs: ['legs'], boots: ['boots'], belt: ['belt'],
  relic: ['relic', 'accessory'], amulet: ['amulet', 'necklace'], ring: ['ring'], ring2: ['ring'],
}
const rngOf = (seed: number) => { let a = seed >>> 0; return () => { a = (a + 0x6d2b79f5) | 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296 } }

/** The best things of a rarity up to the level, one a slot. */
function gearOf(cls: string, level: number, cap: string): Gear {
  const out: Gear = {}
  for (const [slot, types] of Object.entries(SLOTS)) {
    if (slot === 'relic' && TWO_HANDED_CATALOG_IDS.has(out.weapon[0])) continue
    const best = Object.values(ITEMS)
      .filter((i) => types.includes(i.type) && i.level <= level && RANK[i.rarity] <= RANK[cap] && canClassWear(cls, i.cls) && out.ring?.[0] !== i.id)
      .sort((a, b) => worth(cls, [b.id, 0]) - worth(cls, [a.id, 0]))[0]
    if (best) out[slot] = [best.id, 0]
  }
  return out
}
const heroes = new Map<string, Promise<any>>()
function hero(cls: string, level: number, path: number, cap?: string): Promise<any> {
  const key = `${cls}_${level}_${path}_${cap}`
  if (!heroes.has(key)) heroes.set(key, (async () => {
    const talents = await talentsFor(cls, level, level - 1, path)
    return fighter({ cls, level, stats: spend(cls, 'human', level, 1, [0.5, 0.4]), gear: cap ? gearOf(cls, level, cap) : typicalGear(cls, level, path), talents, runes: runesFor(cls, level, talents) })
  })())
  return heroes.get(key)!
}

// --- who plays ---

type Play = 'none' | 'auto' | 'hand' | 'expert'
/** The app's AUTO (runAuto). */
function auto(s: DiceState): DiceAction | null {
  if (s.p.focus < s.cfg.REROLL_COST) return null
  if (!s.p.frozen && previewStrike(s, 'p').out === 'blocked') return { type: 'reroll', die: 'a' }
  return previewStrike(s, 'o').out === 'crit' ? { type: 'reroll', die: 'd' } : null
}
const act = (s: DiceState, a: DiceAction | null, r: () => number) => { if (a && !validateAction(s, 'p', a)) applyAction(s, 'p', a, r) }
/** Looks ahead: plays the fight out 24 times after every move he may make. He is not told what the rival does this round. */
function expert(s: DiceState, r: () => number): DiceAction | null {
  const moves: (DiceAction | null)[] = [null]
  for (const die of ['a', 'd'] as const) {
    const runes = die === 'a' ? s.p.atk : s.p.grd, face = (f: number) => `${zoneOf(f)}|${runes[f]}`, seen = new Set([face(s.roll.p[die])])
    moves.push({ type: 'reroll', die })
    for (let f = 0; f < 6; f++) if (!seen.has(face(f))) { seen.add(face(f)); moves.push({ type: 'set', die, face: f }) }
  }
  const legal = moves.filter((a) => !a || !validateAction(s, 'p', a))
  if (legal.length === 1) return null
  const base = Math.floor(r() * 1e9)
  let best: DiceAction | null = null, top = -1
  for (const a of legal) {
    let won = 0
    for (let i = 0; i < 24; i++) {
      const q = structuredClone(s), g = rngOf(base + i * 977)
      q.acted.o = null
      act(q, a, g); resolveRound(q, g, g)
      while (!q.finished) { act(q, aiDecide(q, 'p'), g); resolveRound(q, g, g) }
      if (q.winner === 'p') won++
    }
    if (won > top + (a && !best ? 0.5 : 0)) { top = won; best = a }
  }
  return best
}

/** Win % of `me`, who opened the duel. */
async function wins(me: any, foe: any, play: Play, n: number, seed: number, brave: boolean): Promise<number> {
  const [a, b] = await Promise.all([diceHitProfile(me, foe), diceHitProfile(foe, me)])
  const c = courage({ maxHp: me.maxHp, hit: a.hit }, { maxHp: foe.maxHp, hit: b.hit }, brave ? COURAGE : { ...COURAGE, SHARE: 0 })
  const { heroHit, foeHit } = withCourage(a.hit, b.hit, c)
  const side = (h: any, hit: number, lifesteal: number) => ({ id: 'x', name: 'x', maxHp: h.maxHp, hit, lifesteal, agi: h.agi, trait: h.trait, gear: h.gear, set: h.set, ...h.runes })
  let won = 0
  for (let i = 0; i < n; i++) {
    const r = rngOf(i * 7919 + 13 + seed * 104729), think = rngOf(i * 31 + seed * 7 + 5), s = createDiceState(side(me, heroHit, a.lifesteal), side(foe, foeHit, b.lifesteal))
    rollRound(s, r)
    while (!s.finished) {
      act(s, play === 'none' ? null : play === 'auto' ? auto(s) : play === 'hand' ? aiDecide(s, 'p') : expert(s, think), r)
      resolveRound(s, r, r)
    }
    if (s.winner === 'p') won++
  }
  return (100 * won) / n
}
const mean = (xs: number[]) => xs.reduce((a, x) => a + x, 0) / xs.length

/** [name, my level, my rarity, his level, his rarity]; no rarity = the gear typical of the level. */
const PAIRS: [string, number, string | undefined, number, string | undefined][] = [
  ['equal, 20', 20, undefined, 20, undefined], ['15 against 18', 15, undefined, 18, undefined], ['25 against 30', 25, undefined, 30, undefined],
  ['uncommon against rare, 12', 12, 'uncommon', 12, 'rare'], ['rare against epic, 20', 20, 'rare', 20, 'epic'],
  ['rare against epic, 30', 30, 'rare', 30, 'epic'], ['epic against legendary, 50', 50, 'epic', 50, 'legendary'],
]

describe.runIf(process.env.COURAGE_LAB)('courage', () => {
  it('prints what it gives', async () => {
    const out = ['| The one who calls | Focus unspent | AUTO | As the bot | Skilled |', '|---|---|---|---|---|']
    for (const [name, L, cap, L2, cap2] of PAIRS) {
      const cells: string[] = []
      for (const play of ['none', 'auto', 'hand', 'expert'] as Play[]) {
        const pair: number[][] = [[], []]
        let seed = 0
        for (const mine of CLASSES) for (const his of CLASSES) for (let path = 0; path < 3; path++) {
          const [me, foe] = await Promise.all([hero(mine, L, path, cap), hero(his, L2, (path + 1) % 3, cap2)])
          seed++
          for (const brave of [0, 1]) pair[brave].push(await wins(me, foe, play, play === 'expert' ? Math.ceil(FIGHTS / 6) : FIGHTS, seed, brave === 1))
        }
        cells.push(pair.map((x) => Math.round(mean(x))).join(' → '))
      }
      out.push(`| ${name} | ${cells.join(' | ')} |`)
      console.log(out.at(-1))
    }
    out.push('', '| Level | Easy bot, AUTO / as the bot | Even | Hard |', '|---|---|---|---|')
    const off: number[][] = [[], []]
    for (const level of [3, 5, 10, 15, 20, 30, 40, 50]) {
      const cells: string[] = []
      for (const b of plan().filter((x) => x.level === level).sort((x, y) => x.place - y.place)) {
        const foe = await fighter({ cls: b.class, level, stats: b.stats, gear: b.gear, talents: b.talents, runes: b.runes })
        const got: number[][] = [[], [], [], []]
        for (const cls of CLASSES) for (let path = 0; path < 3; path++) {
          const me = await hero(cls, level, path)
          for (const brave of [0, 1]) {
            const [x, y] = [await wins(me, foe, 'auto', FIGHTS, path, brave === 1), await wins(me, foe, 'hand', FIGHTS, path + 9, brave === 1)]
            got[brave].push(x); got[brave + 2].push(y)
            off[brave].push(Math.abs((await arenaOdds(me, foe, brave ? COURAGE : null)).win - (x + y) / 2))
          }
        }
        const [a0, a1, h0, h1] = got.map((x) => Math.round(mean(x)))
        cells.push(`${a0} → ${a1} / ${h0} → ${h1}`)
      }
      out.push(`| ${level} | ${cells.join(' | ')} |`)
    }
    out.push('', `The card's chance is off by ${off.map((x) => mean(x).toFixed(1)).join(' → ')} points on average.`)
    console.log(out.join('\n'))
  }, 3_600_000)
})
