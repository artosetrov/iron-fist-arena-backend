import type { Prisma, PrismaClient } from '@prisma/client'
import { describe, expect, it } from 'vitest'
import { BAG } from '@/lib/game/balance'
import {
  arrange,
  bagForRead,
  buyRow,
  layoutNow,
  leaveThing,
  lockGridHero,
  moveThing,
  openBag,
  sellJunk,
  sortBag,
  type BagRows,
} from '@/lib/game/bag'
import { fakeBagDb } from '../helpers/bag-db'

type Fake = ReturnType<typeof fakeBagDb>
const asTx = (db: Fake) => db.tx as unknown as Prisma.TransactionClient
const asPrisma = (db: Fake) => db.prisma as unknown as PrismaClient
const rowsOf = async (db: Fake): Promise<BagRows> => ({
  gear: (await db.tx.equipmentInventory.findMany()) as unknown as BagRows['gear'],
  stacks: await db.tx.consumableInventory.findMany(),
})

/** A wall of swords across the top three rows: eighteen cells, no gap. */
function wall(db: Fake, columns = 6) {
  for (let col = 0; col < columns; col += 1) db.give('sword', [col, 0])
}

describe('a hero off the grid: the bag counts things, as it always did', () => {
  it('asks the one question it always asked and puts nothing new in a row', async () => {
    const db = fakeBagDb({ slots: 3 })
    db.give('helm')
    db.give('helm', 'worn')
    const bag = await openBag(asTx(db), 'hero', db.hero)
    expect(db.tx.equipmentInventory.count).toHaveBeenCalledTimes(1)
    expect(db.tx.equipmentInventory.count).toHaveBeenCalledWith({ where: { characterId: 'hero' } })
    expect(db.tx.equipmentInventory.findMany).not.toHaveBeenCalled()
    expect(bag.grid).toBe(false)
    expect(bag.full).toBe(false)
    // worn things count, as before: two of three slots are taken
    expect(bag.room('chest', 'x')).toEqual({})
    expect(bag.room('ring', 'x')).toBeNull()
    expect(bag.full).toBe(true)
    expect(bag.atFeet()).toBeNull()
    expect(bag.cluttered).toBe(false)
  })

  it('a hero row read without the new columns is a hero off the grid', async () => {
    const db = fakeBagDb({ slots: 1 })
    const bag = await openBag(asTx(db), 'hero', { inventorySlots: 1 })
    expect(bag.grid).toBe(false)
    expect(bag.room('ring', 'x')).toEqual({})
    expect(bag.room('ring', 'x')).toBeNull()
  })
})

describe('a hero on the grid: the bag counts cells', () => {
  it('gives each new thing cells of its own', async () => {
    const db = fakeBagDb({ grid: true, rows: 5 })
    db.give('helm', [0, 0])
    db.give('plate', 'worn')
    const bag = await openBag(asTx(db), 'hero', db.hero)
    expect(db.tx.equipmentInventory.count).not.toHaveBeenCalled()
    expect(bag.full).toBe(false)
    expect(bag.room('chest', 'x')).toEqual({ bagX: 2, bagY: 0 })
    expect(bag.room('chest', 'x')).toEqual({ bagX: 4, bagY: 0 })
    expect(bag.room('ring', 'x')).toEqual({ bagX: 0, bagY: 2 })
  })

  it('has room for a ring where it has none for a breastplate', async () => {
    const db = fakeBagDb({ grid: true, rows: 3 })
    wall(db, 5)
    db.give('dagger', [5, 0])
    const bag = await openBag(asTx(db), 'hero', db.hero)
    expect(bag.room('chest', 'x')).toBeNull()
    expect(bag.room('ring', 'x')).toEqual({ bagX: 5, bagY: 2 })
    expect(bag.room('ring', 'x')).toBeNull()
  })

  it('lets a drop wait at the feet, a few of them, and is cluttered while one does', async () => {
    const db = fakeBagDb({ grid: true, rows: 3 })
    wall(db)
    const bag = await openBag(asTx(db), 'hero', db.hero)
    expect(bag.cluttered).toBe(false)
    for (let n = 0; n < BAG.LOOSE_MAX; n += 1) expect(bag.atFeet()).toEqual({ bagX: null, bagY: null })
    expect(bag.atFeet()).toBeNull()
    expect(bag.cluttered).toBe(true)
  })

  it('counts what already lies at the feet', async () => {
    const db = fakeBagDb({ grid: true, rows: 3 })
    wall(db)
    for (let n = 0; n < BAG.LOOSE_MAX - 1; n += 1) db.give('helm')
    const bag = await openBag(asTx(db), 'hero', db.hero)
    expect(bag.cluttered).toBe(true)
    expect(bag.atFeet()).not.toBeNull()
    expect(bag.atFeet()).toBeNull()
  })

  it('a thing granted a moment ago with no place keeps the cells the next read will give it', async () => {
    const db = fakeBagDb({ grid: true, rows: 3 })
    wall(db, 4)
    db.give('helm') // fits at 4,0 and will be put there
    const bag = await openBag(asTx(db), 'hero', db.hero)
    expect(bag.cluttered).toBe(false)
    expect(bag.room('helmet', 'x')).toBeNull()
    expect(bag.room('belt', 'x')).toEqual({ bagX: 4, bagY: 2 })
  })
})

