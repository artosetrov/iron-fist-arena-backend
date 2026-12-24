import { describe, expect, it, vi } from 'vitest'
import { existsSync, readFileSync } from 'node:fs'
import { join } from 'node:path'

vi.mock('@/lib/prisma', () => ({ prisma: {} }))

import { DUNGEON_LOOT, TROPHY_ITEMS, bossDrops, isTrophyItem, pickBossTrophy } from '@/lib/game/dungeon-loot'

const read = (path: string) => readFileSync(join(__dirname, '../..', path), 'utf8')
const migration = read('prisma/migrations/20261224_dungeon_trophies/migration.sql')
const seed = read('prisma/seed.ts')

describe('dungeon loot table', () => {
  it('names only items the catalog has', () => {
    for (const drops of Object.values(DUNGEON_LOOT)) {
      for (const d of drops) {
        expect(isTrophyItem(d.catalogId) || seed.includes(`catalogId: '${d.catalogId}'`), d.catalogId).toBe(true)
      }
    }
  })

  it('every trophy drops from exactly one boss, and is in the migration as written here', () => {
    const all = Object.values(DUNGEON_LOOT).flat().map((d) => d.catalogId)
    const quote = (s: string) => `'${s.replace(/'/g, "''")}'`
    for (const t of TROPHY_ITEMS) {
      expect(all.filter((id) => id === t.catalogId), t.catalogId).toHaveLength(1)
      const row = [quote(t.catalogId), quote(t.name), quote(t.type), quote(t.rarity), t.level,
        quote(JSON.stringify(t.stats)), t.sellPrice, quote(t.imageKey), quote(t.description)].join(', ')
      expect(migration).toContain(`(${row})`)
    }
  })

  it('trophy art ships with the app', () => {
    const items = join(__dirname, '../../../Hexbound/Hexbound/Resources/Assets.xcassets/Items')
    for (const t of TROPHY_ITEMS) expect(existsSync(join(items, `${t.imageKey}.imageset`)), t.imageKey).toBe(true)
  })

  it('no chance is under 5% (ECONOMY_RULES R6.4) and a boss never passes 100%', () => {
    for (const [id, drops] of Object.entries(DUNGEON_LOOT)) {
      for (const d of drops) expect(d.chance).toBeGreaterThanOrEqual(5)
      for (let floor = 1; floor <= 10; floor++) {
        expect(bossDrops(id, floor).reduce((sum, d) => sum + d.chance, 0)).toBeLessThanOrEqual(100)
      }
    }
  })
})

describe('pickBossTrophy', () => {
  it('drops each item exactly as often as the card says', () => {
    // An even sweep of the roll instead of luck: 10,000 rolls, 0.01% apart.
    for (const [id, drops] of Object.entries(DUNGEON_LOOT)) {
      for (let floor = 1; floor <= 10; floor++) {
        const count: Record<string, number> = {}
        for (let i = 0; i < 10_000; i++) {
          const won = pickBossTrophy(id, floor, () => (i + 0.5) / 10_000)
          if (won) count[won.catalogId] = (count[won.catalogId] ?? 0) + 1
        }
        const expected = Object.fromEntries(drops.filter((d) => d.floor === floor).map((d) => [d.catalogId, d.chance * 100]))
        expect(count).toEqual(expected)
      }
    }
  })

  it('gives nothing for a boss without a trophy or an unknown dungeon', () => {
    expect(pickBossTrophy('training_camp', 1, () => 0)).toBeNull()
    expect(pickBossTrophy('nowhere', 5, () => 0)).toBeNull()
  })
})
