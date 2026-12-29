import { describe, expect, it, vi } from 'vitest'

const open = vi.hoisted(() => vi.fn(async (_key: string, _user: string) => false))
vi.mock('@/lib/game/feature-flags', () => ({ isFeatureOpen: open }))
vi.mock('@/lib/game/config', () => ({
  getGameConfigs: vi.fn(async (d: Record<string, unknown>) => ({ ...d, 'courage.cap': 7 })),
  getGameConfig: vi.fn(async (_k: string, d: unknown) => d),
}))

import { COURAGE } from '@/lib/game/balance'
import { courage, courageOfMatch, courageousKind, courageRule, courageView, withCourage } from '@/lib/game/courage'

const side = (maxHp: number, hit: number) => ({ maxHp, hit })
/** How far ahead the rival is after the rule: 1 = even. */
const left = (me: { maxHp: number; hit: number }, foe: { maxHp: number; hit: number }) => {
  const c = courage(me, foe)
  return (foe.maxHp * foe.hit * c.foe) / (me.maxHp * me.hit * c.hero)
}

describe('courage', () => {
  it('gives nothing against an equal or a weaker hero', () => {
    for (const foe of [side(1000, 100), side(900, 100), side(1000, 60), side(1, 1)]) {
      const c = courage(side(1000, 100), foe)
      expect(c).toEqual({ bonus: 0, hero: 1, foe: 1 })
      expect(courageView(c)).toBeNull()
      expect(withCourage(100, 80, c)).toEqual({ heroHit: 100, foeHit: 80 })
    }
  })

  it('takes half of the lead of a stronger one, and leaves him the stronger', () => {
    // Twice as strong: the lead 2 becomes about its root, 1.41.
    const c = courage(side(1000, 100), side(1250, 160))
    expect(c.bonus).toBe(0.19)
    expect(courageView(c)).toEqual({ hero_blow: 19, foe_blow: -16 })
    expect(withCourage(100, 160, c)).toEqual({ heroHit: 119, foeHit: 134 })
    expect(left(side(1000, 100), side(1250, 160))).toBeCloseTo(Math.SQRT2, 1)
  })

  it('taking gear off never pays: the weaker he comes, the further ahead the rival stays', () => {
    const foe = side(2000, 200)
    let before = 0
    for (let power = 1; power >= 0.1; power -= 0.05) {
      const now = left(side(2000 * power, 200 * power), foe)
      expect(now).toBeGreaterThan(before)
      before = now
    }
  })

  it('stops at the cap, and a blow always lands', () => {
    expect(courage(side(10, 1), side(5000, 500)).bonus).toBe(COURAGE.CAP)
    expect(withCourage(1, 1, courage(side(10, 1), side(5000, 500)))).toEqual({ heroHit: 2, foeHit: 1 })
    expect(courage(side(10, 1), side(5000, 500), { SHARE: 0, CAP: 0.5 }).bonus).toBe(0)
    expect(courage(side(0, 0), side(0, 0)).bonus).toBe(0)
  })

  it('belongs to the duels the hero opened himself', () => {
    expect((['ranked', 'revenge', 'challenge', 'friendly', 'deed'] as const).filter(courageousKind)).toEqual(['ranked', 'revenge'])
  })

  it('is shut without its flag, and a number out of range is not taken', async () => {
    expect(await courageRule('u1')).toBeNull()
    open.mockResolvedValueOnce(true)
    expect(await courageRule('u1')).toEqual(COURAGE)
    expect(open).toHaveBeenCalledWith('courage', 'u1')
  })

  it('is read back from a stored match, old ones included', () => {
    expect(courageOfMatch({ dice: { courage: { hero_blow: 19, foe_blow: -16 } } })).toEqual({ hero_blow: 19, foe_blow: -16 })
    for (const old of [null, {}, { dice: {} }, { p1: [], p2: [] }]) expect(courageOfMatch(old)).toBeNull()
  })
})
