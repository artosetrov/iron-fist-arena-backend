import { readFileSync } from 'node:fs'
import { join } from 'node:path'
import { describe, expect, it } from 'vitest'
import { staminaRefillGemCost } from '@/lib/game/balance'

/** The dear prices (ECONOMY_RULES R8.2) live in SQL run by hand: a typo there is charged to players. */
const read = (name: string) => readFileSync(join(__dirname, '../../scripts', name), 'utf8')
const on = new Map(
  [...read('dear-speedups-on.sql').matchAll(/\('([a-z_.]+)',\s+'([^']+)'/g)].map((m) => [m[1], JSON.parse(m[2])] as const),
)
const known = JSON.parse(readFileSync(join(__dirname, '../../../admin/src/lib/game-defaults.json'), 'utf8')).config as Record<string, unknown>

describe('dear speed-ups', () => {
  it('sets only keys the server reads, of the same kind', () => {
    expect(on.size).toBe(8)
    for (const [key, value] of on) {
      expect(Object.keys(known), key).toContain(key)
      expect(Array.isArray(value), key).toBe(Array.isArray(known[key]))
    }
  })

  it('charges 200 / 400 / 800 / 1,600 for the day\'s refills', () => {
    const cfg = { DAILY_CAP: 4, COST_MULTIPLIERS: on.get('stamina_refill_dr.cost_multipliers') as number[] }
    expect([0, 1, 2, 3].map((n) => staminaRefillGemCost(on.get('gem_costs.stamina_refill') as number, n, cfg))).toEqual([200, 400, 800, 1600])
  })

  it('the way back clears every key', () => {
    const off = read('dear-speedups-off.sql')
    for (const key of on.keys()) expect(off).toContain(`'${key}'`)
  })
})
