import { describe, expect, it } from 'vitest'
import { wornLook, type WornRow } from '@/lib/game/worn-look'

const row = (itemType: string, itemName: string, rarity = 'common', itemLevel = 1, upgradeLevel = 0): WornRow => ({
  equippedSlot: itemType, upgradeLevel,
  item: { itemType, itemName, rarity, itemLevel, imageKey: `key-${itemName}`, imageUrl: null },
})

describe('wornLook', () => {
  it('shows nothing on a bare hero', () => {
    expect(wornLook([])).toEqual({ weapon: null, head: null, chest: null, legs: null })
  })

  it('shows the better of two daggers: rarity, then level, then upgrades', () => {
    expect(wornLook([row('weapon', 'a', 'common', 30), row('weapon', 'b', 'rare', 5)]).weapon?.name).toBe('b')
    expect(wornLook([row('weapon', 'a', 'rare', 5), row('weapon', 'b', 'rare', 9)]).weapon?.name).toBe('b')
    expect(wornLook([row('weapon', 'a', 'rare', 9, 3), row('weapon', 'b', 'rare', 9)]).weapon?.name).toBe('a')
  })

  it('guards the legs with leg armour, else with boots', () => {
    expect(wornLook([row('boots', 'boots', 'legendary'), row('legs', 'greaves')]).legs?.name).toBe('greaves')
    expect(wornLook([row('boots', 'boots')]).legs?.name).toBe('boots')
  })

  it('sends the first helmet a hero puts on', () => {
    expect(wornLook([row('helmet', 'cap')]).head).toEqual({ name: 'cap', rarity: 'common', image_key: 'key-cap', image_url: null })
  })
})
