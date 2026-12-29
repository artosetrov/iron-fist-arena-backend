/* eslint-disable @typescript-eslint/no-explicit-any */
// Class against class with talents on, on the real dice engine
// (docs/06_game_systems/TALENT_BALANCE_2026-12-27.md). Heroes: stat points
// 50/40/10, the best catalog gear of a rarity up to their level, weapon traits
// and slot effects, level - 1 skill points, the runes their own talents grant.
// Tests that use it mock @/lib/prisma and the game config.
import { readFileSync } from 'node:fs'
import { diceHitProfile } from '@/lib/game/combat'
import { aggregatePassiveBonuses, getRankCosts } from '@/lib/game/passives'
import { monsterWard, createDiceState, rollRound, resolveRound, aiDecide, applyAction, validateAction } from '@/lib/game/dice'
import { RUNES, socketsForLevel } from '@/lib/game/runes'
import { weaponTrait } from '@/lib/game/weapon-traits'
import { gearPowerFor } from '@/lib/game/gear-effects'
import { DICE } from '@/lib/game/balance'
import { botDiceLoadout } from '@/lib/game/dice-loadout'
export const N: any[] = JSON.parse(readFileSync('scripts/data/passive-tree.snapshot.json', 'utf8'))
export const by: any = Object.fromEntries(N.map((n) => [n.k, n]))
const adj: any = {}; for (const n of N) for (const f of (n.fr ?? '').split(',').filter((f: string) => by[f])) { (adj[n.k] ??= new Set()).add(f); (adj[f] ??= new Set()).add(n.k) }
export type B = Record<string, number>
const cum = (c: number, r: number) => getRankCosts(c).slice(0, r).reduce((a, x) => a + x, 0)
export const spent = (b: B) => Object.entries(b).reduce((s, [k, r]) => s + cum(by[k].cost, r), 0)
const rng = (seed: number) => { let a = seed >>> 0; return () => { a = (a + 0x6d2b79f5) | 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296 } }
const items: any[] = JSON.parse(readFileSync('scripts/data/item-catalog.snapshot.json', 'utf8')).items
const RR: any = { common: 0, uncommon: 1, rare: 2, epic: 3, legendary: 4 }
const MAIN: any = { warrior: 'str', tank: 'str', rogue: 'agi', mage: 'int' }
const W: any = { warrior: { str: 1.9, vit: 1, end: 1, agi: .35, luk: .7, wis: .3, int: .1, cha: .3 }, tank: { str: 1.4, vit: 1.3, end: 1, agi: .35, luk: .7, wis: .3, int: .1, cha: .3 }, rogue: { agi: 1.9, vit: 1, end: 1, str: .2, luk: .9, wis: .3, int: .1, cha: .3 }, mage: { int: 1.6, vit: 1, end: 1, wis: .6, agi: .35, luk: .7, str: .2, cha: .3 } }
const SLOTS = ['weapon', 'helmet', 'chest', 'gloves', 'legs', 'boots', 'accessory', 'amulet', 'belt', 'relic', 'necklace', 'ring', 'ring']
const kit: any = {}
/** Epics in a share of the slots and legendaries in another, on top of the rarity asked for (the boss curve's expected gear); `seed` picks the slots. */
export interface Mix { share: number; seed: number; legendary?: number }
const PLAIN: Mix = { share: 0, seed: 0 }
function gear(cls: string, L: number, rar: string, mix: Mix) {
  return (kit[`${cls}${L}${rar}${mix.share}_${mix.legendary ?? 0}_${mix.seed}`] ??= (() => {
    const v = (i: any) => Object.entries<number>(i.stats).reduce((s, [k, x]) => s + x * (W[cls][k] ?? 0), 0), out: any[] = []
    const r = rng(mix.seed * 101 + 7), order = SLOTS.map((_, i) => [r(), i]).sort((a, b) => a[0] - b[0]).map((x) => x[1])
    const gold = order.slice(0, Math.round((mix.legendary ?? 0) * SLOTS.length)), epic = order.slice(gold.length, gold.length + Math.round(mix.share * SLOTS.length))
    for (const [i, sl] of SLOTS.entries()) { const cap = gold.includes(i) ? 'legendary' : epic.includes(i) ? 'epic' : rar, c = items.filter((i) => i.type === sl && i.level <= L && RR[i.rarity] <= RR[cap] && (!i.cls || i.cls === cls) && !(sl === 'ring' && out.includes(i))).sort((a, b) => v(b) - v(a)); if (c[0]) out.push(c[0]) }
    return out
  })())
}
export function hero(cls: string, L: number, rar: string, b: B, mix: Mix = PLAIN): any {
  const s: any = { str: 10, agi: 10, vit: 10, end: 10, int: 10, wis: 10, luk: 10, cha: 10 }, P = 3 * (L - 1)
  s[MAIN[cls]] += Math.round(P * .5) + 3; s.vit += Math.round(P * .4) + 2; s.end += Math.round(P * .1)
  const g = gear(cls, L, rar, mix); for (const i of g) for (const [k, x] of Object.entries<number>(i.stats)) s[k] += x
  const p = aggregatePassiveBonuses(Object.entries(b).map(([k, r]) => ({ bonusType: by[k].bt, bonusStat: by[k].bs, bonusValue: by[k].v * r })))
  const hp = 80 + 5 * s.vit + 3 * s.end + p.flatHp, ar = 2 * s.end + .5 * s.str + p.flatArmor, mr = 2 * s.wis + .5 * s.int + p.flatMagicResist
  return { id: cls, name: cls, class: cls, level: L, ...s, maxHp: Math.floor(hp * (1 + p.percentHp / 100)), armor: Math.floor(ar * (1 + p.percentArmor / 100)), magicResist: Math.floor(mr * (1 + p.percentMagicResist / 100)), passiveBonuses: p, combatStance: { attack: 'chest', defense: 'chest' }, trait: weaponTrait(g.find((i: any) => i.type === 'weapon')?.id), gear: gearPowerFor(g.map((i: any) => ({ itemType: i.type, rarity: i.rarity }))) }
}
export function runes(cls: string, L: number, b: B) {
  const out: any = { atk: Array(6).fill(null), grd: Array(6).fill(null) }, sock: any = socketsForLevel(L), rk: any = { great: 0, path: 1, lesser: 2 }
  for (const d of ['atk', 'grd']) RUNES.filter((r) => r.class === cls && r.die === d && b[r.nodeKey]).sort((x, y) => rk[x.tier] - rk[y.tier]).slice(0, sock[d]).forEach((r, i) => { out[d][[0, 2, 4, 1, 3, 5][i]] = r.key })
  return out
}
export async function win(c1: string, b1: B, c2: string, b2: B, L: number, rar: string, n = 800, bot = false) {
  const A = hero(c1, L, rar, b1), D = hero(c2, L, rar, b2), pa = await diceHitProfile(A, D), pd = await diceHitProfile(D, A)
  const mk = (h: any, p: any, b: B, i: number) => ({ id: h.id, name: h.id, maxHp: h.maxHp, hit: p.hit, lifesteal: p.lifesteal, agi: h.agi, trait: h.trait, gear: h.gear, ...(bot ? botDiceLoadout('b' + (i % 40), h.class, L) : runes(h.class, L, b)) })
  let w = 0
  for (let i = 0; i < n; i++) {
    const sw = i % 2 === 1, x = mk(A, pa, b1, i), y = mk(D, pd, b2, i + 17), r = rng(i * 7919 + 13), s = createDiceState(sw ? y : x, sw ? x : y); rollRound(s, r); let g = 0
    while (!s.finished && g++ < 60) { const a = aiDecide(s, 'p'); if (a && !validateAction(s, 'p', a)) applyAction(s, 'p', a, r); resolveRound(s, r, r) }
    if ((s.winner === 'p') !== sw) w++
  }
  return 100 * w / n
}
const score = async (cls: string, b: B, L: number, rar: string, mix: Mix) => { const A = hero(cls, L, rar, b, mix), Z = hero(cls, L, rar, {}, mix), a = await diceHitProfile(A, Z), z = await diceHitProfile(Z, A); return a.hit / Math.max(.25 * z.hit, z.hit - a.lifesteal / 100 * a.hit * .7) * A.maxHp }
export function road(b: B, goal: string): string[] {
  const dist: any = {}, prev: any = {}, q = new Set<string>(), c = (k: string) => (b[k] ? 0 : getRankCosts(by[k].cost)[0])
  for (const n of N) if (n.cls === by[goal].cls && (n.s || b[n.k])) { dist[n.k] = c(n.k); q.add(n.k) }
  while (q.size) { const u = [...q].sort((x, y) => dist[x] - dist[y])[0]; q.delete(u); for (const v of adj[u] ?? []) { const d = dist[u] + c(v); if (d < (dist[v] ?? 1e9)) { dist[v] = d; prev[v] = u; q.add(v) } } }
  const p: string[] = []; for (let k: any = goal; k; k = prev[k]) p.unshift(k); return p.filter((k) => !b[k])
}
export async function build(cls: string, goals: string[], sp: number, L: number, rar: string, mix: Mix = PLAIN) {
  let b: B = {}; for (const g of goals) { const add = { ...b }; for (const k of road(b, g)) add[k] = 1; if (spent(add) <= sp) b = add }
  for (;;) {
    const left = sp - spent(b), s0 = await score(cls, b, L, rar, mix); let best: any = null
    for (const n of N) if (n.cls === cls) { const r = b[n.k] ?? 0; if (r >= getRankCosts(n.cost).length) continue
      const add: B = { ...b }; if (!r) for (const k of road(b, n.k)) add[k] = 1; else add[n.k] = r + 1
      const c = spent(add) - spent(b); if (c > left) continue
      const rn = n.k.split('.')[1], g = Math.log(await score(cls, add, L, rar, mix) / s0) / c + (rn === 'rune' ? .025 : rn === 'key' ? .012 : rn === 'ult' ? .012 : 0)
      if (!best || g > best.g) best = { g, add } }
    if (!best || best.g <= .0005) return b; b = best.add
  }
}
export const PATH: any = {
  warrior: { Exec: ['warrior.key.headsman'], Bers: ['warrior.key.frenzy', 'warrior.ult.unleash'], Crus: ['warrior.key.bulwark', 'warrior.ult.champion'] },
  tank: { Prot: ['tank.key.taunt', 'tank.ult.earthshatter'], Ward: ['tank.key.aegis_wall', 'tank.ult.fortress'], Jugg: ['tank.key.unstoppable'] },
  rogue: { Asn: ['rogue.key.shadowstrike', 'rogue.ult.vanish'], Duel: ['rogue.key.riposte_master'], Sab: ['rogue.key.envenom', 'rogue.ult.shadow_reaper'] },
  mage: { Pyro: ['mage.key.ignite', 'mage.ult.meteor'], Arc: ['mage.key.manaflow', 'mage.ult.timewarp'], Cryo: ['mage.key.frostbite'] },
}
export const CELLS: [number, string][] = [[12, 'rare'], [16, 'epic'], [22, 'epic'], [30, 'epic'], [40, 'legendary'], [50, 'legendary']]
export async function report(tag: string, out: string[], n = 800) {
  const C = Object.keys(PATH), r = (x: number) => Math.round(x), sum: any = {}
  for (const [L, rar] of CELLS) {
    const bs: any = {}; for (const c of C) for (const [nm, g] of Object.entries<any>(PATH[c])) bs[c + '.' + nm] = await build(c, g, L - 1, L, rar)
    const K = Object.keys(bs), av: any = {}
    for (const k of K) { const xs: number[] = []; for (const o of K) if (o.split('.')[0] !== k.split('.')[0]) xs.push(await win(k.split('.')[0], bs[k], o.split('.')[0], bs[o], L, rar, n / 4)); av[k] = xs.reduce((a, x) => a + x, 0) / xs.length }
    const own: string[] = []
    for (const c of C) { const p = Object.keys(PATH[c]); own.push(c + ' ' + (await Promise.all([[0, 1], [0, 2], [1, 2]].map(async ([i, j]) => `${p[i]}-${p[j]} ${r(await win(c, bs[c + '.' + p[i]], c, bs[c + '.' + p[j]], L, rar, n))}`))).join(' ')) }
    const cm = C.map((c) => { const m = K.filter((k) => k.startsWith(c + '.')).reduce((a, k) => a + av[k], 0) / 3; (sum[c] ??= []).push(m); return `${c} ${r(m)}` })
    out.push(`${tag} L${L} ${rar} | class avg: ${cm.join(' ')} | per path: ${K.map((k) => k.split('.')[1] + ' ' + r(av[k])).join(' ')}`, `    inside: ${own.join(' | ')}`)
    const top = Object.fromEntries(C.map((c) => [c, K.filter((k) => k.startsWith(c + '.')).sort((a, b) => av[b] - av[a])[0]])), t: string[] = []
    for (let i = 0; i < 4; i++) for (let j = i + 1; j < 4; j++) t.push(`${C[i][0]}-${C[j][0]} ${r(await win(C[i], bs[top[C[i]]], C[j], bs[top[C[j]]], L, rar, n))}/${r(await win(C[i], {}, C[j], {}, L, rar, n, true))}`)
    out.push(`    best v best / no talents, bot runes: ${t.join('  ')}`, '    bonuses: ' + K.map((k) => { const p = hero(k.split('.')[0], L, rar, bs[k]).passiveBonuses; return `${k.split('.')[1]} d${p.percentDamage} dr${p.damageReduction} ls${p.lifesteal} hp${p.percentHp}` }).join('; '))
  }
  out.push(`${tag} MEAN ${C.map((c) => c + ' ' + (sum[c].reduce((a: number, x: number) => a + x, 0) / sum[c].length).toFixed(1)).join(' ')}`)
}

