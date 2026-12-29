import { describe, expect, it, vi } from 'vitest'
import { readFileSync } from 'node:fs'
import { join } from 'node:path'

vi.mock('@/lib/prisma', () => ({ prisma: {} }))

import { BOSS_MAGIC_RESIST_FACTOR, generateDungeonFloor } from '@/lib/game/dungeon'
import { BOSS_CURVE, bossCurveSql } from '../../scripts/generate-boss-curve-migration'
import { BOSS_CURVE_REAL_GEAR } from '../../scripts/generate-boss-curve-real-gear-migration'

const root = join(__dirname, '../..')
const floors = (slug: string) => Array.from({ length: 10 }, (_, i) => generateDungeonFloor(i + 1, 'normal', slug).enemies[0])

describe('dungeon boss curve', () => {
  it('the migration is the generated one and covers 8 dungeons of 10 floors', () => {
    expect(readFileSync(join(root, 'prisma/migrations/20261225f_boss_curve/migration.sql'), 'utf8')).toBe(bossCurveSql)
    expect(BOSS_CURVE).toHaveLength(80)
  })
  it('inside a dungeon a boss is never clearly weaker than the one before', () => {
    const slugs = [...new Set(BOSS_CURVE.map((r) => r.slug))]
    for (const slug of slugs) {
      const rows = BOSS_CURVE.filter((r) => r.slug === slug)
      rows.slice(1).forEach((r, i) => expect(r.hp * r.damage, `${slug} ${r.floor}`).toBeGreaterThan(rows[i].hp * rows[i].damage * 0.97))
    }
  })
  it('the L30 dungeon carries on from the end of the Forge', () => {
    const pyrox = floors('volcanic_forge')[9]
    const grotto = BOSS_CURVE_REAL_GEAR.filter((r) => r.slug === 'fungal_grotto')
    expect(grotto[0].hp * grotto[0].damage).toBeGreaterThan(pyrox.maxHp * pyrox.str * 0.6)
    expect(grotto[9].hp * grotto[9].damage).toBeGreaterThan(pyrox.maxHp * pyrox.str)
  })
  it('no boss resists magic like armor', () => {
    for (const slug of ['training_camp', 'desecrated_catacombs', 'volcanic_forge']) {
      for (const b of floors(slug)) expect(b.magicResist, b.name).toBeLessThanOrEqual(Math.ceil(b.armor * BOSS_MAGIC_RESIST_FACTOR))
    }
  })
  it('the iOS client lists the HP the server fights with', () => {
    const swift = readFileSync(join(root, '../Hexbound/Hexbound/Models/DungeonInfo.swift'), 'utf8')
    for (const slug of ['desecrated_catacombs', 'volcanic_forge']) {
      for (const b of floors(slug)) expect(swift).toContain(`name: "${b.name}", level: ${b.level}, hp: ${b.maxHp},`)
    }
  })
})
