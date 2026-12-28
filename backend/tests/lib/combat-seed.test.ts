import { beforeEach, describe, expect, it, vi } from 'vitest'

async function withSecret(secret: string) {
  vi.resetModules()
  vi.stubEnv('COMBAT_SEED_SECRET', secret)
  return (await import('@/lib/game/combat-seed')).deriveCombatSeed
}

describe('the seeds of a fight', () => {
  beforeEach(() => vi.unstubAllEnvs())

  it('are the same for the same roll, and a 32-bit number', async () => {
    const seed = await withSecret('one')
    expect(seed('match', 3, 'roll')).toBe(seed('match', 3, 'roll'))
    for (let round = 0; round < 50; round++) {
      const n = seed('match', round, 'roll')
      expect(n === (n | 0)).toBe(true)
    }
  })

  it('differ by match, round, salt and secret', async () => {
    const one = await withSecret('one')
    const seen = [one('a', 1, 'roll'), one('b', 1, 'roll'), one('a', 2, 'roll'), one('a', 1, 'resolve')]
    const two = await withSecret('two')
    seen.push(two('a', 1, 'roll'))
    expect(new Set(seen).size).toBe(seen.length)
  })

  it('are the head of an HMAC-SHA256 keyed with the secret', async () => {
    // printf 'match:1:roll' | openssl dgst -sha256 -hmac one
    expect((await withSecret('one'))('match', 1, 'roll')).toBe(0x4421478c | 0)
  })
})
