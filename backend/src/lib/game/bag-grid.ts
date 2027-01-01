/**
 * The bag as a grid (flag `bag_grid`): the rules of the cells, without a
 * database. A thing takes as many cells as it is big, the bag is BAG.COLS
 * cells wide and as many rows tall as the hero owns.
 *
 * Only the server decides where a thing stands and whether it fits: the app
 * draws what `/api/inventory` says and asks to move. Sizes live here and
 * nowhere else.
 */
import { BAG, INVENTORY } from './balance'
import { SHORT_WEAPON_CATALOG_IDS, TWO_HANDED_CATALOG_IDS, WIDE_WEAPON_CATALOG_IDS } from './item-constants'

export type Footprint = { w: number; h: number }
export type Spot = { x: number; y: number }

/** Gear is an `equipment_inventory` row, a stack is a `consumable_inventory` row. */
export type BagKind = 'gear' | 'stack'

/** A thing in the bag or at the hero's feet. `x`/`y` null: it has no place. */
export type BagThing = {
  id: string
  kind: BagKind
  w: number
  h: number
  x: number | null
  y: number | null
}

export type BagChange = { id: string; kind: BagKind; x: number | null; y: number | null }

const ONE: Footprint = { w: 1, h: 1 }
const BELT: Footprint = { w: 2, h: 1 }
const SQUARE: Footprint = { w: 2, h: 2 }
const TALL: Footprint = { w: 2, h: 3 }

const BY_TYPE: Record<string, Footprint> = {
  ring: ONE,
  amulet: ONE,
  necklace: ONE,
  relic: ONE,
  consumable: ONE,
  belt: BELT,
  accessory: SQUARE,
  helmet: SQUARE,
  gloves: SQUARE,
  legs: SQUARE,
  boots: SQUARE,
  chest: TALL,
}

/** A stack of potions or scrolls: one cell, however many are in it. */
export const STACK_FOOTPRINT: Footprint = ONE

/** How many cells a piece of gear takes: width and height. */
export function footprintOf(itemType: string, catalogId: string): Footprint {
  if (itemType === 'weapon') {
    if (TWO_HANDED_CATALOG_IDS.has(catalogId)) return TALL
    if (WIDE_WEAPON_CATALOG_IDS.has(catalogId)) return SQUARE
    if (SHORT_WEAPON_CATALOG_IDS.has(catalogId)) return { w: 1, h: 2 }
    return { w: 1, h: 3 }
  }
  return BY_TYPE[itemType] ?? ONE
}

/** The taken cells of a bag `rows` tall. */
class Cells {
  private readonly taken: Uint8Array

  constructor(readonly rows: number) {
    this.taken = new Uint8Array(Math.max(0, rows) * BAG.COLS)
  }

  free(x: number, y: number, w: number, h: number): boolean {
    if (!Number.isInteger(x) || !Number.isInteger(y)) return false
    if (x < 0 || y < 0 || x + w > BAG.COLS || y + h > this.rows) return false
    for (let row = y; row < y + h; row += 1) {
      for (let col = x; col < x + w; col += 1) {
        if (this.taken[row * BAG.COLS + col]) return false
      }
    }
    return true
  }

  fill(x: number, y: number, w: number, h: number): void {
    for (let row = y; row < y + h; row += 1) {
      for (let col = x; col < x + w; col += 1) this.taken[row * BAG.COLS + col] = 1
    }
  }

  /** The first free place, row by row from the top, left to right. */
  firstFit(w: number, h: number): Spot | null {
    for (let y = 0; y + h <= this.rows; y += 1) {
      for (let x = 0; x + w <= BAG.COLS; x += 1) {
        if (this.free(x, y, w, h)) return { x, y }
      }
    }
    return null
  }
}

const byId = (a: BagThing, b: BagThing) => (a.id < b.id ? -1 : a.id > b.id ? 1 : 0)

/**
 * What stands and what does not. A thing whose saved place is outside the bag
 * or on top of another counts as having none: the other one keeps the cells.
 */
function stand(things: readonly BagThing[], rows: number) {
  const cells = new Cells(rows)
  const standing: BagThing[] = []
  const without: BagThing[] = []
  for (const thing of [...things].sort(byId)) {
    if (thing.x !== null && thing.y !== null && cells.free(thing.x, thing.y, thing.w, thing.h)) {
      cells.fill(thing.x, thing.y, thing.w, thing.h)
      standing.push(thing)
    } else {
      without.push(thing)
    }
  }
  return { cells, standing, without }
}

/** Stacks first (a potion is never left out for a breastplate), then the biggest. */
const newcomers = (a: BagThing, b: BagThing) =>
  Number(b.kind === 'stack') - Number(a.kind === 'stack') || b.w * b.h - a.w * a.h || b.h - a.h || byId(a, b)

function changesOf(things: readonly BagThing[], spots: Map<string, Spot | null>): BagChange[] {
  const changes: BagChange[] = []
  for (const thing of things) {
    const spot = spots.get(keyOf(thing)) ?? null
    const x = spot ? spot.x : null
    const y = spot ? spot.y : null
    if (x !== thing.x || y !== thing.y) changes.push({ id: thing.id, kind: thing.kind, x, y })
  }
  return changes
}

/** Gear and stacks have ids of their own tables: the kind keeps them apart. */
export const keyOf = (thing: { id: string; kind: BagKind }) => `${thing.kind}:${thing.id}`

export type Settled = {
  /** Where every thing stands now; null: at the hero's feet. */
  spots: Map<string, Spot | null>
  /** What has to be written. Empty: the bag was already in order. */
  changes: BagChange[]
  /** Things with no place, gear and stacks. */
  loose: BagThing[]
}