describe('coming onto the grid', () => {
  it('a new hero gets five rows and his things packed', async () => {
    const db = fakeBagDb({ slots: 28 })
    db.give('helm')
    db.give('sword')
    db.give('ring')
    db.give('plate', 'worn')
    db.stackOf(3)
    const result = await arrange(asTx(db), 'hero', db.locked())
    expect(result.rows).toBe(5)
    expect(db.hero.bagGrid).toBe(true)
    expect(db.hero.bagRows).toBe(5)
    expect(db.gear.filter((row) => !row.isEquipped).every((row) => row.bagX !== null)).toBe(true)
    expect(db.gear.find((row) => row.isEquipped)?.bagX).toBeNull()
    expect(db.stacks[0].bagX).not.toBeNull()
    expect(db.taken()).toBe(4 + 3 + 1 + 1)
  })

  it('two rows for every +10 slots he had bought', async () => {
    const db = fakeBagDb({ slots: 48 })
    expect((await arrange(asTx(db), 'hero', db.locked())).rows).toBe(9)
  })

  it('nothing of his is left out: a pile too big for his rows gets the rows it needs', async () => {
    const db = fakeBagDb({ slots: 28 })
    for (let n = 0; n < 20; n += 1) db.give('plate')
    const result = await arrange(asTx(db), 'hero', db.locked())
    expect(result.rows).toBe(21) // 20 breastplates, three to a band of three rows: seven bands
    expect(db.gear.every((row) => row.bagX !== null)).toBe(true)
    expect(db.taken()).toBe(120)
    const layout = await layoutNow(asTx(db), 'hero', result.rows)
    expect(layout.bag.loose).toEqual([])
    expect(layout.bag.nextRowPrice).toBeNull()
  })

  it('the second time nothing that stands is moved and no row is given', async () => {
    const db = fakeBagDb({ grid: true, rows: 5 })
    const helm = db.give('helm', [4, 3])
    const ring = db.give('ring')
    const result = await arrange(asTx(db), 'hero', db.locked())
    expect(result.rows).toBe(5)
    expect([helm.bagX, helm.bagY]).toEqual([4, 3])
    expect([ring.bagX, ring.bagY]).toEqual([0, 0])
    expect(db.tx.character.update).not.toHaveBeenCalled()
  })

  it('a worn thing and an emptied stack give their cells back', async () => {
    const db = fakeBagDb({ grid: true, rows: 5 })
    const worn = db.give('helm', 'worn')
    worn.bagX = 0
    worn.bagY = 0
    const empty = db.stackOf(0, [5, 0])
    const full = db.stackOf(2, [4, 0])
    await arrange(asTx(db), 'hero', db.locked())
    expect([worn.bagX, worn.bagY]).toEqual([null, null])
    expect([empty.bagX, empty.bagY]).toEqual([null, null])
    expect([full.bagX, full.bagY]).toEqual([4, 0])
  })
})

