// Writes Hexbound/scripts/item_preview.json: what the lore routes answer an
// account that has found two things of three, for the pictures of
// .github/workflows/item-pictures.yml.
// cd backend && npx tsx scripts/item-preview.ts
import { readFileSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import { FALLEN_ITEMS } from '../src/lib/game/fallen-hundred'
import { ITEM_LORE, collectionView, loreView, type CatalogCard, type LoreLang } from '../src/lib/game/item-lore'
import { gearText } from '../src/lib/game/gear-effects'

type Row = { catalog_id: string; item_name: string; item_type: string; rarity: string; item_level: number; image_key: string | null }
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

writeFileSync(join(__dirname, '../../Hexbound/scripts/item_preview.json'), JSON.stringify({
  item: {
    id: 'preview', itemName: shoes.name, itemType: shoes.type, rarity: shoes.rarity, itemLevel: shoes.level,
    baseStats: shoes.stats, sellPrice: shoes.sellPrice, description: shoes.description, catalogId: shoes.catalogId,
    imageKey: shoes.imageKey, durability: 100, maxDurability: 100, specialEffect: gearText(shoes.type, shoes.rarity),
  },
  pages: pages('en'),
  pages_ru: pages('ru'),
  collection: collectionView(found, catalog, 'en'),
}) + '\n')
