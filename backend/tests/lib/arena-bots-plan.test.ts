/* eslint-disable @typescript-eslint/no-explicit-any */
import { writeFileSync, readFileSync } from 'node:fs'
import { describe, expect, it, vi } from 'vitest'

vi.mock('@/lib/prisma', () => ({ prisma: {} }))
vi.mock('../../src/lib/game/config', () => ({
  getGameConfig: async (_k: string, fallback: unknown) => fallback,
  getGameConfigs: async (defaults: Record<string, unknown>) => defaults,
}))

import {
  type Gear, PLAN_FILE, fighter, hash, kitFaults, oddsAgainst, plan, runesFor, spend, talentCost, talentsFor, target, typicalHeroes, winRate, worth,
} from '../helpers/arena-bots'
import { N, by } from '../helpers/talent-sim'
import { TWO_HANDED_CATALOG_IDS } from '@/lib/game/item-constants'
import { arenaOdds } from '@/lib/game/arena-odds'
import { baseStatsFor } from '@/lib/game/creation-stats'
import { sanitizeLoadout } from '@/lib/game/dice-loadout'
import { RUNES } from '@/lib/game/runes'

const linked = (n: any, to: string) => (n.fr ?? '').split(',').includes(to)

/** One thing a slot, as /inventory/equip has it. */
function legal(cls: string, gear: Gear): Gear {
  const { accessory, relic, necklace, amulet, ...rest } = gear
  const better = (a?: [string, number], b?: [string, number]) => (!a ? b : !b ? a : worth(cls, a) >= worth(cls, b) ? a : b)
  const off = TWO_HANDED_CATALOG_IDS.has(rest.weapon[0]) ? undefined : better(accessory, relic), neck = better(amulet, necklace)
  return { ...rest, ...(off ? { relic: off } : {}), ...(neck ? { amulet: neck } : {}) } as Gear
}

const write = process.env.ARENA_BOTS_WRITE
describe.runIf(write)('writes the plan', () => {
  it('gives every bot the points, talents and runes that make him the rival he should be', async () => {
    const bots = plan(), ratings: Record<string, number> = JSON.parse(readFileSync(write!, 'utf8')), out: any[] = []
    for (let level = 1; level <= 50; level++) {
      const heroes = await typicalHeroes(level)
      const three = bots.filter((b) => b.level === level).sort((a, b) => ratings[a.was] - ratings[b.was] || (a.was < b.was ? -1 : 1))
      for (const [place, b] of three.entries()) {
        const h = hash(b.name), main = 0.45 + (h % 5) * 0.03, mix: [number, number] = [main, Math.min(0.92 - main, 0.36 + ((h >>> 4) % 4) * 0.04)]
        let gear = legal(b.class, b.gear), best: any = null
        const make = async (share: number, g: Gear) => {
          const talents = await talentsFor(b.class, level, Math.round((level - 1) * Math.max(0, share)), h >>> 8)
          const kit = { cls: b.class, level, stats: spend(b.class, b.origin, level, share, mix), gear: g, talents, runes: runesFor(b.class, level, talents) }
          return { kit, f: await fighter(kit), share }
        }
        const goal = target(level, place), odds = async (x: any, n: number) => oddsAgainst(x.f, heroes, n)
        // The first levels may go below a new hero; from level 5 on nobody leaves more than half his points unspent.
        const least = level < 5 ? -0.6 : 0.5
        const sharpen = (by: number) => Object.fromEntries(Object.entries(gear).map(([s, [id, up]]) => [s, [id, Math.max(0, Math.min(10, up + by))]])) as Gear
        for (let lift = 0; lift < 8; lift++) {
          if ((await odds(await make(1, gear), 40)) > goal + 2 && level > 4) { gear = sharpen(1); continue }
          if ((await odds(await make(least, gear), 40)) < goal - 2 && Object.values(gear).some(([, up]) => up > 0)) { gear = sharpen(-1); continue }
          break
        }
        const search = async (floor: number) => {
          for (let i = 0, lo = floor, hi = 1; i < 7; i++) {
            const m = i === 0 ? hi : (lo + hi) / 2, x = await make(m, gear), w = await odds(x, 60)
            if (!best || Math.abs(w - goal) < Math.abs(best.w - goal)) best = { ...x, w }
            if (i === 0) continue
            if (w > goal) lo = m; else hi = m
          }
        }
        await search(least)
        // Gear too good for his place even with half the points: then fewer.
        if (best.w < goal - 4) await search(level < 5 ? -0.8 : 0.1)
        const win = await odds(best, 200), { kit, f } = best
        out.push({
          was: b.was, name: b.name, gender: b.gender, level, origin: b.origin, class: b.class, skin: b.skin, hall: b.hall, frame: b.frame, nest: b.nest,
          gear: kit.gear, stats: kit.stats, talents: kit.talents, runes: kit.runes,
          max_hp: f.maxHp, armor: f.armor, magic_resist: f.magicResist, gear_score: f.gearScore, win: Math.round(win), place,
        })
        console.log(`L${level} ${b.class} ${b.name}: goal ${goal.toFixed(0)} got ${win.toFixed(0)} share ${best.share.toFixed(2)} hp ${f.maxHp} score ${f.gearScore} faults ${kitFaults(b.class, level, kit.gear).join()}`)
      }
    }
    writeFileSync(process.env.ARENA_BOTS_OUT ?? PLAN_FILE, JSON.stringify(out, null, 1) + '\n')
  }, 3_600_000)
})

