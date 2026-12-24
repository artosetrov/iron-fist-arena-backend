import { readFileSync } from 'node:fs'
import { join } from 'node:path'
import { describe, expect, it, vi } from 'vitest'
import { claimRevenge, REVENGE_USED } from '@/lib/game/revenge-claim'

const now = new Date('2026-12-24T12:00:00Z')

describe('claimRevenge', () => {
  it('lets exactly one of several parallel requests through', async () => {
    let used = false
    const updateMany = vi.fn(async () => {
      if (used) return { count: 0 }
      used = true
      return { count: 1 }
    })
    const tx = { revengeQueue: { updateMany } } as never
    const settled = await Promise.allSettled([1, 2, 3, 4].map(() => claimRevenge(tx, 'rev-1', 'char-1', now)))
    expect(settled.filter((r) => r.status === 'fulfilled')).toHaveLength(1)
    const lost = settled.find((r) => r.status === 'rejected') as PromiseRejectedResult
    expect(lost.reason.message).toBe(REVENGE_USED)
  })

  it('only takes an open entry of this hero', async () => {
    const updateMany = vi.fn(async () => ({ count: 1 }))
    await claimRevenge({ revengeQueue: { updateMany } } as never, 'rev-1', 'char-1', now)
    expect(updateMany).toHaveBeenCalledWith({
      where: { id: 'rev-1', victimId: 'char-1', isUsed: false, expiresAt: { gt: now } },
      data: { isUsed: true },
    })
  })

  it('is what every payout route uses', () => {
    for (const route of ['resolve/route.ts', 'revenge/[id]/route.ts']) {
      const source = readFileSync(join(__dirname, '../../src/app/api/pvp', route), 'utf8')
      expect(source).toContain('await claimRevenge(tx,')
      expect(source).not.toMatch(/revengeQueue\.update\(/)
    }
  })
})