/** Every class's mean win % over the other three, all levels and paths. */
export async function classAverages(n: number): Promise<Record<string, number>> {
  const C = Object.keys(PATH), sum: Record<string, number[]> = {}
  for (const [L, rar] of CELLS) {
    const all: { c: string; b: B }[] = []
    for (const c of C) for (const g of Object.values<string[]>(PATH[c])) all.push({ c, b: await build(c, g, L - 1, L, rar) })
    for (const x of all) for (const y of all) if (x.c !== y.c) (sum[x.c] ??= []).push(await win(x.c, x.b, y.c, y.b, L, rar, n))
  }
  return Object.fromEntries(C.map((c) => [c, sum[c].reduce((a, v) => a + v, 0) / sum[c].length]))
}

/**
 * The gear the boss curve expects: what a hero wears on the day he reaches a level.
 * `npm run sim:progression -- --kit` plays the game's own rewards, drops and shop
 * day by day; a casual, a regular and a hardcore player wear nearly the same at
 * the same level. An epic piece more every level from 8, nine slots in ten by 16,
 * all of them from 26, and from 30 a legendary more every four levels
 * (BOSS_CURVE_REAL_GEAR_2026-12-29.md). Until 2026-12-29 this was "rares, from
 * L35 some epics": gear no one wears.
 */
