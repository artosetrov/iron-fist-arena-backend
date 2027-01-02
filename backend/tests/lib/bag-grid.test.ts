import { describe, expect, it, vi } from 'vitest'

// The lists of trophies pull in the live config, which opens the database client.
vi.mock('@/lib/prisma', () => ({ prisma: {} }))

import { BAG, INVENTORY } from '@/lib/game/balance'
import {
  firstFit,
  fitsAt,
  footprintOf,
  keyOf,
  pack,
  rowPrice,
  rowsAtStart,
  rowsToHold,
  settle,
  tidy,
  waysIn,
  type BagThing,
} from '@/lib/game/bag-grid'
import { TROPHY_ITEMS } from '@/lib/game/dungeon-loot'
import { FALLEN_ITEMS } from '@/lib/game/fallen-hundred'
import { BROOD_ITEMS } from '@/lib/game/brood-sets'
import { SHORT_WEAPON_CATALOG_IDS, TWO_HANDED_CATALOG_IDS, WIDE_WEAPON_CATALOG_IDS } from '@/lib/game/item-constants'
import catalog from '../../scripts/data/item-catalog.snapshot.json'

let seq = 0
const gear = (w: number, h: number, x: number | null = null, y: number | null = null, id = `g${(seq += 1)}`): BagThing =>
  ({ id, kind: 'gear', w, h, x, y })
const stack = (x: number | null = null, y: number | null = null, id = `s${(seq += 1)}`): BagThing =>
  ({ id, kind: 'stack', w: 1, h: 1, x, y })

/** Every thing with a place is inside the bag and no two share a cell. */
function expectSound(things: BagThing[], spots: Map<string, { x: number; y: number } | null>, rows: number) {
  const taken = new Set<string>()
  for (const thing of things) {
    const spot = spots.get(keyOf(thing))
    if (!spot) continue
    expect(spot.x).toBeGreaterThanOrEqual(0)
    expect(spot.y).toBeGreaterThanOrEqual(0)
    expect(spot.x + thing.w).toBeLessThanOrEqual(BAG.COLS)
    expect(spot.y + thing.h).toBeLessThanOrEqual(rows)
    for (let row = spot.y; row < spot.y + thing.h; row += 1) {
      for (let col = spot.x; col < spot.x + thing.w; col += 1) {
        const cell = `${col},${row}`
        expect(taken.has(cell), `cell ${cell} taken twice`).toBe(false)
        taken.add(cell)
      }
    }
  }
}

/** A small seeded generator: the same bags on every run. */
function rng(seed: number) {
  let state = seed
  return () => {
    state = (state * 1664525 + 1013904223) % 4294967296
    return state / 4294967296
  }
}
const SIZES: Array<[number, number]> = [[1, 1], [1, 1], [1, 2], [2, 1], [1, 3], [2, 2], [2, 2], [2, 3]]

