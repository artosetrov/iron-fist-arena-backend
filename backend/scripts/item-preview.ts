// Writes Hexbound/scripts/item_preview.json: what the lore routes answer an
// account that has found two things of three, for the pictures of
// .github/workflows/item-pictures.yml.
// cd backend && npx tsx scripts/item-preview.ts
import { readFileSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import { FALLEN_ITEMS } from '../src/lib/game/fallen-hundred'
import { ITEM_LORE, collectionView, loreView, type CatalogCard, type LoreLang } from '../src/lib/game/item-lore'
import { gearText } from '../src/lib/game/gear-effects'
import { chestOffers } from '../src/lib/game/stash-chest'
import { setBook } from '../src/lib/game/set-book'

type Row = {
  catalog_id: string; item_name: string; item_type: string; rarity: string; item_level: number; image_key: string | null
  base_stats: Record<string, number>; sell_price: number; buy_price: number; description: string | null
  class_restriction?: string | null; special_effect?: string | null; set_name?: string | null
}
const rows: Row[] = JSON.parse(readFileSync(join(__dirname, '../../scripts/items/catalog.json'), 'utf8'))
const catalog: CatalogCard[] = [
  ...rows.map((r) => ({ catalogId: r.catalog_id, itemName: r.item_name, itemType: r.item_type, rarity: r.rarity, itemLevel: r.item_level, imageKey: r.image_key, imageUrl: null })),
  ...FALLEN_ITEMS.map((i) => ({ catalogId: i.catalogId, itemName: i.name, itemType: i.type, rarity: i.rarity, itemLevel: i.level, imageKey: i.imageKey, imageUrl: null })),
]
const found = new Set(catalog.filter((_, n) => n % 3 !== 1).map((i) => i.catalogId))
const shown = ['fallen_dancing_shoes', 'brood_seven_scars_chest']
for (const id of shown) found.add(id)
for (const id of Object.keys(ITEM_LORE)) if (ITEM_LORE[id].set === 'seven_scars') found.add(id)
const cards = new Map(catalog.map((c) => [c.catalogId, c]))
const seen = new Map([...cards].filter(([id]) => found.has(id)))
const pages = (lang: LoreLang) => Object.fromEntries(shown.map((id) => [id, loreView(id, found, seen, lang)]))
const shoes = FALLEN_ITEMS.find((i) => i.catalogId === shown[0])!

// The item card in every state it has, on the catalog's own things (2026-12-27).
let made = 0
function thing(id: string, more: Record<string, unknown> = {}) {
  const r = rows.find((x) => x.catalog_id === id)
  if (!r) throw new Error(`no ${id} in the catalog`)
  return {
    id: `p${made++}`, itemName: r.item_name, itemType: r.item_type, rarity: r.rarity, itemLevel: r.item_level,
    baseStats: r.base_stats, sellPrice: r.sell_price, buyPrice: r.buy_price, description: r.description, catalogId: r.catalog_id,
    classRestriction: r.class_restriction ?? null, specialEffect: r.special_effect ?? null, setName: r.set_name ?? null,
    imageKey: r.image_key, durability: 100, maxDurability: 100, upgradeLevel: 0, isEquipped: false, ...more,
  }
}
const scars = (...slots: string[]) => slots.map((s) => `brood_seven_scars_${s}`)
const mask = (more = {}) => thing('helm_dragon_visage', more)
const worn = mask({ upgradeLevel: 7, isEquipped: true })
const potion = { ...mask(), itemName: 'Stamina Potion', itemType: 'consumable', rarity: 'uncommon', baseStats: null, catalogId: null,
  description: 'Gives back 60 stamina', imageKey: 'stamina_potion_medium', consumableType: 'stamina_potion_medium', quantity: 3, sellPrice: 63, buyPrice: 250 }
const states = [
  { name: 'worse', item: mask(), worn },
  { name: 'better', item: thing('helm_ascendant_crown'), worn },
  { name: 'empty slot', item: thing('ring_blood_ruby'), worn: null },
  { name: 'too early', item: thing('helm_ascendant_crown'), worn, level: 20 },
  { name: 'not yours', item: thing('brood_spore_whisper_helmet', { classRestriction: 'mage' }), worn },
  { name: 'zero wear', item: mask({ durability: 0 }), worn: null },
  { name: 'worn', item: worn, worn: null },
  { name: 'worn nearly broken', item: { ...worn, durability: 18 }, worn: null },
  { name: 'worn max', item: { ...worn, upgradeLevel: 10 }, worn: null },
  { name: 'anvil', item: mask({ upgradeLevel: 8, isEquipped: true }), worn: null, asks: 'upgrade' },
  { name: 'anvil success', item: mask({ upgradeLevel: 9, isEquipped: true }), worn: null, outcome: 'success' },
  { name: 'anvil dropped', item: mask({ upgradeLevel: 7, isEquipped: true }), worn: null, outcome: 'dropped' },
  { name: 'sell', item: mask(), worn, asks: 'sell' },
  { name: 'shop', item: thing('helm_dread_visor', { buyPrice: 3000 }), worn, mode: 'shop' },
  { name: 'shop short', item: thing('helm_dread_visor', { buyPrice: 12100 }), worn, mode: 'shop' },
  { name: 'shop potion', item: { ...potion, quantity: null }, worn: null, mode: 'shop' },
  { name: 'potion', item: potion, worn: null },
  { name: 'drop', item: thing('helm_mystic_hood'), worn, mode: 'drop' },
  { name: 'in the chest', item: mask(), worn: null, mode: 'chest' },
  { name: 'rival', item: worn, worn: null, mode: 'rival' },
  { name: 'set second piece', item: thing(scars('helmet')[0]), worn: mask(), wearing: scars('chest') },
  { name: 'set worn three', item: thing(scars('gloves')[0], { isEquipped: true, upgradeLevel: 2 }), worn: null, wearing: scars('helmet', 'chest', 'gloves') },
  { name: 'set full', item: thing(scars('chest')[0], { isEquipped: true }), worn: null, wearing: scars('helmet', 'chest', 'gloves', 'belt', 'boots') },
  { name: 'set weapon', item: thing(scars('weapon')[0]), worn: null, wearing: scars('helmet', 'chest', 'gloves', 'belt', 'boots') },
  { name: 'set breaks', item: thing('helm_ascendant_crown'), worn: thing(scars('helmet')[0], { isEquipped: true }), wearing: scars('helmet', 'chest', 'gloves', 'belt', 'boots') },
  { name: 'set frost', item: thing('brood_frozen_wrath_boots'), worn: null },
  { name: 'set eclipse', item: thing('brood_black_sun_weapon'), worn: null },
  { name: 'set hide', item: thing('brood_skargaths_hide_chest'), worn: null },
]
const bag = [
  ...scars('helmet', 'chest', 'gloves', 'belt', 'boots', 'weapon').map((id) => thing(id)),
  thing('helm_dragon_visage'), thing('ring_blood_ruby'), thing('brood_frozen_wrath_boots'), thing('helm_dread_visor'),
]
const mine = [...scars('helmet', 'chest', 'gloves'), 'brood_frozen_wrath_boots']

writeFileSync(join(__dirname, '../../Hexbound/scripts/item_preview.json'), JSON.stringify({
  item: {
    id: 'preview', itemName: shoes.name, itemType: shoes.type, rarity: shoes.rarity, itemLevel: shoes.level,
    baseStats: shoes.stats, sellPrice: shoes.sellPrice, description: shoes.description, catalogId: shoes.catalogId,
    imageKey: shoes.imageKey, durability: 100, maxDurability: 100, specialEffect: gearText(shoes.type, shoes.rarity),
  },
  pages: pages('en'),
  pages_ru: pages('ru'),
  collection: collectionView(found, catalog, 'en'),
  cards: states, bag,
  sets: setBook('warrior', 42, new Set(mine), scars('helmet', 'chest')),
  chests: chestOffers(0),
}) + '\n')
