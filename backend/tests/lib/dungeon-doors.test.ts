import { describe, expect, it, vi } from 'vitest'

vi.mock('@/lib/prisma', () => ({ prisma: {} }))
vi.mock('@prisma/client', () => ({ Prisma: {}, PrismaClient: class {} }))

import { DUNGEON_PAY, LEVEL_GAP } from '@/lib/game/balance'
import { beastDoors, builtInDoors, doorBosses } from '@/lib/game/dungeon-doors'
import { bossPay } from '@/lib/game/dungeon-pay'
import { WORLD_BEASTS } from '@/lib/game/world-beasts'

describe('what stands on a boss\'s door', () => {
  it('the three dungeons of the code, ten doors each, paid by the boss level', () => {
    const doors = builtInDoors(14, DUNGEON_PAY, LEVEL_GAP)
    expect(doors.map((d) => d.dungeon_id)).toEqual(['training_camp', 'desecrated_catacombs', 'volcanic_forge'])
    for (const d of doors) expect(d.bosses.map((b) => b.floor)).toEqual([1, 2, 3, 4, 5, 6, 7, 8, 9, 10])
    const lich = doors[1].bosses[9]
    expect(lich).toEqual({ floor: 10, level: 20, ...bossPay({ level: 20, floor: 10 }), level_gap: { levels: 6, hero_blow: -25, boss_blow: 25, even_level: 19 } })
  })
  it('a boss at the hero\'s level or one above carries no line; without a hero nobody does', () => {
    const [camp, catacombs] = builtInDoors(14, DUNGEON_PAY, LEVEL_GAP)
    expect(camp.bosses.every((b) => b.level_gap === null)).toBe(true)
    expect(catacombs.bosses.map((b) => b.level_gap?.boss_blow ?? 0)).toEqual([0, 0, 0, 0, 0, 0, 5, 10, 15, 25])
    expect(builtInDoors(null, DUNGEON_PAY, LEVEL_GAP).flatMap((d) => d.bosses).every((b) => b.level_gap === null)).toBe(true)
  })
  it('a new hero sees no line in the Training Camp, whatever its bosses\' levels', () => {
    const [camp, catacombs] = builtInDoors(2, DUNGEON_PAY, LEVEL_GAP)
    expect(camp.bosses.map((b) => b.level)).toEqual([1, 2, 3, 4, 5, 6, 7, 8, 9, 10])
    expect(camp.bosses.every((b) => b.level_gap === null)).toBe(true)
    // The first boss of the Catacombs is of level ten and stays plain too; the next one is not.
    expect(catacombs.bosses[0]).toMatchObject({ level: 10, level_gap: null })
    expect(catacombs.bosses[1]).toMatchObject({ level: 11, level_gap: { levels: 9, hero_blow: -40, boss_blow: 40 } })
  })
  it('a dungeon of the database and the beasts read the same rule', () => {
    const rows = doorBosses([{ floor: 1, level: 30 }, { floor: 2, level: 30 }], 26, DUNGEON_PAY, LEVEL_GAP)
    expect(rows[0].level_gap).toMatchObject({ levels: 4, hero_blow: -15, boss_blow: 15 })
    // Two doors: the first pays two fifths of an arena win, the last a whole one.
    expect(rows.map((r) => r.gold)).toEqual([bossPay({ level: 30, floor: 1, floors: 2 }).gold, bossPay({ level: 30, floor: 2, floors: 2 }).gold])
    const beasts = beastDoors(30, DUNGEON_PAY, LEVEL_GAP)
    expect(beasts).toHaveLength(WORLD_BEASTS.length)
    expect(beasts[0].level_gap).toBeNull()
    expect(beasts[1]).toMatchObject({ beast_id: 'beast_pool_keeper', level: 32, level_gap: { levels: 2, hero_blow: -5, boss_blow: 5 } })
  })
})
