import { describe, expect, it, vi } from 'vitest'
import { foundItems, rememberItems } from '@/lib/game/item-discoveries'

const db = (over: Record<string, unknown> = {}) => ({
  item: { findMany: vi.fn(async () => [{ catalogId: 'held' }, { catalogId: 'old' }]) },
  consumableInventory: { findMany: vi.fn(async () => [{ consumableType: 'health_potion_small' }]) },
  itemDiscovery: {
    findMany: vi.fn(async () => [{ catalogId: 'old' }, { catalogId: 'sold' }]),
    createMany: vi.fn(async () => ({ count: 1 })),
    ...over,
  },
}) as never

describe('found things', () => {
  it('are what is remembered plus what is held, and the new ones are written down', async () => {
    const d = db()
    expect([...await foundItems(d, 'u')].sort()).toEqual(['health_potion_small', 'held', 'old', 'sold'])
    const { itemDiscovery } = d as unknown as { itemDiscovery: { createMany: ReturnType<typeof vi.fn> } }
    expect(itemDiscovery.createMany).toHaveBeenCalledWith({
      data: [{ userId: 'u', catalogId: 'held' }, { userId: 'u', catalogId: 'health_potion_small' }], skipDuplicates: true,
    })
  })

  it('a missing table stops neither the sale nor the screen', async () => {
    vi.spyOn(console, 'error').mockImplementation(() => {})
    const gone = async () => { throw new Error('no table') }
    const d = db({ findMany: vi.fn(gone), createMany: vi.fn(gone) })
    await expect(rememberItems(d, 'u', ['a'])).resolves.toBeUndefined()
    expect((await foundItems(d, 'u')).has('held')).toBe(true)
  })
})