export const expectedKit = (L: number): { share: number; legendary: number } => {
  const legendary = Math.max(0, Math.min(.5, (L - 29) * .0233))
  const epic = L >= 26 ? 1 : Math.max(0, Math.min(.92, (L - 7) / 10))
  return { share: Math.min(epic, 1 - legendary), legendary }
}
const GEAR_DRAWS = 6
export interface Foe { level: number; maxHp: number; str: number; agi: number; armor: number; magicResist: number }

/**
 * Win % of a hero of the boss's level against it, expected gear, auto play (the
 * player never spends Focus). `points`: the share of his skill points he spent,
 * one entry a path; 0 = no talents and a bot's runes, as in the curve doc of 2026-12-25.
 */
export async function bossWins(cls: string, foe: Foe, points: number, n: number): Promise<number[]> {
  const L = Math.min(50, foe.level), out: number[] = []
  const d: any = { id: 'boss', name: 'boss', class: 'warrior', vit: Math.round(foe.maxHp / 8), end: Math.round(foe.armor / 2), int: Math.round(foe.magicResist), wis: 5, luk: 5, cha: 1, combatStance: { attack: 'chest', defense: 'chest' }, ...foe }
  const kit = expectedKit(L)
  for (const goals of points > 0 ? Object.values<string[]>(PATH[cls]) : [[]]) {
    const b = points > 0 ? await build(cls, goals, Math.round((L - 1) * points), L, 'rare', { ...kit, seed: 0 }) : {}
    const draws: any[] = []
    for (let v = 0; v < GEAR_DRAWS; v++) { const h = hero(cls, L, 'rare', b, { ...kit, seed: v }); draws.push({ h, p: await diceHitProfile(h, d), o: await diceHitProfile(d, h) }) }
    let w = 0
    for (let i = 0; i < n; i++) {
      const { h, p, o } = draws[i % GEAR_DRAWS], r = rng(i * 7919 + 13)
      const s = createDiceState({ id: 'h', name: 'h', maxHp: h.maxHp, hit: p.hit, lifesteal: p.lifesteal, agi: h.agi, trait: h.trait, gear: h.gear, ...(points > 0 ? runes(cls, L, b) : botDiceLoadout('b' + (i % 40), cls, L)), ward: monsterWard(cls, h.maxHp, DICE) }, { id: 'boss', name: 'boss', maxHp: foe.maxHp, hit: o.hit, agi: foe.agi, boss: true })
      rollRound(s, r); let g = 0
      while (!s.finished && g++ < 60) resolveRound(s, r, r)
      if (s.winner === 'p') w++
    }
    out.push(100 * w / n)
  }
  return out
}

