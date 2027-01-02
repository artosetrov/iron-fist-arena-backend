/**
 * The bag as a grid, with the database (flag `bag_grid`). The rules of the
 * cells are in `bag-grid.ts`; this file reads the hero's things, finds them
 * places and writes the places down.
 *
 * Two kinds of hero:
 *  - off the grid (`characters.bag_grid` false, every hero until the flag is
 *    opened for him): room is counted in things against `inventory_slots`,
 *    exactly as before. `openBag` then asks the same one question it always did.
 *  - on the grid: room is cells. A thing that found none lies "at his feet":
 *    an `equipment_inventory` row with no `bag_x`/`bag_y`. It is his, it is
 *    lost only if he says so, and while gear lies there nothing new is bought,
 *    claimed or taken from the chest.
 *
 * Only the inventory read moves a hero onto the grid or off it, because only
 * there is it known what the flag says and whether the app can draw a grid.
 * Everything that gives him a thing reads `bag_grid` from his own row, inside
 * its transaction: no flag is read while a transaction is open.
 */
import { Prisma, type PrismaClient } from '@prisma/client'
import { BAG, salePrice } from './balance'
import { walletNote } from '@/lib/wallet-ledger'
import {
  STACK_FOOTPRINT,
  firstFit,
  fitsAt,
  footprintOf,
  keyOf,
  rowPrice,
  rowsAtStart,
  rowsToHold,
  settle,
  tidy,
  waysIn,
  type BagChange,
  type BagThing,
  type Settled,
} from './bag-grid'

type Db = PrismaClient | Prisma.TransactionClient
type Tx = Prisma.TransactionClient

/** The flag that lets a hero onto the grid. Off, missing or aimed at others: he stays off. */
export const BAG_FLAG = 'bag_grid'

/** The hero's columns the bag reads. A row read without the two new ones is a hero off the grid. */
export type BagHero = { inventorySlots: number; bagGrid?: boolean | null; bagRows?: number | null }

/** Fields for `equipmentInventory.create`: none off the grid, the cell (or no cell) on it. */
export type BagSpot = { bagX?: number | null; bagY?: number | null }

type GearRow = {
  id: string
  isEquipped: boolean
  upgradeLevel: number
  bagX: number | null
  bagY: number | null
  item: { itemType: string; catalogId: string; rarity: string; sellPrice: number; buyPrice: number; setName: string | null }
}
type StackRow = { id: string; quantity: number; bagX: number | null; bagY: number | null }
export type BagRows = { gear: readonly GearRow[]; stacks: readonly StackRow[] }

const GEAR_SELECT = {
  id: true,
  isEquipped: true,
  upgradeLevel: true,
  bagX: true,
  bagY: true,
  item: { select: { itemType: true, catalogId: true, rarity: true, sellPrice: true, buyPrice: true, setName: true } },
} as const
const STACK_SELECT = { id: true, quantity: true, bagX: true, bagY: true } as const

async function readRows(db: Db, characterId: string): Promise<BagRows> {
  const [gear, stacks] = await Promise.all([
    db.equipmentInventory.findMany({ where: { characterId }, select: GEAR_SELECT }),
    db.consumableInventory.findMany({ where: { characterId }, select: STACK_SELECT }),
  ])
  return { gear, stacks }
}

/** What takes cells: gear that is not worn, and stacks with something in them. */
function thingsOf(rows: BagRows): BagThing[] {
  const things: BagThing[] = []
  for (const row of rows.gear) {
    if (row.isEquipped) continue
    things.push({ id: row.id, kind: 'gear', ...footprintOf(row.item.itemType, row.item.catalogId), x: row.bagX, y: row.bagY })
  }
  for (const row of rows.stacks) {
    if (row.quantity <= 0) continue
    things.push({ id: row.id, kind: 'stack', ...STACK_FOOTPRINT, x: row.bagX, y: row.bagY })
  }
  return things
}

/** Worn gear and emptied stacks that still hold a cell: the cell is given back. */
function strays(rows: BagRows): BagChange[] {
  const out: BagChange[] = []
  for (const row of rows.gear) {
    if (row.isEquipped && (row.bagX !== null || row.bagY !== null)) out.push({ id: row.id, kind: 'gear', x: null, y: null })
  }
  for (const row of rows.stacks) {
    if (row.quantity <= 0 && (row.bagX !== null || row.bagY !== null)) out.push({ id: row.id, kind: 'stack', x: null, y: null })
  }
  return out
}

