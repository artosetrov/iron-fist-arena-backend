// =============================================================================
// boss-lab — every boss on the real dice engine, before and now (2026-12-29)
//
//   npm run sim:bosses                      the tables, markdown, to stdout
//   BOSS_LAB_OUT=/tmp/lab.md npm run sim:bosses
//   BOSS_LAB_N=10000 BOSS_LAB_SEED=7 npm run sim:bosses
//
// Skipped in `npm test`: it runs for minutes. Fights are thrown with a seeded
// generator, so the same N and seed print the same tables. N is fights a cell
// (all four classes and their three talent paths together).
//
// "before": the bosses of 2026-12-27, a mage's Ward at 0.2, no level rule.
// Heroes: `weak` wears rares, `real` what a hero of that level wears
// (expectedKit), both with half their skill points; `best` wears the best gear
// of the level with every point spent. `auto` never spends Focus, `hands`
// spends it as the engine's own AI does.
// =============================================================================
import { writeFileSync } from 'node:fs'
import { describe, it, vi } from 'vitest'

vi.mock('@/lib/prisma', () => ({ prisma: {} }))
vi.mock('@prisma/client', () => ({ Prisma: {}, PrismaClient: class {} }))
vi.mock('../../src/lib/game/config', () => ({
  getGameConfig: async (_k: string, fallback: unknown) => fallback,
  getGameConfigs: async (defaults: Record<string, unknown>) => defaults,
}))

import { DICE } from '@/lib/game/balance'
import { BOSS_MAGIC_RESIST_FACTOR, generateDungeonFloor } from '@/lib/game/dungeon'
import { levelGap } from '@/lib/game/level-gap'
import { WORLD_BEASTS, beastEnemy } from '@/lib/game/world-beasts'
import { BOSS_CURVE_REAL_GEAR } from '../../scripts/generate-boss-curve-real-gear-migration'
import { BOSS_CURVE_TALENTS } from '../../scripts/generate-boss-curve-talents-migration'
import { bossDuel, expectedKit, type DuelKit, type DuelOpts, type Foe } from '../helpers/talent-sim'

const N = Number(process.env.BOSS_LAB_N ?? 3000), SEED = Number(process.env.BOSS_LAB_SEED ?? 0)
const CLASSES = ['warrior', 'tank', 'rogue', 'mage']
const SLUGS = ['desecrated_catacombs', 'volcanic_forge', 'fungal_grotto', 'scorched_mines', 'frozen_abyss', 'clockwork_citadel', 'realm_of_light', 'abyssal_depths', 'shadow_realm', 'infernal_throne']
// The two dungeons of the code as they were on 2026-12-27: level / HP / dmg by floor.
const OLD_CODE: Record<string, [number, number, number][]> = {
  desecrated_catacombs: [[10, 630, 1.5], [11, 700, 1.45], [12, 760, 1.4], [13, 790, 1.35], [14, 805, 1.3], [15, 865, 1.28], [16, 925, 1.21], [17, 1015, 1.15], [18, 1105, 1.1], [20, 1335, 1.01]],
  volcanic_forge: [[20, 800, 1.1], [21, 885, 1.05], [22, 1015, 1.01], [23, 1105, 0.95], [24, 1235, 0.89], [25, 1360, 0.86], [26, 1485, 0.84], [27, 1650, 0.82], [28, 1700, 0.79], [30, 1775, 0.77]],
}
const OLD_BEASTS: Record<string, [number, number]> = { beast_rootmother: [1890, 72], beast_pool_keeper: [1995, 73], beast_face_in_the_ice: [3115, 101], beast_rime_scavenger: [3500, 110], beast_snuffer: [5160, 142], beast_nameless_drowned: [5160, 143] }
const row = (r: { level: number; hp: number; damage: number; speed: number; defense: number }): Foe =>
  ({ level: r.level, maxHp: r.hp, str: r.damage, agi: r.speed, armor: r.defense, magicResist: Math.round(r.defense * BOSS_MAGIC_RESIST_FACTOR) })
const now = (slug: string, floor: number): Foe => {
  const r = BOSS_CURVE_REAL_GEAR.find((x) => x.slug === slug && x.floor === floor)
  return r ? row(r) : generateDungeonFloor(floor, 'normal', slug).enemies[0]
}
const before = (slug: string, floor: number): Foe => {
  const r = BOSS_CURVE_TALENTS.find((x) => x.slug === slug && x.floor === floor)
  if (r) return row(r)
  const [level, hp, dmg] = OLD_CODE[slug][floor - 1]
  return { level, maxHp: hp, str: Math.round((10 + level * 2.5) * dmg), agi: Math.round(8 + level * 1.8), armor: Math.round(6 + level * 2), magicResist: Math.round((6 + level * 2) * BOSS_MAGIC_RESIST_FACTOR) }
}
const OLD_WARD = { MAGE_WARD: 0.2, ROGUE_WARD: DICE.ROGUE_WARD }
const kits = (L: number): Record<'weak' | 'real' | 'best', DuelKit> => ({
  weak: { base: 'rare', share: 0, points: 0.5 },
  real: { base: 'rare', ...expectedKit(L), points: 0.5 },
  best: { base: L >= 26 ? 'legendary' : 'epic', share: 0, points: 1 },
})
/** One cell: all classes together, N fights in all. */
async function cell(f: Foe, o: Omit<DuelOpts, 'n'>, classes = CLASSES) {
  const per = Math.max(1, Math.ceil(N / (classes.length * 3)))
  // A breath for the test runner between cells: a long run must not look hung to it.
  await new Promise((resolve) => setTimeout(resolve, 0))
  const by = await Promise.all(classes.map((c) => bossDuel(c, f, { ...o, n: per, seed: SEED })))
  const m = (k: 'win' | 'rounds' | 'left' | 'off') => by.reduce((a, x) => a + x[k], 0) / by.length
  return { win: m('win'), rounds: m('rounds'), left: m('left'), off: m('off'), by: by.map((x) => Math.round(x.win)) }
}
const p = (x: number) => `${Math.round(x)}%`

