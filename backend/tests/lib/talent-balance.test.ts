import { readFileSync } from 'node:fs'
import { join } from 'node:path'
import { describe, expect, it, vi } from 'vitest'

vi.mock('@/lib/prisma', () => ({ prisma: {} }))
vi.mock('../../src/lib/game/config', () => ({
  getGameConfig: async (_k: string, fallback: unknown) => fallback,
  getGameConfigs: async (defaults: Record<string, unknown>) => defaults,
}))

import { N, classAverages } from '../helpers/talent-sim'

const root = join(__dirname, '../..')

describe('talent balance', () => {
  it('no live node gives cooldown reduction: dice fights have no cooldowns', () => {
    expect(N.filter((n) => n.bt === 'cooldown_reduction').map((n) => n.k)).toEqual([])
  })

  it('the migrations, the seeds and the snapshot hold the same numbers', () => {
    const sql = ['20261227b_talent_balance', '20261227d_warrior_sustain']
      .map((m) => readFileSync(join(root, `prisma/migrations/${m}/migration.sql`), 'utf8')).join('\n')
    const rows = [...sql.matchAll(/\('([\w.]+)', '(\w+)', ([\d.]+), '([^']+)'\)/g)]
    expect(rows).toHaveLength(27)
    for (const [, key, type, value, text] of rows) {
      const node = N.find((n) => n.k === key)
      expect([node?.bt, node?.v], key).toEqual([type, Number(value)])
      const seed = readFileSync(join(root, `prisma/seeds/passives-${key.split('.')[0]}-v2.sql`), 'utf8')
        .split('\n').find((line) => line.includes(`gen_random_uuid(), '${key}'`)) ?? ''
      expect(seed.includes(`'${text}'`) && new RegExp(`'${type}'::"PassiveBonusType",\\s*NULL,\\s*${value},`).test(seed), `${key} seed`).toBe(true)
    }
  })

  it('with talents on, no class runs away from the rest', async () => {
    for (const [cls, avg] of Object.entries(await classAverages(160))) {
      expect(avg, cls).toBeGreaterThan(45)
      expect(avg, cls).toBeLessThan(55)
    }
  }, 120_000)
})