/**
 * What "Sell Junk" sells: common, never upgraded, of no set, and sold in the
 * shop, so it can be had again. A boss's trophy has no shop price (`buy_price`
 * 0, migration 20261224_dungeon_trophies) and is never junk, common or not.
 * Only what stands in the bag: a thing at the hero's feet is not sold unasked.
 */
function isJunk(row: GearRow): boolean {
  return !row.isEquipped && row.item.rarity === 'common' && row.upgradeLevel === 0 && !row.item.setName
    && row.item.buyPrice > 0 && row.bagX !== null && row.bagY !== null
}

// --- For everything that gives the hero a thing -------------------------------

/**
 * The hero's bag, open for the length of one grant. Off the grid it counts
 * things; on the grid it finds cells. Each `room` taken is remembered, so
 * several things can be put in one after another.
 */
export class OpenBag {
  constructor(
    /** True when this hero's room is counted in cells. */
    readonly grid: boolean,
    private used: number,
    private readonly slots: number,
    private readonly things: BagThing[],
    private readonly rows: number,
    private looseGear: number,
  ) {}

  /** A place for one more piece of gear: fields for its row. Null when there is none. */
  room(itemType: string, catalogId: string): BagSpot | null {
    if (!this.grid) {
      if (this.used >= this.slots) return null
      this.used += 1
      return {}
    }
    const size = footprintOf(itemType, catalogId)
    const spot = firstFit(this.things, this.rows, size)
    if (!spot) return null
    this.things.push({ id: `new-${this.things.length}`, kind: 'gear', ...size, ...spot })
    return { bagX: spot.x, bagY: spot.y }
  }

  /**
   * For a drop that found no room: it waits at the hero's feet instead of
   * turning into a shard. Null off the grid and when enough lies there already.
   */
  atFeet(): BagSpot | null {
    if (!this.grid || this.looseGear >= BAG.LOOSE_MAX) return null
    this.looseGear += 1
    return { bagX: null, bagY: null }
  }

  /** Off the grid: no slot is left. On the grid a thing's own size decides, so this is false. */
  get full(): boolean {
    return !this.grid && this.used >= this.slots
  }

  /** Gear lies at the hero's feet: nothing is bought, claimed or taken from the chest until it is dealt with. */
  get cluttered(): boolean {
    return this.grid && this.looseGear > 0
  }
}

/** Opens the hero's bag. One query off the grid (the count it always was), two on it. */
export async function openBag(db: Db, characterId: string, hero: BagHero): Promise<OpenBag> {
  if (!hero.bagGrid) {
    const used = await db.equipmentInventory.count({ where: { characterId } })
    return new OpenBag(false, used, hero.inventorySlots, [], 0, 0)
  }
  const rows = hero.bagRows ?? 0
  const things = thingsOf(await readRows(db, characterId))
  const { spots, loose } = settle(things, rows)
  const standing = things
    .map((thing) => ({ thing, spot: spots.get(keyOf(thing)) ?? null }))
    .filter((entry) => entry.spot !== null)
    .map(({ thing, spot }) => ({ ...thing, x: spot!.x, y: spot!.y }))
  // `settle` only plans: what it placed here is not written, the next read writes it.
  return new OpenBag(true, 0, 0, standing, rows, loose.filter((thing) => thing.kind === 'gear').length)
}

// --- What the app is told ------------------------------------------------------

export type BagView = {
  cols: number
  rows: number
  /** The last row that is sold. */
  maxRows: number
  /** Gold for the next row; null when no more are sold. */
  nextRowPrice: number | null
  /** How many drops may wait at the hero's feet. */
  looseMax: number
  /** Gear with no place, and what would let each in. */
  loose: Array<{ id: string; repack: boolean; junk: { count: number; gold: number } | null }>
}

function viewOf(rows: number, data: BagRows): BagView {
  const things = thingsOf(data)
  const junkRows = data.gear.filter(isJunk)
  const junkKeys = new Set(junkRows.map((row) => keyOf({ id: row.id, kind: 'gear' })))
  const junkGold = junkRows.reduce((sum, row) => sum + salePrice(row.item.sellPrice, 0), 0)
  const { loose } = settle(things, rows)
  return {
    cols: BAG.COLS,
    rows,
    maxRows: BAG.MAX_ROWS,
    nextRowPrice: rowPrice(rows),
    looseMax: BAG.LOOSE_MAX,
    loose: loose
      .filter((thing) => thing.kind === 'gear')
      .map((thing) => {
        const ways = waysIn(things, rows, thing, junkKeys)
        return {
          id: thing.id,
          repack: ways.repack,
          junk: ways.junk ? { count: junkRows.length, gold: junkGold } : null,
        }
      }),
  }
}

