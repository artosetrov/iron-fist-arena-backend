import { describe, expect, it } from 'vitest'
import { LIVING, type NodeType } from '../../src/lib/game/descent/content'
import {
  applyAction, createRun, genDepth, resolvePendingLoot,
  type DescentState, type EventRoom, type MapNode, type Rng,
} from '../../src/lib/game/descent/engine'
import { buildDescentView } from '../../src/lib/game/descent/view'

function mulberry32(seed: number): Rng {
  let a = seed >>> 0
  return () => {
    a = (a + 0x6d2b79f5) >>> 0
    let t = a
    t = Math.imul(t ^ (t >>> 15), t | 1)
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61)
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296
  }
}
const SCALE = { gold: 1, price: 1, xp: 1 }
const always = (v: number): Rng => () => v

/** A living run standing at a fork whose first door is `patch`. */
function atDoor(patch: Partial<MapNode>, living = true): { s: DescentState; id: string } {
  let s = createRun(SCALE, mulberry32(5), living)
  s = applyAction(s, { type: 'begin_depth' }, mulberry32(1)).state
  Object.assign(s.map.rows[0][0], { dark: false, mimic: false, ...patch })
  return { s, id: s.map.rows[0][0].id }
}
function enter(patch: Partial<MapNode>, rng: Rng = mulberry32(3)): DescentState {
  const { s, id } = atDoor(patch)
  return applyAction(s, { type: 'move', nodeId: id }, rng).state
}
const dare = (s: DescentState, rng: Rng) => applyAction(s, { type: 'choose', i: 0 }, rng)
const stop = (s: DescentState) => applyAction(s, { type: 'choose', i: 1 }, mulberry32(1))
const ev = (s: DescentState) => s.room as EventRoom
const event = (id: EventRoom['id']) => ({ type: 'event' as NodeType, event: id as MapNode['event'] })

