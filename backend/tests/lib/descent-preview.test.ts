import { readFileSync, writeFileSync } from 'node:fs'
import { expect, it } from 'vitest'
import { applyAction, createRun, type DescentState, type MapNode, type Rng } from '../../src/lib/game/descent/engine'
import { buildDescentView } from '../../src/lib/game/descent/view'

// The pictures of the iOS living rooms (`DescentPreviewView`) are taken on snapshots
// the real rules made. After changing the view: UPDATE_PREVIEW=1 npx vitest run descent-preview
const FILE = '../Hexbound/scripts/descent_preview.json'
const at = (v: number): Rng => () => v

function stops() {
  const out: Array<{ name: string; view: unknown }> = []
  const snap = (name: string, s: DescentState, fx = [] as Parameters<typeof buildDescentView>[2]) => out.push({ name, view: buildDescentView('preview', s, fx) })
  let n = 0
  const seeded: Rng = () => (n = (n * 16807 + 11) % 2147483647) / 2147483647
  const base = applyAction(createRun({ gold: 1, price: 1, xp: 1 }, seeded, true), { type: 'begin_depth' }, at(0)).state
  base.guardians = ['maggots', 'lordshadows', 'warden']
  const node = (id: string, lane: number, patch: Partial<MapNode>): MapNode => ({
    id, r: 0, lane, type: 'combat', dark: false, mimic: false, next: base.map.rows[1].map((x) => x.id),
    visited: false, cleared: false, fled: false, cue: 'Wet footsteps. Something is feeding.', ...patch,
  })
  base.map.rows[0] = [
    node('0-0', 0, { type: 'event', event: 'altar', cue: 'Whispers. Someone is waiting.' }),
    node('0-1', 1, { mob: 'ghoul' }),
    node('0-2', 2, { type: 'treasure', cue: 'A faint golden glint in the dark.' }),
  ]
  base.map.startNext = ['0-0', '0-1', '0-2']
  snap('three doors', base)
  const two: DescentState = JSON.parse(JSON.stringify(base))
  two.map.rows[0] = [two.map.rows[0][2], { ...two.map.rows[0][1], lane: 2, dark: true }]
  two.map.startNext = ['0-2', '0-1']
  two.hunger = 2
  snap('two doors', two)
  const go = (event: MapNode['event']) => {
    const s: DescentState = JSON.parse(JSON.stringify(base))
    s.map.rows[0][0].event = event
    return applyAction(s, { type: 'move', nodeId: '0-0' }, at(0)).state
  }
  const step = (s: DescentState, i: number, v: number, name: string) => {
    const r = applyAction(s, { type: 'choose', i }, at(v))
    snap(name, r.state, r.fx)
    return r.state
  }
  let s = go('altar')
  s = step(s, 0, 0.9, 'altar first mark')
  s = step(s, 0, 0.9, 'altar second mark')
  step(s, 0, 0, 'altar paid')
  s = go('cache')
  snap('hole', s)
  s = step(s, 0, 0.9, 'hole deeper')
  s = step(s, 0, 0.9, 'hole deepest')
  step(s, 0, 0, 'hole bite')
  s = step(go('troll'), 0, 0.9, 'troll asleep')
  s = step(s, 0, 0, 'troll listens')
  step(s, 0, 0, 'troll awake')
  const door = (mimic: boolean) => {
    const c: DescentState = JSON.parse(JSON.stringify(base))
    c.map.rows[0][2].mimic = mimic
    return applyAction(c, { type: 'move', nodeId: '0-2' }, at(0.5)).state
  }
  snap('chest', door(true))
  const looked = applyAction(door(true), { type: 'inspect' }, at(0.5)).state
  snap('chest breathes', looked)
  const hit = applyAction(looked, { type: 'hit_chest' }, at(0.5))
  snap('chest was a mimic', hit.state, hit.fx)
  const opened = applyAction(door(false), { type: 'open_chest' }, at(0.5))
  snap('chest open', opened.state, opened.fx)
  const b: DescentState = JSON.parse(JSON.stringify(base))
  b.hunger = 3
  b.at = 'B'
  b.screen = 'relic'
  b.room = { t: 'relic', text: 'Mother of Maggots falls.', picks: 2, choices: ['siphon', 'bloodstone', 'giantsbelt'], loot: [{ kind: 'gold', n: 144 }, { kind: 'xp', n: 96 }] }
  snap('belly', b)
  b.screen = 'depthClear'
  b.room = null
  snap('depth clear', b)
  snap('the fall', applyAction(b, { type: 'descend' }, at(0.5)).state)
  return out
}

it('the picture snapshots are what the rules make today', () => {
  const now = JSON.stringify(stops(), null, 1) + '\n'
  if (process.env.UPDATE_PREVIEW) writeFileSync(FILE, now)
  expect(readFileSync(FILE, 'utf8')).toBe(now)
})
