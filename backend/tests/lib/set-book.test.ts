import { describe, expect, it, vi } from 'vitest'

vi.mock('@/lib/prisma', () => ({ prisma: {} }))

import { ARMOUR_SLOTS, BROOD_ITEMS } from '@/lib/game/brood-sets'
import { setBook } from '@/lib/game/set-book'

const scars = (slots: readonly string[]) => slots.map((s) => `brood_seven_scars_${s}`)

describe('the book of sets', () => {
  it('shows a class its three sets and the Hide, six pieces each', () => {
    for (const cls of ['warrior', 'tank', 'mage', 'rogue']) {
      const book = setBook(cls, 50, new Set(), [])
      expect(book.map((s) => s.tier)).toEqual(['rot', 'frost', 'eclipse', 'skargath'])
      for (const s of book) {
        expect(s.pieces.map((p) => p.slot)).toEqual([...ARMOUR_SLOTS, 'weapon'])
        for (const p of s.pieces) {
          const item = BROOD_ITEMS.find((i) => i.catalogId === p.catalog_id)
          expect(item?.cls === null || item?.cls === cls).toBe(true)
        }
      }
    }
  })
  it('says who drops what: armour from one, the weapon from the other, the Hide from nobody', () => {
    const [rot, , , hide] = setBook('warrior', 30, new Set(), [])
    expect(rot.beasts.map((b) => [b.name, b.holds, b.drop_chance])).toEqual([
      ['The Rootmother', 'armour', 40], ['The Pool Keeper', 'weapon', 20],
    ])
    expect(hide.beasts).toEqual([])
  })
  it('marks what is owned, and the level', () => {
    const [rot, frost] = setBook('warrior', 30, new Set(scars(['helmet'])), scars(['chest']))
    expect(rot.pieces.filter((p) => p.owned).map((p) => p.slot)).toEqual(['helmet', 'chest'])
    expect([rot.unlocked, frost.unlocked]).toEqual([true, false])
  })
  it('is full with the five armour pieces, not with four and the weapon', () => {
    const full = (slots: readonly string[]) => setBook('warrior', 30, new Set(), scars(slots))[0].full
    expect(full(ARMOUR_SLOTS)).toBe(true)
    expect(full(['helmet', 'chest', 'gloves', 'belt', 'weapon'])).toBe(false)
  })
})
