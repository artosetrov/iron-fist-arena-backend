import { Prisma } from '@prisma/client'
import { vi } from 'vitest'

/**
 * A hero, his things and his wallet in memory, behind the few Prisma calls the
 * bag makes. Enough to run the bag's own code against, places and all.
 */

export type FakeItem = {
  id: string
  catalogId: string
  itemType: string
  rarity: string
  sellPrice: number
  buyPrice: number
  setName: string | null
  itemName?: string
  itemLevel?: number
  baseStats?: Record<string, number>
  imageKey?: string | null
  imageUrl?: string | null
}

export type FakeGear = {
  id: string
  characterId: string
  itemId: string
  isEquipped: boolean
  upgradeLevel: number
  bagX: number | null
  bagY: number | null
}

export type FakeStack = { id: string; characterId: string; quantity: number; bagX: number | null; bagY: number | null }

const KINDS: Record<string, Partial<FakeItem>> = {
  ring: { itemType: 'ring', catalogId: 'ring_plain' },
  belt: { itemType: 'belt', catalogId: 'belt_plain' },
  helm: { itemType: 'helmet', catalogId: 'helm_plain' },
  plate: { itemType: 'chest', catalogId: 'chest_plain' },
  sword: { itemType: 'weapon', catalogId: 'wpn_rusty_sword' },
  dagger: { itemType: 'weapon', catalogId: 'wpn_iron_dagger' },
  hammer: { itemType: 'weapon', catalogId: 'wpn_war_hammer' },
}