describe('how many cells a thing takes', () => {
  it('goes by the kind of gear', () => {
    expect(footprintOf('ring', 'x')).toEqual({ w: 1, h: 1 })
    expect(footprintOf('amulet', 'x')).toEqual({ w: 1, h: 1 })
    expect(footprintOf('necklace', 'x')).toEqual({ w: 1, h: 1 })
    expect(footprintOf('relic', 'x')).toEqual({ w: 1, h: 1 })
    expect(footprintOf('belt', 'x')).toEqual({ w: 2, h: 1 })
    for (const type of ['accessory', 'helmet', 'gloves', 'legs', 'boots']) {
      expect(footprintOf(type, 'x')).toEqual({ w: 2, h: 2 })
    }
    expect(footprintOf('chest', 'x')).toEqual({ w: 2, h: 3 })
  })

  it('a weapon is three tall, a short one two, a pair or a book two by two, a two-handed one two by three', () => {
    expect(footprintOf('weapon', 'wpn_rusty_sword')).toEqual({ w: 1, h: 3 })
    expect(footprintOf('weapon', 'wpn_iron_dagger')).toEqual({ w: 1, h: 2 })
    expect(footprintOf('weapon', 'wpn_quiet_pair')).toEqual({ w: 2, h: 2 })
    expect(footprintOf('weapon', 'wpn_war_hammer')).toEqual({ w: 2, h: 3 })
  })

  it('an unknown kind takes one cell and never breaks a read', () => {
    expect(footprintOf('whatever', '')).toEqual({ w: 1, h: 1 })
  })

  it('every weapon named short, wide or two-handed is a weapon of the catalog, and none is on two lists', () => {
    const weapons = new Set(catalog.items.filter((item) => item.type === 'weapon').map((item) => item.id))
    const lists = [SHORT_WEAPON_CATALOG_IDS, WIDE_WEAPON_CATALOG_IDS, TWO_HANDED_CATALOG_IDS]
    for (const list of lists) {
      for (const id of list) {
        expect(weapons.has(id), `${id} is not a weapon of the catalog`).toBe(true)
        expect(lists.filter((other) => other.has(id)).length, `${id} is on two lists`).toBe(1)
      }
    }
  })

  it('every thing of the catalog fits an empty starting bag', () => {
    const ids = [
      ...catalog.items.map((item) => [item.type, item.id] as const),
      ...TROPHY_ITEMS.map((item) => [item.type, item.catalogId] as const),
      ...FALLEN_ITEMS.map((item) => [item.type, item.catalogId] as const),
      ...BROOD_ITEMS.map((item) => [item.slot, item.catalogId] as const),
    ]
    expect(ids.length).toBeGreaterThan(250)
    for (const [type, id] of ids) {
      expect(typeof type, id).toBe('string')
      const size = footprintOf(type, id)
      expect(size.w, id).toBeLessThanOrEqual(BAG.COLS)
      expect(size.h, id).toBeLessThanOrEqual(BAG.START_ROWS)
    }
  })
})

describe('settle: order without moving what stands', () => {
  it('leaves a bag in order alone', () => {
    const things = [gear(2, 2, 0, 0), gear(1, 3, 2, 0), stack(5, 4)]
    const result = settle(things, 5)
    expect(result.changes).toEqual([])
    expect(result.loose).toEqual([])
  })

  it('gives a newcomer the first free place, row by row', () => {
    const things = [gear(2, 2, 0, 0, 'a'), gear(1, 1, null, null, 'b')]
    const result = settle(things, 5)
    expect(result.changes).toEqual([{ id: 'b', kind: 'gear', x: 2, y: 0 }])
  })

  it('leaves at the feet what fits nowhere, and says nothing changed for it', () => {
    const wall = Array.from({ length: 6 }, (_, col) => gear(1, 3, col, 0))
    const things = [...wall, gear(2, 2, null, null, 'big')]
    const result = settle(things, 3)
    expect(result.loose.map((thing) => thing.id)).toEqual(['big'])
    expect(result.changes).toEqual([])
  })

  it('takes the place away from a thing that stands on another or outside the bag', () => {
    const things = [gear(2, 2, 0, 0, 'a'), gear(2, 2, 1, 1, 'b'), gear(1, 1, 5, 9, 'c')]
    const result = settle(things, 5)
    expectSound(things, result.spots, 5)
    expect(result.spots.get('gear:a')).toEqual({ x: 0, y: 0 })
    expect(result.changes.map((change) => change.id).sort()).toEqual(['b', 'c'])
    expect(result.loose).toEqual([])
  })

  it('finds a potion a cell before a breastplate takes the last room', () => {
    // one free column, three cells tall: the stack goes first and the sword no longer fits
    const wall = Array.from({ length: 5 }, (_, col) => gear(1, 3, col, 0))
    const things = [...wall, gear(1, 3, null, null, 'sword'), stack(null, null, 'potion')]
    const result = settle(things, 3)
    expect(result.spots.get('stack:potion')).toEqual({ x: 5, y: 0 })
    expect(result.loose.map((thing) => thing.id)).toEqual(['sword'])
  })

  it('tells gear and a stack with the same id apart', () => {
    const things = [gear(1, 1, 0, 0, 'same'), stack(1, 0, 'same')]
    const result = settle(things, 1)
    expect(result.changes).toEqual([])
    expect(result.spots.get('gear:same')).toEqual({ x: 0, y: 0 })
    expect(result.spots.get('stack:same')).toEqual({ x: 1, y: 0 })
  })

  it('never overlaps and never leaves the bag, whatever it is given', () => {
    const next = rng(7)
    for (let round = 0; round < 200; round += 1) {
      const rows = 3 + Math.floor(next() * 8)
      const things = Array.from({ length: 4 + Math.floor(next() * 24) }, () => {
        const [w, h] = SIZES[Math.floor(next() * SIZES.length)]
        const placed = next() < 0.5
        return gear(w, h, placed ? Math.floor(next() * 7) - 1 : null, placed ? Math.floor(next() * (rows + 2)) - 1 : null)
      })
      const result = settle(things, rows)
      expectSound(things, result.spots, rows)
      // settled once more, nothing moves
      const again = things.map((thing) => {
        const spot = result.spots.get(keyOf(thing)) ?? null
        return { ...thing, x: spot ? spot.x : null, y: spot ? spot.y : null }
      })
      expect(settle(again, rows).changes).toEqual([])
    }
  })
})