describe('boss lab', () => {
  it.skipIf(!process.env.BOSS_LAB)('the tables', async () => {
    const out: string[] = [`Real dice engine, ${N} fights a cell, seed ${SEED}. Win % of the hero; auto / hands.`, '']

    out.push('## At the boss\'s level', '', '| Boss | Level | HP / damage before → now | weak before | weak now | real before | real now | best before | best now | rounds before → now | health left (real, now) |', '|---|---|---|---|---|---|---|---|---|---|---|')
    const atLevel = async (name: string, b: Foe, a: Foe) => {
      const L = Math.min(50, a.level), k = kits(L), cells: string[] = []
      let r0 = 0, r1 = 0, left = 0
      for (const kit of ['weak', 'real', 'best'] as const) {
        const [ba, bh, na, nh] = [await cell(b, { kit: k[kit], ward: OLD_WARD }), await cell(b, { kit: k[kit], ward: OLD_WARD, hands: true }), await cell(a, { kit: k[kit] }), await cell(a, { kit: k[kit], hands: true })]
        cells.push(`${p(ba.win)} / ${p(bh.win)}`, `${p(na.win)} / ${p(nh.win)}`)
        if (kit === 'real') { r0 = ba.rounds; r1 = na.rounds; left = na.left }
      }
      out.push(`| ${name} | ${a.level} | ${b.maxHp} / ${b.str} → ${a.maxHp} / ${a.str} | ${cells.join(' | ')} | ${r0.toFixed(1)} → ${r1.toFixed(1)} | ${p(left)} |`)
    }
    for (const slug of SLUGS) for (const f of [1, 5, 10]) await atLevel(`${slug.replace(/_/g, ' ')} ${f}`, before(slug, f), now(slug, f))
    for (const b of WORLD_BEASTS) await atLevel(b.name, { ...beastEnemy(b), maxHp: OLD_BEASTS[b.id][0], str: OLD_BEASTS[b.id][1] }, beastEnemy(b))

    out.push('', '## By class, the last boss of a dungeon, real gear, now', '', '| Boss | warrior | tank | rogue | mage | spread |', '|---|---|---|---|---|---|')
    for (const slug of SLUGS) {
      const f = now(slug, 10), a = await cell(f, {}), h = await cell(f, { hands: true })
      out.push(`| ${slug.replace(/_/g, ' ')} 10 | ${a.by.map((x, i) => `${x}% / ${h.by[i]}%`).join(' | ')} | ${Math.max(...a.by) - Math.min(...a.by)} |`)
    }

    out.push('', '## The hero\'s level against the boss\'s', '', 'A minus is a hero above the boss. `real` and `best` wear the gear of the hero\'s own level.', '', '| Boss | Boss above hero by | real before | real now | best before | best now | his blow / the boss\'s |', '|---|---|---|---|---|---|---|')
    for (const [slug, floor] of [['desecrated_catacombs', 10], ['volcanic_forge', 10], ['frozen_abyss', 10]] as const) {
      const [b, a] = [before(slug, floor), now(slug, floor)]
      for (const gap of [-10, -5, -3, 0, 1, 2, 3, 4, 5, 6, 7, 8, 10]) {
        const L = a.level - gap; if (L < 8 || L > 50) continue
        const k = kits(L), g = levelGap(L, a.level), cells: string[] = []
        for (const kit of ['real', 'best'] as const) {
          const [ba, bh, na, nh] = [await cell(b, { level: L, kit: k[kit], ward: OLD_WARD }), await cell(b, { level: L, kit: k[kit], ward: OLD_WARD, hands: true }), await cell(a, { level: L, kit: k[kit], gap: levelGap }), await cell(a, { level: L, kit: k[kit], gap: levelGap, hands: true })]
          cells.push(`${p(ba.win)} / ${p(bh.win)}`, `${p(na.win)} / ${p(nh.win)}`)
        }
        out.push(`| ${slug.replace(/_/g, ' ')} ${floor} (L${a.level}) | ${gap > 0 ? '+' : ''}${gap} | ${cells.join(' | ')} | ${g.share ? `−${Math.round(g.share * 100)}% / +${Math.round(g.share * 100)}%` : 'as they are'} |`)
      }
    }

    const text = out.join('\n') + '\n'
    if (process.env.BOSS_LAB_OUT) writeFileSync(process.env.BOSS_LAB_OUT, text)
    console.log('\n' + text)
  }, 3_600_000)
})