describe('living rooms of the first depth', () => {
  it('an older app gets exactly the run it always got', () => {
    const s = createRun(SCALE, mulberry32(7))
    expect(s.living).toBeUndefined()
    expect(s.map).toEqual(genDepth(0, (() => { const r = mulberry32(7); return r })()))
    expect(buildDescentView('r', s).living).toBeNull()
  })

  it('never puts two doors of the same kind side by side', () => {
    for (let seed = 1; seed < 400; seed++) {
      const map = genDepth(0, mulberry32(seed), true)
      for (const row of map.rows) expect(new Set(row.map((n) => n.type)).size).toBe(row.length)
      const events = map.rows.flat().flatMap((n) => (n.event ? [n.event] : []))
      expect(new Set(events).size).toBe(events.length)
    }
  })

  it('shows the price on a lit door and nothing on a dark one, and never tells a mimic', () => {
    const { s } = atDoor({ type: 'treasure', mimic: true })
    const lit = buildDescentView('r', applyAction(createAtFork(s), { type: 'drink' }, mulberry32(1)).state).fork!.options[0]
    expect(lit.door?.name).toBe('A chest')
    expect(JSON.stringify(buildDescentView('r', s))).not.toContain('mimic')
    s.map.rows[0][0].dark = true
    expect(buildDescentView('r', s).fork!.options[0].door).toBeNull()
  })

  it('altar: three marks, then a relic and a fed guardian; it never kills', () => {
    let s = enter(event('altar'))
    const hp = s.hp
    s = dare(s, mulberry32(1)).state
    expect(ev(s).dare).toEqual({ step: 1, pile: 40, stir: false })
    s = dare(dare(s, mulberry32(1)).state, mulberry32(1)).state
    expect(hp - s.hp).toBe(320)
    expect(s.hunger).toBe(1)
    expect(ev(s).loot.map((l) => l.kind).sort()).toEqual(['gold', 'potion', 'relic'])
    s = applyAction(s, { type: 'take_loot' }, mulberry32(1)).state
    expect(s.relics).toHaveLength(1)
    const weak = enter(event('altar'))
    weak.hp = 60
    expect(() => dare(weak, mulberry32(1))).toThrow('Too weak')
  })

  it('hole: the first reach is safe, a bite costs the whole pile', () => {
    let s = enter(event('cache'))
    s = dare(s, always(0)).state
    expect(ev(s).dare?.pile).toBe(40)
    const kept = stop(s).state
    expect(ev(kept).loot).toEqual([{ kind: 'gold', n: 40 }])
    const bitten = dare(s, always(0))
    expect(bitten.fx.some((f) => f.kind === 'bite')).toBe(true)
    expect(ev(bitten.state).loot).toEqual([])
    expect(s.hp - bitten.state.hp).toBe(120)
  })

  it('troll: silence is a warning; grabbing through it wakes him, holding still does not', () => {
    let s = enter(event('troll'))
    expect(() => applyAction(s, { type: 'choose', i: 2 }, mulberry32(1))).toThrow()
    s = dare(s, always(0)).state
    expect(buildDescentView('r', s).event!.dare!.stir).toBe(true)
    const woke = dare(s, always(0.9))
    expect(woke.fx.some((f) => f.kind === 'wake')).toBe(true)
    expect(ev(woke.state).loot).toEqual([{ kind: 'gold', n: 12 }])
    const still = applyAction(s, { type: 'choose', i: 2 }, mulberry32(1)).state
    expect(ev(dare(still, always(0.9)).state).dare).toEqual({ step: 2, pile: 50, stir: false })
  })

  it('chest: the light tells, hitting pays three times or half', () => {
    for (const mimic of [true, false]) {
      const s = enter({ type: 'treasure', mimic })
      const room = s.room as Extract<DescentState['room'], { t: 'chest' }>
      const gold = room.loot.find((l) => l.kind === 'gold') as { n: number }
      const looked = applyAction(s, { type: 'inspect' }, mulberry32(1)).state
      expect(buildDescentView('r', looked).chest!.breathing).toBe(mimic)
      expect(looked.screen).toBe('chest')
      const hit = applyAction(looked, { type: 'hit_chest' }, mulberry32(1)).state
      const paid = (hit.room as typeof room).loot.find((l) => l.kind === 'gold') as { n: number }
      expect(paid.n).toBe(Math.max(1, Math.round(gold.n * (mimic ? 3 : 0.5))))
      const opened = applyAction(looked, { type: 'open_chest' }, mulberry32(1)).state
      expect(opened.screen).toBe(mimic ? 'combat' : 'chest')
    }
  })

  it('a fed guardian is tougher and carries two relics; the next depth starts hungry', async () => {
    const s = createRun(SCALE, mulberry32(5), true)
    s.hunger = 3
    s.screen = 'fork'
    s.at = s.map.rows[3][0].id
    let f = applyAction(s, { type: 'move', nodeId: 'B' }, mulberry32(1)).state
    expect(f.combat!.maxHp).toBe(Math.round(640 * (1 + 3 * LIVING.HUNGER_HP)))
    f.combat!.hp = 1
    for (let i = 0; i < 60 && f.screen === 'combat'; i++) { f.hp = f.maxHp; f = applyAction(f, { type: 'strike' }, mulberry32(i)).state }
    await resolvePendingLoot(f, async () => null)
    expect(buildDescentView('r', f).relicChoice!.picks).toBe(2)
    for (const left of [1, 0]) {
      const r = f.room as Extract<DescentState['room'], { t: 'relic' }>
      f = applyAction(f, { type: 'take_relic', k: r.choices[0] }, mulberry32(1)).state
      expect(f.screen).toBe(left ? 'relic' : 'depthClear')
    }
    expect(f.relics).toHaveLength(2)
    f = applyAction(f, { type: 'descend' }, mulberry32(1)).state
    expect(f.hunger).toBe(0)
    expect(buildDescentView('r', f).living).toBeNull()
  })
})

function createAtFork(s: DescentState): DescentState {
  return { ...s, hp: s.hp - 10 }
}
