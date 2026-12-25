import { describe, expect, it, vi } from 'vitest'
import { existsSync, readFileSync } from 'node:fs'
import { join } from 'node:path'

vi.mock('@/lib/prisma', () => ({ prisma: {} }))

import { ITEM_LORE, SET_LORE, linkedItems, loreView } from '@/lib/game/item-lore'
import { FALLEN_ITEMS, FALLEN_LOOT } from '@/lib/game/fallen-hundred'
import { salePrice, upgradeCost, GOLD_REWARDS, DUNGEON_LAPS, STAMINA, levelScaledReward } from '@/lib/game/balance'
import { itemsWorldSql } from '../../scripts/generate-items-world-migration'
import { repeatLap } from '../../scripts/simulate-dungeon-loot'

const root = join(__dirname, '../..')
const ids = Object.keys(ITEM_LORE)

describe('the story of every item', () => {
  it('covers the whole catalog, and every link leads somewhere', () => {
    const snapshot = JSON.parse(readFileSync(join(root, 'scripts/data/item-catalog.snapshot.json'), 'utf8')).items as Array<{ id: string }>
    for (const i of snapshot) expect(ITEM_LORE[i.id], i.id).toBeDefined()
    for (const i of FALLEN_ITEMS) expect(ITEM_LORE[i.catalogId], i.catalogId).toBeDefined()
    for (const id of ids) {
      expect(ITEM_LORE[id].tale.length, id).toBeGreaterThan(20)
      for (const r of ITEM_LORE[id].rel) expect(ITEM_LORE[r], `${id} -> ${r}`).toBeDefined()
      expect(linkedItems(id).length, id).toBeGreaterThan(0)
    }
    expect(Object.keys(SET_LORE)).toHaveLength(13)
  })

  it('eight things of the Reckoners, read by level, say where to look', () => {
    const shelf = ['acc_magic_orb', 'wpn_void_scepter', 'relic_orb_of_ages', 'wpn_crystalcore_staff',
      'wpn_captive_comet', 'wpn_astral_codex', 'wpn_starfall_codex', 'neck_starbound_chain']
    expect(shelf.map((id) => ITEM_LORE[id].tale[0]).join('')).toBe('LOOKLEFT')
  })

  it('a closed tale is never sent, and a missing thing is not named', () => {
    const closed = loreView('trophy_rusty_blade', new Set(), () => 'x')!
    expect(closed).toMatchObject({ open: false, tale: null, book: [], links: [] })
    const open = loreView('trophy_rusty_blade', new Set(['trophy_rusty_blade']), () => 'x')!
    expect(open.tale).toContain('Derek')
    expect(open.links.length).toBeGreaterThan(0)
    expect(open.links.every((l) => !l.found && l.name === null)).toBe(true)
  })

  it('a set tells its story only when it is whole', () => {
    const all = ids.filter((id) => ITEM_LORE[id].set === 'seven_scars')
    expect(loreView(all[0], new Set(all.slice(0, 5)), () => '')!.set).toMatchObject({ pieces: 5, tale: null })
    expect(loreView(all[0], new Set(all), () => '')!.set!.tale).toContain('Radek')
  })
})

describe('the fallen hundred', () => {
  it('ten dungeons, every boss has his thing, the migration is as written here', () => {
    expect(Object.keys(FALLEN_LOOT)).toHaveLength(10)
    for (const [id, drops] of Object.entries(FALLEN_LOOT)) expect(new Set(drops.map((d) => d.floor)).size, id).toBe(10)
    expect(FALLEN_ITEMS).toHaveLength(66)
    expect(readFileSync(join(root, 'prisma/migrations/20261226_items_one_world/migration.sql'), 'utf8')).toBe(itemsWorldSql)
  })

  it('every one has a picture in the app', () => {
    const assets = join(root, '../Hexbound/Hexbound/Resources/Assets.xcassets/Items')
    for (const t of FALLEN_ITEMS) expect(existsSync(join(assets, `${t.imageKey}.imageset`)), t.imageKey).toBe(true)
  })
})

describe('no endless gold', () => {
  it('an item is never worth upgrading to sell', () => {
    for (const base of [20, 500, 1500, 5000, 8000, 50_000]) {
      let spent = 0
      for (let n = 1; n <= 10; n++) {
        spent += upgradeCost(n)
        expect(salePrice(base, n) - base).toBeLessThan(spent)
        expect(salePrice(base, n)).toBeGreaterThan(salePrice(base, n - 1))
      }
    }
    expect(salePrice(500, 0)).toBe(500)
  })

  it('a repeated lap pays per stamina about what the arena does', () => {
    const win = levelScaledReward(GOLD_REWARDS.PVP_WIN_BASE, 50)
    const arena = win / STAMINA.PVP_COST
    const cost = STAMINA.DUNGEON_NORMAL + 10 * DUNGEON_LAPS.REPEAT_STAMINA
    for (const id of Object.keys(FALLEN_LOOT)) expect(repeatLap(id, 50).total / cost, id).toBeLessThan(arena)
  })
})