/**
 * Puts the bag in order without moving what stands: a thing with no place takes
 * the first free one, a thing that fits nowhere stays at the hero's feet.
 */
export function settle(things: readonly BagThing[], rows: number): Settled {
  const { cells, standing, without } = stand(things, rows)
  const spots = new Map<string, Spot | null>()
  for (const thing of standing) spots.set(keyOf(thing), { x: thing.x as number, y: thing.y as number })
  const loose: BagThing[] = []
  for (const thing of [...without].sort(newcomers)) {
    const spot = cells.firstFit(thing.w, thing.h)
    if (spot) cells.fill(spot.x, spot.y, thing.w, thing.h)
    else loose.push(thing)
    spots.set(keyOf(thing), spot)
  }
  return { spots, changes: changesOf(things, spots), loose }
}

const ORDERS: Array<(a: BagThing, b: BagThing) => number> = [
  (a, b) => b.w * b.h - a.w * a.h || b.h - a.h || byId(a, b),
  (a, b) => b.h - a.h || b.w - a.w || byId(a, b),
  (a, b) => b.w - a.w || b.h - a.h || byId(a, b),
]

/**
 * Packs everything anew from the top-left corner: the biggest first, in three
 * orders, the first that takes them all. Null when none does.
 */
export function pack(things: readonly BagThing[], rows: number): Map<string, Spot> | null {
  for (const order of ORDERS) {
    const cells = new Cells(rows)
    const spots = new Map<string, Spot>()
    let fits = true
    for (const thing of [...things].sort(order)) {
      const spot = cells.firstFit(thing.w, thing.h)
      if (!spot) {
        fits = false
        break
      }
      cells.fill(spot.x, spot.y, thing.w, thing.h)
      spots.set(keyOf(thing), spot)
    }
    if (fits) return spots
  }
  return null
}

/**
 * The Sort button. Everything packed tight if it all fits; if not, what stood is
 * packed and what lay at the feet takes what room that freed. A bag that cannot
 * be packed better is left as it is.
 */
export function tidy(things: readonly BagThing[], rows: number): Settled {
  const all = pack(things, rows)
  if (all) {
    const spots = new Map<string, Spot | null>(all)
    return { spots, changes: changesOf(things, spots), loose: [] }
  }
  const { standing } = stand(things, rows)
  const packed = pack(standing, rows)
  if (!packed) return settle(things, rows)
  const moved = things.map((thing) => {
    const spot = packed.get(keyOf(thing))
    return spot ? { ...thing, x: spot.x, y: spot.y } : { ...thing, x: null, y: null }
  })
  const after = settle(moved, rows)
  return { spots: after.spots, changes: changesOf(things, after.spots), loose: after.loose }
}

/** May this thing stand here, the cells it takes now not counted? */
export function fitsAt(
  things: readonly BagThing[],
  rows: number,
  thing: { id: string; kind: BagKind; w: number; h: number },
  x: number,
  y: number,
): boolean {
  const others = things.filter((other) => keyOf(other) !== keyOf(thing))
  return stand(others, rows).cells.free(x, y, thing.w, thing.h)
}

/** The first free place for a thing of this size in the bag as it stands. */
export function firstFit(things: readonly BagThing[], rows: number, size: Footprint): Spot | null {
  return stand(things, rows).cells.firstFit(size.w, size.h)
}

/** The fewest rows that hold all of this, packed. */
export function rowsToHold(things: readonly BagThing[]): number {
  if (things.length === 0) return 0
  const cells = things.reduce((sum, thing) => sum + thing.w * thing.h, 0)
  const tallest = things.reduce((max, thing) => Math.max(max, thing.h), 0)
  const most = things.reduce((sum, thing) => sum + thing.h, 0)
  for (let rows = Math.max(Math.ceil(cells / BAG.COLS), tallest); rows < most; rows += 1) {
    if (pack(things, rows)) return rows
  }
  return most
}

/** Rows a hero comes onto the grid with: the start, and two for each "+10 slots" he had bought. */
export function rowsAtStart(inventorySlots: number): number {
  const bought = Math.max(0, Math.floor((inventorySlots - INVENTORY.BASE_SLOTS) / INVENTORY.EXPAND_AMOUNT))
  return BAG.START_ROWS + bought * BAG.ROWS_PER_OLD_EXPANSION
}

/** Gold for the next row of a bag `rows` tall; null when no more are sold. */
export function rowPrice(rows: number): number | null {
  if (rows >= BAG.MAX_ROWS) return null
  const index = Math.max(0, rows - BAG.START_ROWS)
  return BAG.ROW_PRICES_GOLD[index] ?? null
}

/**
 * What would let a thing at the hero's feet in. `repack`: packing the bag anew
 * is enough. `junk`: it is enough once the named things are sold.
 */
export function waysIn(
  things: readonly BagThing[],
  rows: number,
  loose: BagThing,
  junk: ReadonlySet<string>,
): { repack: boolean; junk: boolean } {
  const { standing } = stand(things.filter((thing) => keyOf(thing) !== keyOf(loose)), rows)
  const repack = pack([...standing, loose], rows) !== null
  if (repack) return { repack, junk: false }
  const kept = standing.filter((thing) => !junk.has(keyOf(thing)))
  if (kept.length === standing.length) return { repack, junk: false }
  const fits = settle([...kept, { ...loose, x: null, y: null }], rows).loose.length === 0
  return { repack, junk: fits || pack([...kept, loose], rows) !== null }
}