describe('the inventory read', () => {
  it('a hero off the grid with the flag shut: no query, no write, no bag', async () => {
    const db = fakeBagDb()
    db.give('helm')
    const rows = await rowsOf(db)
    db.tx.equipmentInventory.findMany.mockClear()
    expect(await bagForRead(asPrisma(db), 'hero', db.hero, rows, false)).toBeNull()
    expect(db.writes).toEqual([])
    expect(db.prisma.$transaction).not.toHaveBeenCalled()
    expect(db.tx.equipmentInventory.findMany).not.toHaveBeenCalled()
  })

  it('the flag opened and an app that draws a grid: he comes onto it', async () => {
    const db = fakeBagDb()
    db.give('helm')
    const answer = await bagForRead(asPrisma(db), 'hero', db.hero, await rowsOf(db), true)
    expect(answer?.changed).toBe(true)
    expect(answer?.view).toMatchObject({ cols: 6, rows: 5, maxRows: 12, nextRowPrice: 2000, looseMax: BAG.LOOSE_MAX, loose: [] })
    expect(db.hero.bagGrid).toBe(true)
    expect(db.gear[0].bagX).toBe(0)
  })

  it('the flag shut again: he is taken off it, his places and rows kept for the day it opens', async () => {
    const db = fakeBagDb({ grid: true, rows: 7 })
    db.give('helm', [2, 2])
    expect(await bagForRead(asPrisma(db), 'hero', db.hero, await rowsOf(db), false)).toBeNull()
    expect(db.hero.bagGrid).toBe(false)
    expect(db.hero.bagRows).toBe(7)
    expect([db.gear[0].bagX, db.gear[0].bagY]).toEqual([2, 2])
    // and back: the rows he had, the place it had, nothing packed anew
    const answer = await bagForRead(asPrisma(db), 'hero', db.hero, await rowsOf(db), true)
    expect(answer?.view.rows).toBe(7)
    expect([db.gear[0].bagX, db.gear[0].bagY]).toEqual([2, 2])
    expect(db.hero.bagGrid).toBe(true)
  })

  it('a bag in order costs no transaction and no write', async () => {
    const db = fakeBagDb({ grid: true, rows: 5 })
    db.give('helm', [0, 0])
    db.give('plate', 'worn')
    db.stackOf(2, [5, 4])
    const answer = await bagForRead(asPrisma(db), 'hero', db.hero, await rowsOf(db))
    expect(answer).toMatchObject({ changed: false, view: { rows: 5, loose: [] } })
    expect(db.prisma.$transaction).not.toHaveBeenCalled()
    expect(db.writes).toEqual([])
  })

  it('a thing taken off the hero finds a place on the next read (equip and unequip pass no flag)', async () => {
    const db = fakeBagDb({ grid: true, rows: 5 })
    db.give('helm', [0, 0])
    const off = db.give('plate') // just unequipped: no cell yet
    const answer = await bagForRead(asPrisma(db), 'hero', db.hero, await rowsOf(db))
    expect(answer?.changed).toBe(true)
    expect([off.bagX, off.bagY]).toEqual([2, 0])
  })

  it('what fits nowhere is named with what would let it in, and is not asked about twice a read', async () => {
    const db = fakeBagDb({ grid: true, rows: 3 })
    wall(db)
    const helm = db.give('helm')
    const answer = await bagForRead(asPrisma(db), 'hero', db.hero, await rowsOf(db))
    expect(answer?.changed).toBe(false)
    expect(answer?.view.loose).toEqual([{ id: helm.id, repack: false, junk: null }])
    expect(db.prisma.$transaction).not.toHaveBeenCalled()
  })
})

describe('moving a thing', () => {
  it('puts it where it was dropped and moves nothing else', async () => {
    const db = fakeBagDb({ grid: true, rows: 5 })
    const helm = db.give('helm', [0, 0])
    const sword = db.give('sword', [3, 0])
    const layout = await moveThing(asTx(db), 'hero', db.locked(), { id: helm.id, x: 4, y: 3 })
    expect([helm.bagX, helm.bagY]).toEqual([4, 3])
    expect([sword.bagX, sword.bagY]).toEqual([3, 0])
    expect(layout.gear).toContainEqual({ id: helm.id, x: 4, y: 3 })
    db.taken()
  })

  it('refuses a taken cell, a cell outside the bag and half a cell', async () => {
    const db = fakeBagDb({ grid: true, rows: 5 })
    const helm = db.give('helm', [0, 0])
    db.give('sword', [3, 0])
    const move = (x: unknown, y: unknown) => moveThing(asTx(db), 'hero', db.locked(), { id: helm.id, x, y })
    await expect(move(2, 0)).rejects.toThrow('NO_FIT')
    await expect(move(5, 0)).rejects.toThrow('NO_FIT')
    await expect(move(0, 4)).rejects.toThrow('NO_FIT')
    await expect(move(-1, 0)).rejects.toThrow('NO_FIT')
    await expect(move(0.5, 0)).rejects.toThrow('BAD_REQUEST')
    await expect(move('1', 0)).rejects.toThrow('BAD_REQUEST')
    expect([helm.bagX, helm.bagY]).toEqual([0, 0])
  })

  it('knows no worn thing, no thing of another kind and no stranger', async () => {
    const db = fakeBagDb({ grid: true, rows: 5 })
    const worn = db.give('helm', 'worn')
    const stack = db.stackOf(2, [0, 0])
    await expect(moveThing(asTx(db), 'hero', db.locked(), { id: worn.id, x: 0, y: 2 })).rejects.toThrow('THING_NOT_FOUND')
    await expect(moveThing(asTx(db), 'hero', db.locked(), { id: stack.id, x: 1, y: 0 })).rejects.toThrow('THING_NOT_FOUND')
    await expect(moveThing(asTx(db), 'hero', db.locked(), { id: 'nobody', x: 1, y: 0 })).rejects.toThrow('THING_NOT_FOUND')
    await moveThing(asTx(db), 'hero', db.locked(), { id: stack.id, kind: 'stack', x: 1, y: 0 })
    expect([stack.bagX, stack.bagY]).toEqual([1, 0])
  })

  it('takes a thing from the feet into the bag', async () => {
    const db = fakeBagDb({ grid: true, rows: 5 })
    const ring = db.give('ring')
    const layout = await moveThing(asTx(db), 'hero', db.locked(), { id: ring.id, x: 5, y: 4 })
    expect([ring.bagX, ring.bagY]).toEqual([5, 4])
    expect(layout.bag.loose).toEqual([])
  })
})