async function writeSpots(tx: Tx, changes: readonly BagChange[]): Promise<void> {
  const gear = changes.filter((change) => change.kind === 'gear')
  const stacks = changes.filter((change) => change.kind === 'stack')
  const values = (list: readonly BagChange[]) =>
    Prisma.join(list.map((change) => Prisma.sql`(${change.id}, ${change.x}::int, ${change.y}::int)`))
  if (gear.length > 0) {
    await tx.$executeRaw`
      UPDATE equipment_inventory AS e SET bag_x = v.x, bag_y = v.y
      FROM (VALUES ${values(gear)}) AS v(id, x, y) WHERE e.id = v.id`
  }
  if (stacks.length > 0) {
    await tx.$executeRaw`
      UPDATE consumable_inventory AS c SET bag_x = v.x, bag_y = v.y
      FROM (VALUES ${values(stacks)}) AS v(id, x, y) WHERE c.id = v.id`
  }
}

export type LockedHero = { userId: string; inventorySlots: number; bagGrid: boolean; bagRows: number }

/** The hero's row, locked for the length of the transaction: one bag is arranged by one request at a time. */
export async function lockHero(tx: Tx, characterId: string): Promise<LockedHero | null> {
  const [row] = await tx.$queryRaw<Array<{ user_id: string; inventory_slots: number; bag_grid: boolean; bag_rows: number }>>`
    SELECT user_id, inventory_slots, bag_grid, bag_rows FROM characters WHERE id = ${characterId} FOR UPDATE`
  if (!row) return null
  return { userId: row.user_id, inventorySlots: row.inventory_slots, bagGrid: row.bag_grid, bagRows: row.bag_rows }
}

/** The same, for a route of the grid: the caller's hero, and on the grid. */
export async function lockGridHero(tx: Tx, characterId: string, userId: string): Promise<LockedHero> {
  const hero = await lockHero(tx, characterId)
  if (!hero) throw new Error('NOT_FOUND')
  if (hero.userId !== userId) throw new Error('FORBIDDEN')
  if (!hero.bagGrid) throw new Error('BAG_OFF')
  return hero
}

/**
 * Puts the bag in order and writes it down. `tidy` packs everything anew (the
 * Sort button); otherwise nothing that stands is moved. A hero who comes onto
 * the grid for the first time gets his rows and everything packed, and as many
 * more rows as it takes for nothing of his to be left out.
 * The hero's row must be locked by the caller.
 */
export async function arrange(
  tx: Tx,
  characterId: string,
  hero: LockedHero,
  how: 'settle' | 'tidy' = 'settle',
): Promise<{ rows: number; data: BagRows; changed: boolean }> {
  const data = await readRows(tx, characterId)
  const things = thingsOf(data)
  const first = hero.bagRows <= 0
  const rows = first ? Math.max(rowsAtStart(hero.inventorySlots), rowsToHold(things)) : hero.bagRows
  const result: Settled = first || how === 'tidy' ? tidy(things, rows) : settle(things, rows)
  const changes = [...result.changes, ...strays(data)]
  await writeSpots(tx, changes)
  if (first || !hero.bagGrid) {
    await tx.character.update({ where: { id: characterId }, data: { bagGrid: true, bagRows: rows } })
  }
  if (changes.length === 0) return { rows, data, changed: first || !hero.bagGrid }
  return { rows, data: await readRows(tx, characterId), changed: true }
}

/** Rows, places and what lies at the feet: what every route of the grid answers with. */
export type BagLayout = {
  bag: BagView
  gear: Array<{ id: string; x: number | null; y: number | null }>
  stacks: Array<{ id: string; x: number | null; y: number | null }>
}

export function layoutOf(rows: number, data: BagRows): BagLayout {
  return {
    bag: viewOf(rows, data),
    gear: data.gear.filter((row) => !row.isEquipped).map((row) => ({ id: row.id, x: row.bagX, y: row.bagY })),
    stacks: data.stacks.filter((row) => row.quantity > 0).map((row) => ({ id: row.id, x: row.bagX, y: row.bagY })),
  }
}

