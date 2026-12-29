/**
 * A fight never leaves the hero unable to start the next one, and a defender's
 * HP is not touched by someone else's attack (owner's decision, 2026-12-18).
 *
 * Before: the HP saved after a fight was the real leftover. 0 after a loss,
 * under the 30% gate after about every fourth win of a new player, and the next
 * fight needed a potion or 150 minutes of regen. Sessions ended there.
 */
import { readFileSync } from 'node:fs'
import { join } from 'node:path'
import { describe, expect, it } from 'vitest'
import { MIN_FIGHT_HP_FRACTION, hpAtNewMax, minFightHp, restHpAfterFight } from '@/lib/game/fight-hp'

const API = join(__dirname, '../../src/app/api')
const source = (route: string) => readFileSync(join(API, route), 'utf8')

describe('minFightHp', () => {
  it('is 30% of max HP, rounded up', () => {
    expect(MIN_FIGHT_HP_FRACTION).toBe(0.3)
    expect(minFightHp(170)).toBe(51)
    expect(minFightHp(171)).toBe(52)
    expect(minFightHp(224)).toBe(68)
    expect(minFightHp(1)).toBe(1)
    expect(minFightHp(0)).toBe(0)
  })
})

describe('hpAtNewMax', () => {
  it('keeps the share when armour raises the maximum: the boss stays open', () => {
    // QA 2026-12-28: 96 of 319 after a fight, then a cuirass and boots.
    const hp = hpAtNewMax(96, 319, 513)
    expect(hp).toBe(155)
    expect(hp).toBeGreaterThanOrEqual(minFightHp(513))
  })

  it('never opens a gate that was shut, nor shuts one that was open', () => {
    for (const oldMax of [170, 224, 319, 401]) {
      for (const newMax of [150, 233, 356, 513]) {
        expect(hpAtNewMax(minFightHp(oldMax), oldMax, newMax)).toBeGreaterThanOrEqual(minFightHp(newMax))
        expect(hpAtNewMax(Math.floor(oldMax * 0.2), oldMax, newMax)).toBeLessThan(minFightHp(newMax))
      }
    }
  })

  it('stays inside the bar', () => {
    expect(hpAtNewMax(319, 319, 200)).toBe(200)
    expect(hpAtNewMax(319, 319, 513)).toBe(513)
    expect(hpAtNewMax(0, 319, 513)).toBe(0)
    expect(hpAtNewMax(300, 0, 200)).toBe(200)
    expect(hpAtNewMax(96, 319, 319)).toBe(96)
  })
})

describe('restHpAfterFight', () => {
  it('keeps what the fight left when that is enough for the next one', () => {
    expect(restHpAfterFight(143, 170)).toBe(143)
    expect(restHpAfterFight(170, 170)).toBe(170)
    expect(restHpAfterFight(51, 170)).toBe(51)
  })

  it('lifts a loss to what the next fight needs', () => {
    expect(restHpAfterFight(0, 170)).toBe(51)
    expect(restHpAfterFight(-12, 170)).toBe(51)
  })

  it('lifts a close win too: 34 of 170 was a locked-out winner', () => {
    expect(restHpAfterFight(34, 170)).toBe(51)
    expect(restHpAfterFight(6, 212)).toBe(64)
  })

  it('always passes the gate and never takes HP away', () => {
    for (let maxHp = 1; maxHp <= 3000; maxHp++) {
      expect(restHpAfterFight(0, maxHp)).toBeGreaterThanOrEqual(minFightHp(maxHp))
      expect(restHpAfterFight(maxHp, maxHp)).toBe(maxHp)
    }
  })
})

describe('fight routes', () => {
  // Every route that saves a hero's HP after a fight. Dungeon Rush v1
  // (/dungeon-rush/fight) is left out on purpose: there the HP is the run's
  // own resource between rooms.
  const SAVES_HP_AFTER_A_FIGHT = [
    'pvp/match/complete/route.ts',
    'pvp/resolve/route.ts',
    'pvp/revenge/[id]/route.ts',
    'dungeons/fight/route.ts',
    'dungeons/run/[id]/fight/route.ts',
    'social/challenges/route.ts',
  ]

  it.each(SAVES_HP_AFTER_A_FIGHT)('%s never saves HP under the gate', (route) => {
    const text = source(route)
    expect(text).toMatch(/restHpAfterFight\(/)
    // No raw end-of-fight HP goes into the hero's row.
    expect(text).not.toMatch(/currentHp:\s*(attackerFinalHp|playerFinalHp|Math\.max\(1,)/)
  })

  it.each([
    'pvp/match/complete/route.ts',
    'pvp/resolve/route.ts',
    'pvp/revenge/[id]/route.ts',
  ])('%s leaves the defender\'s HP alone', (route) => {
    expect(source(route)).not.toMatch(/currentHp:\s*defenderFinalHp/)
  })

  it.each(['pvp/match/start/route.ts', 'pvp/prepare/route.ts'])(
    '%s checks the gate with the shared number',
    (route) => {
      const text = source(route)
      expect(text).toMatch(/minFightHp\(/)
      expect(text).not.toMatch(/[mM]ax_?[hH]p \* 0\.3/)
    },
  )

  it('the live route tells the app the saved HP, not the last number of the fight', () => {
    const complete = source('pvp/match/complete/route.ts')
    expect(complete).toMatch(/post_combat_hp: \{ player: attackerRestHp,/)
    expect(complete).toMatch(/current_hp: attackerRestHp,/)
  })
})