describe('the Sort button', () => {
  it('packs the bag and takes in what lay at the feet', async () => {
    const db = fakeBagDb({ grid: true, rows: 3 })
    for (let col = 0; col < 6; col += 1) db.give('dagger', [col, col % 2])
    const belt = db.give('belt')
    expect((await layoutNow(asTx(db), 'hero', 3)).bag.loose).toEqual([{ id: belt.id, repack: true, junk: null }])
    const layout = await sortBag(asTx(db), 'hero', db.locked())
    expect(layout.bag.loose).toEqual([])
    expect(belt.bagX).not.toBeNull()
    expect(db.taken()).toBe(14)
  })
})

describe('buying a row', () => {
  it('costs what the ladder says and is written in the wallet as bag space', async () => {
    const db = fakeBagDb({ grid: true, rows: 5, gold: 6000 })
    const first = await buyRow(asTx(db), 'hero', db.locked())
    expect(first).toMatchObject({ gold: 4000, paid: 2000, bag: { rows: 6, nextRowPrice: 3000 } })
    const second = await buyRow(asTx(db), 'hero', db.locked())
    expect(second).toMatchObject({ gold: 1000, paid: 3000, bag: { rows: 7, nextRowPrice: 4500 } })
    expect(db.user.notes).toEqual(['inventory_slots', 'inventory_slots'])
    await expect(buyRow(asTx(db), 'hero', db.locked())).rejects.toThrow('NOT_ENOUGH_GOLD')
    expect(db.hero.bagRows).toBe(7)
    expect(db.user.gold).toBe(1000)
  })

  it('stops at twelve rows, and a bag that came bigger buys none', async () => {
    const db = fakeBagDb({ grid: true, rows: 11, gold: 100000 })
    expect(await buyRow(asTx(db), 'hero', db.locked())).toMatchObject({ paid: 16000, bag: { rows: 12, nextRowPrice: null } })
    await expect(buyRow(asTx(db), 'hero', db.locked())).rejects.toThrow('MAX_ROWS')
    const big = fakeBagDb({ grid: true, rows: 20, gold: 100000 })
    await expect(buyRow(asTx(big), 'hero', big.locked())).rejects.toThrow('MAX_ROWS')
    expect(big.user.gold).toBe(100000)
  })

  it('what lay at the feet goes into the new row', async () => {
    const db = fakeBagDb({ grid: true, rows: 3, gold: 2000 })
    wall(db)
    const belt = db.give('belt')
    const layout = await buyRow(asTx(db), 'hero', db.locked())
    expect([belt.bagX, belt.bagY]).toEqual([0, 3])
    expect(layout.bag.loose).toEqual([])
  })
})

