import { describe, expect, it, vi } from 'vitest'
import {
  DICE_NESTS, NEST_CHANCE, NEST_PITY, bossNestFor, bossNestTable, diceNestByKey, nestChance, ownedNests, rollBossNest, wornNest,
} from '../../src/lib/game/dice-nests'
import { HERO_HALLS } from '../../src/lib/game/hero-halls'
import { bossDrops } from '../../src/lib/game/dungeon-loot'

function fakeDb(o: { nests?: string[]; halls?: string[]; misses?: Record<string, number> } = {}) {
  const nests = new Set(o.nests ?? [])
  const state = { nests, notes: { ...(o.misses ?? {}) } as Record<string, number> }
  const db = {
    cosmetic: {
      findMany: vi.fn(async ({ where }: { where: { type: string } }) =>
        (where.type === 'nest' ? [...nests] : o.halls ?? []).map((refId) => ({ refId }))),
      findFirst: vi.fn(async ({ where }: { where: { refId: string } }) => (nests.has(where.refId) ? { id: 'x' } : null)),
      create: vi.fn(async ({ data }: { data: { refId: string } }) => { nests.add(data.refId) }),
    },
    dungeonProgress: {
      findUnique: vi.fn(async () => ({ trophyMisses: state.notes })),
      updateMany: vi.fn(async ({ data }: { data: { trophyMisses: Record<string, number> } }) => { state.notes = data.trophyMisses }),
    },
  }
  return { state, db: db as never }
}
const hero = { id: 'h', userId: 'u' }

describe('dice nests', () => {
  it('has one nest for every hall and nine of its own', () => {
    expect(new Set(DICE_NESTS.map((n) => n.key)).size).toBe(DICE_NESTS.length)
    expect(DICE_NESTS).toHaveLength(HERO_HALLS.length + 9)
    for (const h of HERO_HALLS) expect(diceNestByKey(h.key), h.key).toBeDefined()
  })
  it('sells the nest of every gold and gem hall, for less than the hall', () => {
    for (const h of HERO_HALLS) {
      const s = diceNestByKey(h.key)!.source
      if (h.source.kind !== 'shop') { expect(s.kind).toBe('hall'); continue }
      expect(s.kind === 'shop' && s.currency === h.source.currency && s.price < h.source.price / 2, h.key).toBe(true)
    }
  })
  it('hangs seven nests on bosses that are there', () => {
    const bosses = DICE_NESTS.filter((n) => n.source.kind === 'boss')
    expect(bosses).toHaveLength(7)
    for (const n of bosses) {
      if (n.source.kind !== 'boss') continue
      expect(bossDrops(n.source.dungeonSlug, n.source.floor).length, n.key).toBeGreaterThan(0)
      expect(bossNestFor(n.source.dungeonSlug, n.source.floor)?.key).toBe(n.key)
    }
    expect(bossNestFor('training_camp', 10)).toBeNull()
    // What a boss's card promises is what the roll reads.
    expect(bossNestTable().map((n) => bossNestFor(n.dungeon_id, n.floor)?.key)).toEqual(bosses.map((n) => n.key))
  })
  it('draws only the nests it knows', () => {
    expect(wornNest(null)).toBeNull()
    expect(wornNest('retired')).toBeNull()
    expect(wornNest('n-worm')).toBe('n-worm')
  })
  it('lends the nests of the halls that are his', async () => {
    const owned = await ownedNests(fakeDb({ nests: ['n-axe'], halls: ['storm', 'crypt'] }).db, 'u', 12)
    expect([...owned].sort()).toEqual(['barracks', 'cell', 'crypt', 'n-axe', 'storm'])
  })
  it('gets likelier with every empty win and drops once', async () => {
    expect(nestChance(0)).toBe(NEST_CHANCE)
    expect(nestChance(3)).toBe(NEST_CHANCE + 3 * NEST_PITY)
    expect(nestChance(99)).toBe(100)
    const { db, state } = fakeDb({ misses: { trophy_venom_vial: 2 } })
    expect(await rollBossNest(db, hero, 'training_camp', 3, () => 0.12)).toBeNull()
    expect(state.notes).toEqual({ trophy_venom_vial: 2, 'nest:n-spider': 1 })
    const won = await rollBossNest(db, hero, 'training_camp', 3, () => 0.12)
    expect(won).toMatchObject({ key: 'n-spider', boss: 'Cave Spider', kill: 2, chance: 15 })
    expect(state.nests.has('n-spider')).toBe(true)
    expect(await rollBossNest(db, hero, 'training_camp', 3, () => 0)).toBeNull()
    expect(await rollBossNest(db, hero, 'training_camp', 4, () => 0)).toBeNull()
  })
})