/** Read again and answer: the end of a route that changed the bag. */
export async function layoutNow(tx: Tx, characterId: string, rows: number): Promise<BagLayout> {
  return layoutOf(rows, await readRows(tx, characterId))
}

/**
 * For the inventory read. `wantGrid`: what the flag and the app say (undefined:
 * leave the hero where he is). Returns the bag for the answer, or null for a
 * hero off the grid. `changed`: places were written, read the rows again.
 *
 * `rows` are the rows the read already has: a bag that is in order costs no
 * query here, and a hero off the grid with the flag off costs none either.
 */
export async function bagForRead(
  prisma: PrismaClient,
  characterId: string,
  hero: BagHero,
  rows: BagRows,
  wantGrid?: boolean,
): Promise<{ view: BagView; changed: boolean } | null> {
  const want = wantGrid ?? Boolean(hero.bagGrid)
  if (!want) {
    // The flag was shut, or an app that draws no grid reads: back to counting things.
    if (hero.bagGrid) await prisma.character.updateMany({ where: { id: characterId, bagGrid: true }, data: { bagGrid: false } })
    return null
  }
  const owned = hero.bagRows ?? 0
  if (hero.bagGrid && owned > 0) {
    const inOrder = settle(thingsOf(rows), owned).changes.length === 0 && strays(rows).length === 0
    if (inOrder) return { view: viewOf(owned, rows), changed: false }
  }
  const arranged = await prisma.$transaction(async (tx) => {
    const locked = await lockHero(tx, characterId)
    if (!locked) return null
    return arrange(tx, characterId, locked)
  }, { maxWait: 5_000, timeout: 10_000 })
  if (!arranged) return null
  return { view: viewOf(arranged.rows, arranged.data), changed: true }
}

/** Fields the answer adds to a gear row of a hero on the grid: how many cells it takes. */
export function sizeFields(item: { itemType: string; catalogId: string }): { bagW: number; bagH: number } {
  const size = footprintOf(item.itemType, item.catalogId)
  return { bagW: size.w, bagH: size.h }
}

// --- What the routes of the grid do (/api/inventory/bag/*) ----------------------
// Each runs inside the route's transaction, after `lockGridHero`.

export const BAG_ERRORS: Record<string, [status: number, message: string]> = {
  NOT_FOUND: [404, 'Character not found'],
  FORBIDDEN: [403, 'Forbidden'],
  BAG_OFF: [409, 'This bag has no grid'],
  BAD_REQUEST: [400, 'Bad request'],
  THING_NOT_FOUND: [404, 'No such thing in the bag'],
  NO_FIT: [409, 'It does not fit there'],
  MAX_ROWS: [409, 'The bag cannot grow further'],
  NOT_ENOUGH_GOLD: [400, 'Not enough gold'],
  NO_JUNK: [409, 'Nothing here is junk'],
  NOT_AT_FEET: [409, 'It has a place in the bag'],
}

/** Puts one thing on the cell the player dropped it on. Nothing else moves. */
export async function moveThing(
  tx: Tx,
  characterId: string,
  hero: LockedHero,
  body: Record<string, unknown>,
): Promise<BagLayout> {
  const { id, x, y } = body
  const kind = body.kind === 'stack' ? 'stack' : 'gear'
  if (typeof id !== 'string' || !id || !Number.isInteger(x) || !Number.isInteger(y)) throw new Error('BAD_REQUEST')
  const data = await readRows(tx, characterId)
  const things = thingsOf(data)
  const thing = things.find((other) => other.id === id && other.kind === kind)
  if (!thing) throw new Error('THING_NOT_FOUND')
  if (!fitsAt(things, hero.bagRows, thing, x as number, y as number)) throw new Error('NO_FIT')
  await writeSpots(tx, [{ id, kind, x: x as number, y: y as number }])
  return layoutNow(tx, characterId, hero.bagRows)
}

/** The Sort button: everything packed anew. */
export async function sortBag(tx: Tx, characterId: string, hero: LockedHero): Promise<BagLayout> {
  const arranged = await arrange(tx, characterId, hero, 'tidy')
  return layoutOf(arranged.rows, arranged.data)
}