describe('selling junk', () => {
  it('sells the plain commons that stand in the bag, at their usual price, and nothing else', async () => {
    const db = fakeBagDb({ grid: true, rows: 5, gold: 10 })
    db.give('dagger', [0, 0], { rarity: 'common', sellPrice: 20 })
    db.give('ring', [1, 0], { rarity: 'common', sellPrice: 15 })
    const kept = [
      db.give('ring', [2, 0], { rarity: 'uncommon' }),
      db.give('ring', [3, 0], { rarity: 'common', upgradeLevel: 1 }),
      db.give('ring', [4, 0], { rarity: 'common', setName: 'Wolf' }),
      // a boss's trophy: common, but never sold in the shop
      db.give('sword', [5, 0], { rarity: 'common', buyPrice: 0, catalogId: 'trophy_rusty_blade' }),
      db.give('ring', 'worn', { rarity: 'common' }),
    ]
    const sold = await sellJunk(asTx(db), 'hero', db.locked())
    expect(sold).toMatchObject({ sold: 2, soldFor: 35, gold: 45 })
    expect(sold.catalogIds.sort()).toEqual(['ring_plain', 'wpn_iron_dagger'])
    expect(db.gear.map((row) => row.id).sort()).toEqual(kept.map((row) => row.id).sort())
    expect(db.user.notes).toEqual(['sell_item'])
  })

  it('lets in what lay at the feet, packing the bag when the freed cells are apart', async () => {
    const db = fakeBagDb({ grid: true, rows: 3 })
    const junkA = db.give('sword', [0, 0], { rarity: 'common' })
    db.give('sword', [1, 0])
    db.give('sword', [2, 0])
    const junkB = db.give('sword', [3, 0], { rarity: 'common' })
    db.give('sword', [4, 0])
    db.give('sword', [5, 0])
    const helm = db.give('helm')
    const before = await layoutNow(asTx(db), 'hero', 3)
    expect(before.bag.loose).toEqual([{ id: helm.id, repack: false, junk: { count: 2, gold: 80 } }])
    const sold = await sellJunk(asTx(db), 'hero', db.locked())
    expect(sold.bag.loose).toEqual([])
    expect(helm.bagX).not.toBeNull()
    expect(db.gear.some((row) => row.id === junkA.id || row.id === junkB.id)).toBe(false)
    expect(db.taken()).toBe(4 * 3 + 4)
  })

  it('does not sell a thing at the feet, and says so when there is nothing to sell', async () => {
    const db = fakeBagDb({ grid: true, rows: 3 })
    wall(db)
    db.give('helm', 'feet', { rarity: 'common' })
    await expect(sellJunk(asTx(db), 'hero', db.locked())).rejects.toThrow('NO_JUNK')
    expect(db.gear.length).toBe(7)
  })
})

describe('leaving a thing', () => {
  it('gives it up for the shard a full bag would have made of it', async () => {
    const db = fakeBagDb({ grid: true, rows: 3 })
    wall(db)
    const helm = db.give('helm', 'feet', { rarity: 'uncommon', catalogId: 'helm_of_test' })
    const left = await leaveThing(asTx(db), 'hero', db.locked(), helm.id)
    expect(left).toMatchObject({ shard: { tier: 'common', amount: 1 }, catalogId: 'helm_of_test', bag: { loose: [] } })
    expect(db.hero.shardsCommon).toBe(1)
    expect(db.gear.some((row) => row.id === helm.id)).toBe(false)
    const epic = db.give('helm', 'feet', { rarity: 'epic' })
    await leaveThing(asTx(db), 'hero', db.locked(), epic.id)
    expect(db.hero.shardsEpic).toBe(1)
  })

  it('only what has no place and can find none', async () => {
    const db = fakeBagDb({ grid: true, rows: 5 })
    const standing = db.give('helm', [0, 0])
    const justCame = db.give('ring') // no cell yet, but there is room for it
    const worn = db.give('plate', 'worn')
    await expect(leaveThing(asTx(db), 'hero', db.locked(), standing.id)).rejects.toThrow('NOT_AT_FEET')
    await expect(leaveThing(asTx(db), 'hero', db.locked(), justCame.id)).rejects.toThrow('NOT_AT_FEET')
    await expect(leaveThing(asTx(db), 'hero', db.locked(), worn.id)).rejects.toThrow('THING_NOT_FOUND')
    await expect(leaveThing(asTx(db), 'hero', db.locked(), 42)).rejects.toThrow('BAD_REQUEST')
    expect(db.gear.length).toBe(3)
    expect(db.hero.shardsCommon + db.hero.shardsRare).toBe(0)
  })
})

describe('whose bag it is', () => {
  it('the routes of the grid open only the caller\'s hero, and only on the grid', async () => {
    const mine = fakeBagDb({ grid: true, rows: 5 })
    expect(await lockGridHero(asTx(mine), 'hero', 'me')).toMatchObject({ bagRows: 5 })
    await expect(lockGridHero(asTx(mine), 'hero', 'thief')).rejects.toThrow('FORBIDDEN')
    await expect(lockGridHero(asTx(mine), 'nobody', 'me')).rejects.toThrow('NOT_FOUND')
    const off = fakeBagDb({ grid: false })
    await expect(lockGridHero(asTx(off), 'hero', 'me')).rejects.toThrow('BAG_OFF')
  })
})
