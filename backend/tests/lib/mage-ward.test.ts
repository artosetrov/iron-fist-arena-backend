import { describe, expect, it, vi } from 'vitest'
import { readFileSync } from 'node:fs'
import { join } from 'node:path'

vi.mock('@/lib/prisma', () => ({ prisma: {} }))

import { DICE } from '@/lib/game/balance'
import { createDiceState, monsterWard, previewStrike, publicView, resolveRound, WARD_NAME, type DiceState } from '@/lib/game/dice'

const HEAD = 0, CHEST = 2, LEGS = 4

/** A mage (p) hit in the head for 224 by a boss (o) while guarding the legs. */
function hitBy(ward: number, foeAtk = HEAD, guard = LEGS): { s: DiceState; strike: Record<string, unknown> } {
  const s = createDiceState({ id: 'a', name: 'a', maxHp: 1000, hit: 1, agi: 1, ward }, { id: 'b', name: 'b', maxHp: 1000, hit: 100, agi: 9, boss: true })
  s.roll = { p: { a: CHEST, d: guard }, o: { a: foeAtk, d: CHEST } }
  const ev = resolveRound(s, () => 0.5, () => 0.3)
  return { s, strike: ev.find((e) => e.t === 'strike' && e.from === 'o') as unknown as Record<string, unknown> }
}

describe('Ward against monsters', () => {
  it('takes the strike before the health does and runs out', () => {
    const { s, strike } = hitBy(100)
    expect(strike).toMatchObject({ out: 'crit', dmg: 124, runes: [WARD_NAME] })
    expect([s.p.hp, s.p.ward]).toEqual([876, 0])
  })
  it('a strike it swallows whole reads as a block and does not break the guard', () => {
    const { s, strike } = hitBy(500, LEGS, HEAD)
    expect(strike).toMatchObject({ out: 'blocked', dmg: 0, opens: false, runes: [WARD_NAME] })
    expect([s.p.hp, s.p.ward, s.p.opened]).toEqual([1000, 374, 0])
    expect(hitBy(0, LEGS, HEAD).s.p.opened).toBeGreaterThan(0)
  })
  it('a blocked strike does not touch it', () => {
    expect(hitBy(100, HEAD, HEAD).s.p.ward).toBe(100)
  })
  it('the preview and the client know what is left', () => {
    const { s } = hitBy(500)
    s.roll = { p: { a: CHEST, d: LEGS }, o: { a: HEAD, d: CHEST } }
    expect(publicView(s).p.ward).toBe(276)
    expect(publicView(s).o.ward).toBe(0)
    expect(previewStrike(s, 'o').expected).toBe(0)
    s.p.ward = 100
    expect(previewStrike(s, 'o').expected).toBe(124)
  })
  it('is a mage\'s and a rogue\'s, a share of his health, and only against monsters', () => {
    expect(monsterWard('mage', 955, DICE)).toBe(287)
    expect(monsterWard('rogue', 1000, DICE)).toBe(150)
    for (const cls of ['warrior', 'tank']) expect(monsterWard(cls, 955, DICE)).toBe(0)
    expect(monsterWard('mage', 955, { MAGE_WARD: 0, ROGUE_WARD: 0 })).toBe(0)
    const route = readFileSync(join(__dirname, '../../src/app/api/pvp/match/start/route.ts'), 'utf8')
    expect(route.match(/monsterWard\(/g)).toHaveLength(1)
    expect(route).toContain("ward: opponentType === 'dungeon_boss' || isBeast || isQuestBoss || isRush ? monsterWard(attacker.class")
  })
})
