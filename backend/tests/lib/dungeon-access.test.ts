import { describe, expect, it, vi } from 'vitest'

vi.mock('@/lib/prisma', () => ({ prisma: {} }))

import { generateDungeonFloor } from '@/lib/game/dungeon'
import { dungeonGate, dungeonLine } from '@/lib/game/dungeon-access'

const SERVED = [
  { slug: 'fungal_grotto', levelReq: 30, _count: { bosses: 10 } },
  { slug: 'scorched_mines', levelReq: 35, _count: { bosses: 8 } },
]
/** `beaten`: the furthest boss of each dungeon this hero has felled. */
function world(beaten: Record<string, number> = {}, served = SERVED) {
  return {
    dungeon: { findMany: vi.fn(async () => served) },
    dungeonProgress: {
      findUnique: vi.fn(async ({ where }: { where: { characterId_dungeonId: { dungeonId: string } } }) => {
        const bossIndex = beaten[where.characterId_dungeonId.dungeonId]
        return bossIndex === undefined ? null : { bossIndex }
      }),
    },
  } as never
}

describe('which dungeons are open to a hero', () => {
  it('stand in one line: the three in the code, then the ones on the map', async () => {
    expect((await dungeonLine(world())).map((d) => `${d.slug} ${d.level}`)).toEqual([
      'training_camp 1', 'desecrated_catacombs 10', 'volcanic_forge 20', 'fungal_grotto 30', 'scorched_mines 35',
    ])
  })

  it('the first asks for nothing, the next for the last boss before it', async () => {
    expect(await dungeonGate(world(), 'hero', 'training_camp')).toBe('open')
    expect(await dungeonGate(world({ training_camp: 9 }), 'hero', 'desecrated_catacombs')).toBe('locked')
    expect(await dungeonGate(world({ training_camp: 10 }), 'hero', 'desecrated_catacombs')).toBe('open')
    expect(await dungeonGate(world({ training_camp: 10 }), 'hero', 'fungal_grotto')).toBe('locked')
    expect(await dungeonGate(world({ fungal_grotto: 10 }), 'hero', 'scorched_mines')).toBe('open')
  })

  it('one that is off the map, or was never there, is no dungeon', async () => {
    const cleared = { training_camp: 10, desecrated_catacombs: 10, volcanic_forge: 10, fungal_grotto: 10, scorched_mines: 10 }
    for (const slug of ['clockwork_citadel', 'nowhere', 'constructor', '']) {
      expect(await dungeonGate(world(cleared), 'hero', slug), slug).toBe('unknown')
    }
    expect(() => generateDungeonFloor(1, 'normal', 'clockwork_citadel')).toThrow()
    expect(() => generateDungeonFloor(1, 'normal', 'constructor')).toThrow()
  })
})