/** One more row for gold. What lay at the hero's feet takes the new room if it fits. */
export async function buyRow(
  tx: Tx,
  characterId: string,
  hero: LockedHero,
): Promise<BagLayout & { gold: number; paid: number }> {
  const price = rowPrice(hero.bagRows)
  if (price === null) throw new Error('MAX_ROWS')
  // Hero first, then the wallet: the order the battle pass claim locks them in.
  const [wallet] = await tx.$queryRaw<Array<{ gold: number }>>`
    SELECT gold FROM users WHERE id = ${hero.userId} FOR UPDATE`
  if (!wallet) throw new Error('NOT_FOUND')
  if (wallet.gold < price) throw new Error('NOT_ENOUGH_GOLD')
  const user = await tx.user.update({
    where: { id: hero.userId },
    data: { gold: { decrement: price }, ...walletNote('inventory_slots', characterId) },
  })
  const rows = hero.bagRows + 1
  await tx.character.update({ where: { id: characterId }, data: { bagRows: rows } })
  const arranged = await arrange(tx, characterId, { ...hero, bagRows: rows })
  return { ...layoutOf(arranged.rows, arranged.data), gold: user.gold, paid: price }
}

/**
 * Sells every piece of junk that stands in the bag (`isJunk`) at its usual
 * price. What lay at the hero's feet comes in; if the freed cells are scattered
 * the bag is packed anew, since room is what he sold them for.
 */
export async function sellJunk(
  tx: Tx,
  characterId: string,
  hero: LockedHero,
): Promise<BagLayout & { gold: number; sold: number; soldFor: number; catalogIds: string[] }> {
  const junk = (await readRows(tx, characterId)).gear.filter(isJunk)
  if (junk.length === 0) throw new Error('NO_JUNK')
  const soldFor = junk.reduce((sum, row) => sum + salePrice(row.item.sellPrice, 0), 0)
  await tx.equipmentInventory.deleteMany({
    where: { id: { in: junk.map((row) => row.id) }, characterId, isEquipped: false },
  })
  const user = await tx.user.update({
    where: { id: hero.userId },
    data: { gold: { increment: soldFor }, ...walletNote('sell_item', characterId) },
  })
  let arranged = await arrange(tx, characterId, hero)
  let layout = layoutOf(arranged.rows, arranged.data)
  if (layout.bag.loose.some((thing) => thing.repack)) {
    arranged = await arrange(tx, characterId, hero, 'tidy')
    layout = layoutOf(arranged.rows, arranged.data)
  }
  return { ...layout, gold: user.gold, sold: junk.length, soldFor, catalogIds: junk.map((row) => row.item.catalogId) }
}

const SHARD_COLUMNS = {
  common: 'shardsCommon',
  rare: 'shardsRare',
  epic: 'shardsEpic',
  legendary: 'shardsLegendary',
} as const

/**
 * "Leave it": a thing at the hero's feet is given up for the shard a full bag
 * would have made of it. Only a thing that has no place and can find none.
 */
export async function leaveThing(
  tx: Tx,
  characterId: string,
  hero: LockedHero,
  inventoryId: unknown,
): Promise<BagLayout & { shard: { tier: keyof typeof SHARD_COLUMNS; amount: number }; catalogId: string }> {
  if (typeof inventoryId !== 'string' || !inventoryId) throw new Error('BAD_REQUEST')
  const data = await readRows(tx, characterId)
  const row = data.gear.find((gear) => gear.id === inventoryId && !gear.isEquipped)
  if (!row) throw new Error('THING_NOT_FOUND')
  const atFeet = settle(thingsOf(data), hero.bagRows).loose.some((thing) => thing.kind === 'gear' && thing.id === inventoryId)
  if (!atFeet) throw new Error('NOT_AT_FEET')
  const tier = (row.item.rarity === 'uncommon' ? 'common' : row.item.rarity) as keyof typeof SHARD_COLUMNS
  if (!SHARD_COLUMNS[tier]) throw new Error('THING_NOT_FOUND')
  await tx.equipmentInventory.delete({ where: { id: inventoryId } })
  await tx.character.update({ where: { id: characterId }, data: { [SHARD_COLUMNS[tier]]: { increment: 1 } } })
  return { ...(await layoutNow(tx, characterId, hero.bagRows)), shard: { tier, amount: 1 }, catalogId: row.item.catalogId }
}

export { rowPrice }