describe('pack and the Sort button', () => {
  it('packs from the top-left corner, the biggest first', () => {
    const things = [gear(1, 1, null, null, 'ring'), gear(2, 3, null, null, 'plate'), gear(2, 2, null, null, 'helm')]
    const spots = pack(things, 5)!
    expect(spots.get('gear:plate')).toEqual({ x: 0, y: 0 })
    expect(spots.get('gear:helm')).toEqual({ x: 2, y: 0 })
    expect(spots.get('gear:ring')).toEqual({ x: 4, y: 0 })
  })

  it('says no when it does not all fit', () => {
    expect(pack([gear(2, 3), gear(2, 3), gear(2, 3), gear(1, 1)], 3)).toBeNull()
    expect(pack([gear(2, 3), gear(2, 3), gear(2, 3)], 3)).not.toBeNull()
  })

  it('Sort takes in what lay at the feet when packing makes room', () => {
    // six free cells, scattered one per column: a belt has nowhere to go until the bag is packed
    const things = [
      ...Array.from({ length: 6 }, (_, col) => gear(1, 2, col, col % 2)),
      gear(2, 1, null, null, 'belt'),
    ]
    expect(settle(things, 3).loose.map((thing) => thing.id)).toEqual(['belt'])
    const result = tidy(things, 3)
    expect(result.loose).toEqual([])
    expectSound(things, result.spots, 3)
  })

  it('Sort packs what stood and leaves at the feet what still has no room', () => {
    const things = [gear(2, 2, 4, 1, 'a'), gear(2, 2, 0, 1, 'b'), gear(2, 3, null, null, 'big'), gear(2, 3, null, null, 'big2'), gear(2, 3, null, null, 'big3')]
    const result = tidy(things, 3)
    expectSound(things, result.spots, 3)
    expect(result.spots.get('gear:a')).not.toBeNull()
    expect(result.spots.get('gear:b')).not.toBeNull()
    expect(result.loose.length).toBeGreaterThan(0)
  })

  it('Sort never loses a thing that stood', () => {
    const next = rng(11)
    for (let round = 0; round < 200; round += 1) {
      const rows = 4 + Math.floor(next() * 6)
      const things: BagThing[] = []
      for (let i = 0; i < 30; i += 1) {
        const [w, h] = SIZES[Math.floor(next() * SIZES.length)]
        const spot = firstFit(things, rows, { w, h })
        if (spot && next() < 0.8) things.push(gear(w, h, spot.x, spot.y))
        else if (next() < 0.3) things.push(gear(w, h))
      }
      const stood = things.filter((thing) => thing.x !== null)
      const result = tidy(things, rows)
      expectSound(things, result.spots, rows)
      for (const thing of stood) expect(result.spots.get(keyOf(thing)), 'a thing that stood has a place').not.toBeNull()
    }
  })
})