export interface DuelKit { base: string; share: number; legendary?: number; points: number }
export interface DuelOpts {
  n: number
  /** The hero's level; the boss's when left out. */
  level?: number
  /** His gear and the share of his skill points spent; the expected kit and half the points when left out. */
  kit?: DuelKit
  /** He spends Focus as the engine's own AI would; without it he never does (auto play). */
  hands?: boolean
  /** What the hero's and the boss's blows are multiplied by (lib/game/level-gap.ts). */
  gap?: (heroLevel: number, foeLevel: number) => { hero: number; foe: number }
  /** The Ward shares to try in place of DICE's. */
  ward?: { MAGE_WARD: number; ROGUE_WARD: number }
  seed?: number
}
const duelBuilds: Record<string, B> = {}
/**
 * One hero against one boss, the mean of his class's three talent paths: win %,
 * rounds a fight, the winner's health left (% of full) and the share of the
 * boss's health he took off in the fights he lost.
 */
export async function bossDuel(cls: string, foe: Foe, o: DuelOpts) {
  const L = o.level ?? Math.min(50, foe.level), kit = o.kit ?? { base: 'rare', ...expectedKit(L), points: .5 }
  const d: any = { id: 'boss', name: 'boss', class: 'warrior', vit: Math.round(foe.maxHp / 8), end: Math.round(foe.armor / 2), int: Math.round(foe.magicResist), wis: 5, luk: 5, cha: 1, combatStance: { attack: 'chest', defense: 'chest' }, ...foe }
  const k = o.gap ? o.gap(L, foe.level) : { hero: 1, foe: 1 }, mix = { share: kit.share, legendary: kit.legendary ?? 0 }
  let w = 0, rounds = 0, left = 0, off = 0, fights = 0
  for (const [pi, goals] of Object.values<string[]>(PATH[cls]).entries()) {
    const b = (duelBuilds[`${cls}${pi}_${L}_${kit.base}_${mix.share}_${mix.legendary}_${kit.points}`] ??= await build(cls, goals, Math.round((L - 1) * kit.points), L, kit.base, { ...mix, seed: 0 }))
    const draws: any[] = []
    for (let v = 0; v < (mix.share % 1 || mix.legendary % 1 ? GEAR_DRAWS : 1); v++) { const h = hero(cls, L, kit.base, b, { ...mix, seed: v }); draws.push({ h, p: await diceHitProfile(h, d), q: await diceHitProfile(d, h) }) }
    for (let i = 0; i < o.n; i++) {
      const { h, p, q } = draws[i % draws.length], r = rng((o.seed ?? 0) * 1000003 + i * 7919 + 13)
      const s = createDiceState({ id: 'h', name: 'h', maxHp: h.maxHp, hit: p.hit * k.hero, lifesteal: p.lifesteal, agi: h.agi, trait: h.trait, gear: h.gear, ...runes(cls, L, b), ward: monsterWard(cls, h.maxHp, o.ward ?? DICE) }, { id: 'boss', name: 'boss', maxHp: foe.maxHp, hit: q.hit * k.foe, agi: foe.agi, boss: true })
      rollRound(s, r); let g = 0
      while (!s.finished && g++ < 60) { if (o.hands) { const a = aiDecide(s, 'p'); if (a && !validateAction(s, 'p', a)) applyAction(s, 'p', a, r) } resolveRound(s, r, r) }
      if (s.winner === 'p') { w++; left += s.p.hp / s.p.maxHp } else off += 1 - Math.max(0, s.o.hp) / s.o.maxHp
      rounds += s.round; fights++
    }
  }
  return { win: 100 * w / fights, rounds: rounds / fights, left: w ? 100 * left / w : 0, off: fights > w ? 100 * off / (fights - w) : 100 }
}
/** The hero's mean blow against this boss, before the dice: what the boss's health is measured in. */
export async function heroBlow(cls: string, foe: Foe, kit: DuelKit, L = Math.min(50, foe.level)): Promise<number> {
  const d: any = { id: 'boss', name: 'boss', class: 'warrior', vit: Math.round(foe.maxHp / 8), end: Math.round(foe.armor / 2), int: Math.round(foe.magicResist), wis: 5, luk: 5, cha: 1, combatStance: { attack: 'chest', defense: 'chest' }, ...foe }
  const mix = { share: kit.share, legendary: kit.legendary ?? 0 }, hits: number[] = []
  for (const goals of Object.values<string[]>(PATH[cls])) {
    const b = await build(cls, goals, Math.round((L - 1) * kit.points), L, kit.base, { ...mix, seed: 0 })
    for (let v = 0; v < GEAR_DRAWS; v++) hits.push((await diceHitProfile(hero(cls, L, kit.base, b, { ...mix, seed: v }), d)).hit)
  }
  return hits.reduce((a, x) => a + x, 0) / hits.length
}
