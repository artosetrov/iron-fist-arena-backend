import { readFileSync } from 'node:fs'
import { join } from 'node:path'
import { describe, expect, it } from 'vitest'
import {
  ORDER, RAID, SEATS, act, boneReady, newRaid, parseAction, playOn, shadeActs, throwDice, resolveStrike, beginCircle, dragonAnswer,
  type RaidAction, type RaidState, type Seat,
} from '@/lib/game/skargath/rules'

/** An even, repeatable die. */
function dice(seed: number) {
  let a = seed >>> 0
  return () => {
    a = (a + 0x6d2b79f5) >>> 0
    let t = Math.imul(a ^ (a >>> 15), a | 1)
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61)
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296
  }
}

// The page's own copy of the rules, run as the page runs it.
const source = readFileSync(join(__dirname, '../../../Hexbound/Hexbound/Resources/SkargathRaid/js/rules.js'), 'utf8')
const page = new Function(`${source}; return { newFight, beginCircle, throwDice, botAct, resolveStrike, dragonAnswer, boneReady }`)()

const cut = (s: RaidState) => ({
  circle: s.circle, phase: s.phase, d: s.d, chain: s.chain, read: s.read, bone: s.bone, tears: s.tears, over: s.over,
  heroes: Object.fromEntries(ORDER.map((k) => {
    const { hp, max, ward, focus, down, guard, off, acted, roll } = s.heroes[k]
    return [k, { hp, max, ward, focus, down, guard, off, acted, roll }]
  })),
})

function shadesOnly(seed: number) {
  const s = newRaid(), rnd = dice(seed)
  while (!s.over) {
    beginCircle(s, rnd)
    for (const k of ORDER) {
      if (s.over || s.heroes[k].down) continue
      throwDice(s, k, boneReady(s), rnd)
      shadeActs(s, k, rnd)
      resolveStrike(s, k, rnd)
    }
    dragonAnswer(s)
  }
  return s
}

describe('the raid on Skargath', () => {
  it('is the same fight on the page and on the server, die for die', () => {
    for (let seed = 1; seed <= 400; seed++) {
      const rnd = dice(seed), s = newRaid(), p = page.newFight(dice(seed))
      while (!s.over) {
        beginCircle(s, rnd)
        page.beginCircle(p)
        expect(cut(p)).toEqual(cut(s))
        for (const k of ORDER) {
          if (s.over || s.heroes[k].down) continue
          const bone = boneReady(s)
          expect(page.boneReady(p)).toBe(bone)
          throwDice(s, k, bone, rnd)
          page.throwDice(p, k, bone)
          shadeActs(s, k, rnd)
          page.botAct(p, k)
          resolveStrike(s, k, rnd)
          page.resolveStrike(p, k)
          expect(cut(p)).toEqual(cut(s))
        }
        dragonAnswer(s)
        page.dragonAnswer(p)
        expect(cut(p)).toEqual(cut(s))
      }
    }
  })

  it('is won by four shades about five times in six', () => {
    const fights = Array.from({ length: 3000 }, (_, i) => shadesOnly(i + 1))
    const won = fights.filter((s) => s.over === 'win')
    expect(won.length / fights.length).toBeGreaterThan(0.78)
    expect(won.length / fights.length).toBeLessThan(0.89)
    const circles = won.map((s) => s.circle).sort((a, b) => a - b)
    expect(circles[Math.floor(circles.length / 2)]).toBeGreaterThanOrEqual(6)
    expect(circles[Math.floor(circles.length / 2)]).toBeLessThanOrEqual(10)
  })

  it('never ends without the Hand: only it lets the last health go', () => {
    for (let seed = 1; seed <= 500; seed++) {
      const s = shadesOnly(seed)
      if (s.over === 'win') expect(s.tears.length).toBeGreaterThan(0)
      else expect(s.d.hp).toBeGreaterThan(0)
      expect(s.circle).toBeLessThanOrEqual(RAID.LAST)
    }
  })
})

describe('one living player at the table', () => {
  const seats = Object.keys(SEATS) as Seat[]

  it('is asked only for his own throws, and every raid ends', () => {
    for (const you of seats) {
      for (let seed = 1; seed <= 60; seed++) {
        const s = newRaid(), rnd = dice(seed)
        playOn(s, you, rnd)
        for (let n = 0; !s.over; n++) {
          expect(n).toBeLessThan(40)
          expect(ORDER[s.turn]).toBe(you)
          expect(act(s, you, { type: 'throw', bone: boneReady(s) }, rnd)).toBe(true)
          expect(act(s, you, { type: 'strike' }, rnd)).toBe(true)
        }
      }
    }
  })

  it('refuses what is not his to do', () => {
    const s = newRaid(), rnd = dice(7)
    playOn(s, 'warrior', rnd)
    const tryIt = (a: RaidAction) => {
      const before = JSON.stringify(s)
      expect(act(s, 'warrior', a, rnd)).toBe(false)
      expect(JSON.stringify(s)).toBe(before)
    }
    tryIt({ type: 'strike' })
    tryIt({ type: 'reroll', die: 'a' })
    tryIt({ type: 'throw', bone: true })
    expect(act(s, 'warrior', { type: 'throw', bone: false }, rnd)).toBe(true)
    tryIt({ type: 'throw', bone: false })
    tryIt({ type: 'set', die: 'a', face: 0 }) // four Focus, he has two
    expect(act(s, 'warrior', { type: 'reroll', die: 'a' }, rnd)).toBe(true)
    tryIt({ type: 'reroll', die: 'g' }) // once a circle
  })

  it('reads only whole actions off the wire', () => {
    expect(parseAction({ type: 'set', die: 'a', face: 6 })).toBeNull()
    expect(parseAction({ type: 'set', die: 'x', face: 1 })).toBeNull()
    expect(parseAction({ type: 'reroll' })).toBeNull()
    expect(parseAction('strike')).toBeNull()
    expect(parseAction({ type: 'throw', bone: 'yes' })).toEqual({ type: 'throw', bone: false })
    expect(parseAction({ type: 'set', die: 'g', face: 4 })).toEqual({ type: 'set', die: 'g', face: 4 })
  })
})