describe('the bots of the arena are heroes of their level', () => {
  const bots = plan()

  it('three a level, every name once', () => {
    expect(bots).toHaveLength(150)
    expect(new Set(bots.map((b) => b.name)).size).toBe(150)
    for (let level = 1; level <= 50; level++) expect(bots.filter((b) => b.level === level).map((b) => b.place).sort(), `level ${level}`).toEqual([0, 1, 2])
  })

  it('everybody is armed, and wears only what a player of his level and class could', () => {
    for (const b of bots) expect(kitFaults(b.class, b.level, b.gear), b.name).toEqual([])
  })

  it('nobody has spent more points than his level gives', () => {
    for (const b of bots) {
      const sum = (s: object) => Object.values(s).reduce((x: number, y: number) => x + y, 0)
      expect(sum(b.stats) - sum(baseStatsFor(b.class as any, b.origin)), b.name).toBeLessThanOrEqual(3 * (b.level - 1))
      expect(talentCost(b.talents), b.name).toBeLessThanOrEqual(b.level - 1)
    }
  })

  it('his talents grow from the roots of the tree, his runes from his talents', () => {
    for (const b of bots) {
      const have = Object.keys(b.talents), seen = new Set(have.filter((k) => by[k].s))
      for (let grown = true; grown;) {
        grown = false
        for (const k of have) if (!seen.has(k) && N.some((n) => seen.has(n.k) && (linked(n, k) || linked(by[k], n.k)))) { seen.add(k); grown = true }
      }
      expect(have.filter((k) => !seen.has(k)), b.name).toEqual([])
      const rows = (['atk', 'grd'] as const).flatMap((die) => b.runes[die].flatMap((runeKey, faceIndex) => (runeKey ? [{ die, faceIndex, runeKey }] : [])))
      const owned = new Set(RUNES.filter((r) => b.talents[r.nodeKey]).map((r) => r.key))
      expect(sanitizeLoadout(rows, owned, b.class, b.level), b.name).toEqual(b.runes)
    }
  })

  it('health, armor and gear score in the plan are what the game counts from the rest', async () => {
    for (const b of bots) {
      const f = await fighter({ cls: b.class, level: b.level, stats: b.stats, gear: b.gear, talents: b.talents, runes: b.runes })
      expect([f.maxHp, f.armor, f.magicResist, f.gearScore], b.name).toEqual([b.max_hp, b.armor, b.magic_resist, b.gear_score])
    }
  })

  it('a fight is a fight: a newcomer mostly wins, later one rival is easier, one even, one hard', async () => {
    for (const level of [1, 3, 8, 13, 21, 30, 40, 50]) {
      const heroes = await typicalHeroes(level)
      for (const b of bots.filter((x) => x.level === level)) {
        const f = await fighter({ cls: b.class, level, stats: b.stats, gear: b.gear, talents: b.talents, runes: b.runes })
        const w = await oddsAgainst(f, heroes, 60)
        expect(Math.abs(w - target(level, b.place)), `L${level} ${b.name}: ${w.toFixed(0)}%`).toBeLessThan(9)
      }
    }
  }, 120_000)

  it('the chance on the card is close to what the fights give', async () => {
    const off: number[] = []
    for (const level of [3, 13, 30, 50]) {
      const heroes = await typicalHeroes(level, 1)
      for (const b of bots.filter((x) => x.level === level)) {
        const f = await fighter({ cls: b.class, level, stats: b.stats, gear: b.gear, talents: b.talents, runes: b.runes })
        for (const h of heroes) off.push(Math.abs((await arenaOdds(h, f)).win - ((await winRate(h, f, 'auto', 150)) + (await winRate(h, f, 'hand', 150))) / 2))
      }
    }
    expect(off.reduce((a, b) => a + b, 0) / off.length).toBeLessThan(11)
    expect(Math.max(...off)).toBeLessThan(35)
  }, 60_000)
})
