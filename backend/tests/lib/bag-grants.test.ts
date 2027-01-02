import type { Prisma } from '@prisma/client'
import { describe, expect, it, vi } from 'vitest'
import { fakeBagDb } from '../helpers/bag-db'

// Everything that gives a hero a thing, for a hero ON the grid. Off the grid
// these paths are what they were, and the tests that were there still say so.

vi.mock('@/lib/prisma', () => ({ prisma: {} }))

import { BAG } from '@/lib/game/balance'
import { putCatalogItem } from '@/lib/game/dungeon-loot'
import { claimPreviewedLoot, type PreviewedLoot } from '@/lib/game/loot'
import { grantRewardEntries } from '@/lib/game/reward-grants'

type Fake = ReturnType<typeof fakeBagDb>
const asTx = (db: Fake) => db.tx as unknown as Prisma.TransactionClient

/** Eighteen cells of swords: a bag of three rows with no cell left. */
function fullBag() {
  const db = fakeBagDb({ grid: true, rows: 3 })
  for (let col = 0; col < 6; col += 1) db.give('sword', [col, 0])
  return db
}

const found = (db: Fake, kind: string): PreviewedLoot => {
  const item = db.item(kind)
  return {
    kind: 'item',
    catalogItemId: item.id,
    name: item.itemName as string,
    itemType: item.itemType,
    rarity: 'rare',
    itemLevel: 5,
    baseStats: {},
    rolledStats: {},
    imageKey: null,
    imageUrl: null,
    sellPrice: item.sellPrice,
  }
}

describe('the Descent\'s bag, claimed', () => {
  it('each find gets cells of its own', async () => {
    const db = fakeBagDb({ grid: true, rows: 5 })
    const granted = await claimPreviewedLoot(asTx(db), 'hero', [found(db, 'helm'), found(db, 'plate'), found(db, 'ring')])
    expect(granted.map((item) => item.no_room)).toEqual([undefined, undefined, undefined])
    expect(db.gear.map((row) => [row.bagX, row.bagY])).toEqual([[0, 0], [2, 0], [4, 0]])
    db.taken()
  })

  it('with no room they wait at the feet, a few of them; past that a find is a shard, as a full bag made it', async () => {
    const db = fullBag()
    const finds = Array.from({ length: BAG.LOOSE_MAX + 2 }, () => found(db, 'helm'))
    const granted = await claimPreviewedLoot(asTx(db), 'hero', finds)
    const kept = granted.filter((item) => !item.shard)
    expect(kept.length).toBe(BAG.LOOSE_MAX)
    expect(kept.every((item) => item.no_room === true)).toBe(true)
    expect(granted.filter((item) => item.shard).length).toBe(2)
    expect(db.hero.shardsRare).toBe(2)
    expect(db.gear.filter((row) => row.bagX === null).length).toBe(BAG.LOOSE_MAX)
  })

  it('a ring still goes in where a helmet waits outside', async () => {
    const db = fakeBagDb({ grid: true, rows: 3 })
    for (let col = 0; col < 5; col += 1) db.give('sword', [col, 0])
    const granted = await claimPreviewedLoot(asTx(db), 'hero', [found(db, 'helm'), found(db, 'ring')])
    expect(granted.map((item) => item.no_room ?? false)).toEqual([true, false])
    expect(db.gear.slice(-2).map((row) => [row.bagX, row.bagY])).toEqual([[null, null], [5, 0]])
  })
})

describe('a boss\'s trophy', () => {
  it('takes its cells', async () => {
    const db = fakeBagDb({ grid: true, rows: 5 })
    db.item('sword', { catalogId: 'trophy_blade' })
    const drop = await putCatalogItem(asTx(db), 'hero', 'trophy_blade')
    expect(drop?.no_room).toBeUndefined()
    expect([db.gear[0].bagX, db.gear[0].bagY]).toEqual([0, 0])
  })

  it('with no room it waits at the feet and is not made a shard', async () => {
    const db = fullBag()
    db.item('sword', { catalogId: 'trophy_blade' })
    const drop = await putCatalogItem(asTx(db), 'hero', 'trophy_blade')
    expect(drop).toMatchObject({ no_room: true, shard: null })
    expect(db.gear.length).toBe(7)
    expect(db.hero.shardsRare).toBe(0)
  })
})

describe('a reward with items in it', () => {
  const items = (db: Fake, ...kinds: string[]) => kinds.map((kind) => ({ type: 'item' as const, id: db.item(kind).id, quantity: 1 }))

  it('gives every item cells', async () => {
    const db = fakeBagDb({ grid: true, rows: 5 })
    await grantRewardEntries(asTx(db), { userId: 'me', characterId: 'hero', rewards: items(db, 'plate', 'helm'), reason: 'battle_pass' })
    expect(db.gear.map((row) => [row.bagX, row.bagY])).toEqual([[0, 0], [2, 0]])
  })

  it('gives none when one has no room', async () => {
    const db = fakeBagDb({ grid: true, rows: 3 })
    for (let col = 0; col < 5; col += 1) db.give('sword', [col, 0])
    const rewards = items(db, 'ring', 'helm')
    await expect(grantRewardEntries(asTx(db), { userId: 'me', characterId: 'hero', rewards, reason: 'battle_pass' }))
      .rejects.toThrow('INVENTORY_FULL')
    expect(db.gear.length).toBe(5)
  })

  it('gives none while gear lies at the hero\'s feet, room or not', async () => {
    const db = fakeBagDb({ grid: true, rows: 3 })
    for (let col = 0; col < 5; col += 1) db.give('sword', [col, 0])
    db.give('helm') // no room for it: it lies at his feet
    await expect(grantRewardEntries(asTx(db), { userId: 'me', characterId: 'hero', rewards: items(db, 'ring'), reason: 'battle_pass' }))
      .rejects.toThrow('INVENTORY_FULL')
  })
})
