import { describe, expect, it, vi } from 'vitest'
import { existsSync, readFileSync } from 'node:fs'
import { join } from 'node:path'

vi.mock('@/lib/prisma', () => ({ prisma: {} }))

import { ITEM_LORE, SET_LORE, collectionView, linkedItems, loreCardIds, loreView } from '@/lib/game/item-lore'
import { FALLEN_ITEMS, FALLEN_LOOT } from '@/lib/game/fallen-hundred'
import { salePrice, upgradeCost, GOLD_REWARDS, DUNGEON_LAPS, STAMINA, levelScaledReward } from '@/lib/game/balance'
import { itemsFacesSql } from '../../scripts/generate-items-world-migration'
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

  const cards = (list: string[]) => new Map(list.map((id) => [id, {
    catalogId: id, itemName: `N-${id}`, itemType: 'weapon', rarity: 'common', itemLevel: 1, imageKey: id, imageUrl: null,
  }]))

  it('a closed tale is never sent, and a missing thing is not named', () => {
    const closed = loreView('trophy_rusty_blade', new Set(), new Map(), 'en')!
    expect(closed).toMatchObject({ open: false, item: null, tale: null, book: [], links: [] })
    const found = new Set(['trophy_rusty_blade', 'wpn_rusty_sword'])
    expect(loreCardIds('trophy_rusty_blade', found).sort()).toEqual([...found].sort())
    const open = loreView('trophy_rusty_blade', found, cards([...found]), 'en')!
    expect(open.tale).toContain('Derek')
    expect(open.book[0].title.length).toBeGreaterThan(2)
    expect(open.links.map((l) => l.catalog_id)).toEqual(['wpn_rusty_sword'])
    expect(open.unfound_links).toBeGreaterThan(0)
    expect(loreView('trophy_rusty_blade', found, cards([...found]), 'ru')!.tale).toContain('Дерек')
  })

  it('a set tells its story only when it is whole', () => {
    const all = ids.filter((id) => ITEM_LORE[id].set === 'seven_scars')
    expect(loreView(all[0], new Set(all.slice(0, 5)), new Map(), 'en')!.set).toMatchObject({ pieces: 5, tale: null })
    expect(loreView(all[0], new Set(all), new Map(), 'en')!.set!.tale).toContain('Radek')
  })

  it('the collection holds every thing once and gives nothing away', () => {
    const catalog = [...cards(ids).values()]
    const view = collectionView(new Set(['wpn_rusty_sword']), catalog, 'en')
    expect(view).toMatchObject({ found: 1, total: ids.length })
    const items = view.groups.flatMap((g) => g.items)
    expect(items).toHaveLength(ids.length)
    expect(new Set(items.map((i) => i.key)).size).toBe(ids.length)
    const closed = items.filter((i) => !i.found)
    expect(closed.every((i) => !('name' in i) && !('catalog_id' in i) && !('image_key' in i))).toBe(true)
  })
})

describe('the fallen hundred', () => {
  it('ten dungeons, every boss has his thing, the migrations carry them', () => {
    expect(Object.keys(FALLEN_LOOT)).toHaveLength(10)
    for (const [id, drops] of Object.entries(FALLEN_LOOT)) expect(new Set(drops.map((d) => d.floor)).size, id).toBe(10)
    expect(FALLEN_ITEMS).toHaveLength(66)
    const first = readFileSync(join(root, 'prisma/migrations/20261226_items_one_world/migration.sql'), 'utf8')
    for (const i of FALLEN_ITEMS) {
      expect(first, i.catalogId).toContain(`('${i.catalogId}', '${i.name.replace(/'/g, "''")}', '${i.type}', '${i.rarity}', ${i.level}, '${JSON.stringify(i.stats)}', ${i.sellPrice},`)
    }
    expect(readFileSync(join(root, 'prisma/migrations/20261226b_items_found_faces_names/migration.sql'), 'utf8')).toBe(itemsFacesSql)
  })

  it('every one has a picture in the app', () => {
    const assets = join(root, '../Hexbound/Hexbound/Resources/Assets.xcassets/Items')
    for (const t of FALLEN_ITEMS) expect(existsSync(join(assets, `${t.imageKey}.imageset`)), t.imageKey).toBe(true)
    for (const t of FALLEN_ITEMS) expect(existsSync(join(root, 'public/items', `${t.catalogId}.png`)), t.catalogId).toBe(true)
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