describe('moving a thing', () => {
  const things = [gear(2, 2, 0, 0, 'helm'), gear(1, 3, 3, 0, 'sword')]

  it('may stand on free cells and on the cells it takes itself', () => {
    expect(fitsAt(things, 5, things[0], 1, 0)).toBe(true)
    expect(fitsAt(things, 5, things[0], 4, 3)).toBe(true)
  })

  it('may not stand on another thing or stick out of the bag', () => {
    expect(fitsAt(things, 5, things[0], 2, 0)).toBe(false)
    expect(fitsAt(things, 5, things[0], 5, 0)).toBe(false)
    expect(fitsAt(things, 5, things[0], 0, 4)).toBe(false)
    expect(fitsAt(things, 5, things[0], -1, 0)).toBe(false)
    expect(fitsAt(things, 5, things[0], 0.5, 0)).toBe(false)
  })
})

describe('rows', () => {
  it('a hero comes with five, and two more for every +10 slots he had bought', () => {
    expect(rowsAtStart(INVENTORY.BASE_SLOTS)).toBe(5)
    expect(rowsAtStart(38)).toBe(7)
    expect(rowsAtStart(48)).toBe(9)
    expect(rowsAtStart(INVENTORY.MAX_SLOTS)).toBe(11)
    expect(rowsAtStart(0)).toBe(5)
  })

  it('the ladder of prices: rows 6 to 12, then no more', () => {
    expect([5, 6, 7, 8, 9, 10, 11].map(rowPrice)).toEqual([2000, 3000, 4500, 6500, 9000, 12000, 16000])
    expect(rowPrice(12)).toBeNull()
    expect(rowPrice(20)).toBeNull()
    expect(BAG.ROW_PRICES_GOLD.length).toBe(BAG.MAX_ROWS - BAG.START_ROWS)
    expect(BAG.ROW_PRICES_GOLD.reduce((sum, price) => sum + price, 0)).toBe(53000)
    for (let i = 1; i < BAG.ROW_PRICES_GOLD.length; i += 1) {
      expect(BAG.ROW_PRICES_GOLD[i]).toBeGreaterThan(BAG.ROW_PRICES_GOLD[i - 1])
    }
  })

  it('the fewest rows that hold a pile are enough to pack it', () => {
    expect(rowsToHold([])).toBe(0)
    expect(rowsToHold([gear(1, 1)])).toBe(1)
    expect(rowsToHold([gear(2, 3), gear(2, 3), gear(2, 3)])).toBe(3)
    expect(rowsToHold([gear(2, 3), gear(2, 3), gear(2, 3), gear(1, 1)])).toBe(4)
    const next = rng(3)
    for (let round = 0; round < 100; round += 1) {
      const pile = Array.from({ length: 1 + Math.floor(next() * 58) }, () => {
        const [w, h] = SIZES[Math.floor(next() * SIZES.length)]
        return gear(w, h)
      })
      const rows = rowsToHold(pile)
      const spots = pack(pile, rows)
      expect(spots, 'packs into the rows it asked for').not.toBeNull()
      expectSound(pile, spots!, rows)
    }
  })
})

describe('what would let a thing at the feet in', () => {
  it('a repack, when the free cells are only scattered', () => {
    const standing = Array.from({ length: 6 }, (_, col) => gear(1, 2, col, col % 2))
    const belt = gear(2, 1, null, null, 'belt')
    expect(waysIn([...standing, belt], 3, belt, new Set())).toEqual({ repack: true, junk: false })
  })

  it('selling junk, when only that frees enough', () => {
    const wall = Array.from({ length: 6 }, (_, col) => gear(1, 3, col, 0, `w${col}`))
    const helm = gear(2, 2, null, null, 'helm')
    const things = [...wall, helm]
    expect(waysIn(things, 3, helm, new Set())).toEqual({ repack: false, junk: false })
    expect(waysIn(things, 3, helm, new Set(['gear:w0']))).toEqual({ repack: false, junk: false })
    expect(waysIn(things, 3, helm, new Set(['gear:w0', 'gear:w1']))).toEqual({ repack: false, junk: true })
    // junk apart from each other: the cells come together only after a repack
    expect(waysIn(things, 3, helm, new Set(['gear:w0', 'gear:w3']))).toEqual({ repack: false, junk: true })
  })
})