export function fakeBagDb(init: { slots?: number; grid?: boolean; rows?: number; gold?: number; owner?: string } = {}) {
  let seq = 0
  const hero = {
    id: 'hero',
    userId: init.owner ?? 'me',
    inventorySlots: init.slots ?? 28,
    bagGrid: init.grid ?? false,
    bagRows: init.rows ?? 0,
    level: 10,
    shardsCommon: 0,
    shardsRare: 0,
    shardsEpic: 0,
    shardsLegendary: 0,
  }
  const user = { id: hero.userId, gold: init.gold ?? 0, notes: [] as string[] }
  const items = new Map<string, FakeItem>()
  const gear: FakeGear[] = []
  const stacks: FakeStack[] = []
  /** The account's chest: rows of `stash_items` as the withdraw route reads them. */
  const stash: Array<{ id: string; user_id: string; item_id: string; upgrade_level: number; durability: number; max_durability: number; rolled_stats: unknown }> = []
  const writes: string[] = []

  /** A catalog item of one of the named kinds (ring, belt, helm, plate, sword, dagger, hammer). */
  function item(kind: keyof typeof KINDS | string, over: Partial<FakeItem> = {}): FakeItem {
    const base = KINDS[kind] ?? { itemType: kind, catalogId: `${kind}_plain` }
    const id = `item-${(seq += 1)}`
    const made: FakeItem = {
      id,
      catalogId: base.catalogId as string,
      itemType: base.itemType as string,
      rarity: 'rare',
      sellPrice: 40,
      buyPrice: 160,
      setName: null,
      itemName: `${kind} ${id}`,
      itemLevel: 5,
      baseStats: {},
      imageKey: null,
      imageUrl: null,
      ...over,
    }
    items.set(id, made)
    return made
  }

  /** Puts a thing in the hero's hands: at a cell, at his feet (no cell), or worn. */
  function give(
    kind: keyof typeof KINDS | string,
    at: [number, number] | 'feet' | 'worn' = 'feet',
    over: Partial<FakeItem> & { upgradeLevel?: number } = {},
  ): FakeGear {
    const { upgradeLevel = 0, ...itemOver } = over
    const of = item(kind, itemOver)
    const row: FakeGear = {
      id: `gear-${(seq += 1)}`,
      characterId: hero.id,
      itemId: of.id,
      isEquipped: at === 'worn',
      upgradeLevel,
      bagX: Array.isArray(at) ? at[0] : null,
      bagY: Array.isArray(at) ? at[1] : null,
    }
    gear.push(row)
    return row
  }

  function stackOf(quantity: number, at: [number, number] | null = null): FakeStack {
    const row: FakeStack = { id: `stack-${(seq += 1)}`, characterId: hero.id, quantity, bagX: at ? at[0] : null, bagY: at ? at[1] : null }
    stacks.push(row)
    return row
  }

  const gearOut = (row: FakeGear) => ({ ...row, item: { ...(items.get(row.itemId) as FakeItem) } })
  const flat = (strings: TemplateStringsArray, values: unknown[]) => Prisma.sql(strings, ...values)

  const tx = {
    equipmentInventory: {
      findMany: vi.fn(async () => gear.map(gearOut)),
      count: vi.fn(async () => gear.length),
      create: vi.fn(async ({ data }: { data: Record<string, unknown> }) => {
        const row: FakeGear = {
          id: `gear-${(seq += 1)}`,
          characterId: hero.id,
          itemId: data.itemId as string,
          isEquipped: false,
          upgradeLevel: (data.upgradeLevel as number) ?? 0,
          bagX: (data.bagX as number | null | undefined) ?? null,
          bagY: (data.bagY as number | null | undefined) ?? null,
        }
        gear.push(row)
        writes.push('gear.create')
        return gearOut(row)
      }),
      delete: vi.fn(async ({ where }: { where: { id: string } }) => {
        const index = gear.findIndex((row) => row.id === where.id)
        if (index >= 0) gear.splice(index, 1)
        writes.push('gear.delete')
      }),
      deleteMany: vi.fn(async ({ where }: { where: { id: { in: string[] } } }) => {
        const ids = new Set(where.id.in)
        for (let index = gear.length - 1; index >= 0; index -= 1) if (ids.has(gear[index].id)) gear.splice(index, 1)
        writes.push('gear.deleteMany')
        return { count: ids.size }
      }),
    },
    consumableInventory: {
      findMany: vi.fn(async () => stacks.map((row) => ({ ...row }))),
    },
    item: {
      findUnique: vi.fn(async ({ where }: { where: { id?: string; catalogId?: string } }) =>
        [...items.values()].find((it) => it.id === where.id || (where.catalogId !== undefined && it.catalogId === where.catalogId)) ?? null),
      findMany: vi.fn(async ({ where }: { where: { id: { in: string[] } } }) =>
        [...items.values()].filter((it) => where.id.in.includes(it.id))),
    },
    character: {
      findUnique: vi.fn(async () => ({ ...hero })),
      update: vi.fn(async ({ data }: { data: Record<string, unknown> }) => {
        for (const [key, value] of Object.entries(data)) {
          const now = value && typeof value === 'object' && 'increment' in value
            ? (hero as Record<string, unknown>)[key] as number + (value as { increment: number }).increment
            : value
          ;(hero as Record<string, unknown>)[key] = now
        }
        writes.push('hero.update')
        return { ...hero }
      }),
      updateMany: vi.fn(async ({ data }: { data: Record<string, unknown> }) => {
        Object.assign(hero, data)
        writes.push('hero.updateMany')
        return { count: 1 }
      }),
    },
    stashItem: {
      delete: vi.fn(async ({ where }: { where: { id: string } }) => {
        const index = stash.findIndex((row) => row.id === where.id)
        if (index >= 0) stash.splice(index, 1)
        writes.push('stash.delete')
      }),
    },
    user: {
      findUnique: vi.fn(async () => ({ gold: user.gold, gems: 0 })),
      update: vi.fn(async ({ data }: { data: { gold?: { increment?: number; decrement?: number }; walletReason?: string } }) => {
        user.gold += data.gold?.increment ?? 0
        user.gold -= data.gold?.decrement ?? 0
        if (data.walletReason) user.notes.push(data.walletReason)
        writes.push('user.update')
        return { ...user }
      }),
    },
    $queryRaw: vi.fn(async (strings: TemplateStringsArray, ...values: unknown[]) => {
      const text = flat(strings, values).sql
      if (text.includes('FROM users')) return [{ id: user.id, gold: user.gold }]
      if (text.includes('FROM characters')) {
        if (values[0] !== hero.id) return []
        return [{ user_id: hero.userId, inventory_slots: hero.inventorySlots, bag_grid: hero.bagGrid, bag_rows: hero.bagRows }]
      }
      throw new Error(`fake db: unknown query ${text}`)
    }),
    $queryRawUnsafe: vi.fn(async (text: string, ...params: unknown[]) => {
      if (text.includes('FROM users')) return [{ id: user.id, gold: user.gold, gems: 0 }]
      if (text.includes('FROM stash_items')) return stash.filter((row) => row.id === params[0])
      if (text.includes('FROM characters')) return params[0] === hero.id ? [{ id: hero.id }] : []
      throw new Error(`fake db: unknown query ${text}`)
    }),
    $executeRaw: vi.fn(async (strings: TemplateStringsArray, ...values: unknown[]) => {
      const query = flat(strings, values)
      const table: Array<{ id: string; bagX: number | null; bagY: number | null }> | null =
        query.sql.includes('equipment_inventory') ? gear : query.sql.includes('consumable_inventory') ? stacks : null
      if (!table) throw new Error(`fake db: unknown write ${query.sql}`)
      for (let index = 0; index < query.values.length; index += 3) {
        const row = table.find((it) => it.id === query.values[index])
        if (!row) continue
        row.bagX = query.values[index + 1] as number | null
        row.bagY = query.values[index + 2] as number | null
      }
      writes.push('spots')
      return query.values.length / 3
    }),
  }

  const prisma = {
    ...tx,
    $transaction: vi.fn(async (run: (inner: typeof tx) => Promise<unknown>) => run(tx)),
  }

  /** The hero's row as a bag route gets it from `lockGridHero`. */
  const locked = () => ({ userId: hero.userId, inventorySlots: hero.inventorySlots, bagGrid: hero.bagGrid, bagRows: hero.bagRows })

  /** No two things share a cell and none sticks out. Returns the cells taken. */
  function taken(): number {
    const cells = new Set<string>()
    const sizes: Record<string, [number, number]> = {
      ring: [1, 1], amulet: [1, 1], necklace: [1, 1], relic: [1, 1], belt: [2, 1], helmet: [2, 2], gloves: [2, 2],
      legs: [2, 2], boots: [2, 2], accessory: [2, 2], chest: [2, 3],
    }
    const put = (x: number, y: number, w: number, h: number, id: string) => {
      if (x < 0 || y < 0 || x + w > 6 || y + h > hero.bagRows) throw new Error(`${id} sticks out of the bag`)
      for (let row = y; row < y + h; row += 1) {
        for (let col = x; col < x + w; col += 1) {
          if (cells.has(`${col},${row}`)) throw new Error(`${id} stands on a taken cell ${col},${row}`)
          cells.add(`${col},${row}`)
        }
      }
    }
    for (const row of gear) {
      if (row.bagX === null || row.bagY === null) continue
      const it = items.get(row.itemId) as FakeItem
      const size = it.itemType === 'weapon'
        ? (it.catalogId === 'wpn_war_hammer' ? [2, 3] : it.catalogId === 'wpn_iron_dagger' ? [1, 2] : [1, 3])
        : sizes[it.itemType] ?? [1, 1]
      put(row.bagX, row.bagY, size[0], size[1], row.id)
    }
    for (const row of stacks) if (row.bagX !== null && row.bagY !== null) put(row.bagX, row.bagY, 1, 1, row.id)
    return cells.size
  }

  return { hero, user, items, gear, stacks, stash, writes, tx, prisma, item, give, stackOf, locked, taken }
}
