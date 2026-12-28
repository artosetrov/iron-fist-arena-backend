import { beforeEach, describe, expect, it, vi } from 'vitest'

const { open } = vi.hoisted(() => ({ open: vi.fn() }))
vi.mock('@/lib/game/feature-flags', () => ({ isFeatureOpen: open }))

import { BONES } from '@/lib/game/skargath/raid'
import {
  FINGER_CHANCE, FINGER_PITY, fingerChance, fingerHolders, fingerOf, fingerTable, rollFinger, settleFinger, type FingerNote,
} from '@/lib/game/skargath/fingers'
import { worldBeast } from '@/lib/game/world-beasts'
import { DUNGEON_LOOT } from '@/lib/game/dungeon-loot'

type Row = Record<string, unknown>
const MYCORA = { dungeonId: 'fungal_grotto', floor: 10 }
const THUMB_AT_NYXUL = { dungeonId: 'shadow_realm', floor: 10 }
const MALACHAR = { dungeonId: 'infernal_throne', floor: 10 }

function world(throneOpen = false) {
  const db = { hand: null as Row | null, asked: 0 }
  const tx = {
    $queryRaw: vi.fn(async () => []),
    skargathHand: {
      upsert: vi.fn(async () => { db.asked++; db.hand ??= { pinky: 0, ring: 0, middle: 0, forefinger: 0, thumb: 0, fingerNotes: {} } }),
      findUniqueOrThrow: vi.fn(async () => structuredClone(db.hand)),
      update: vi.fn(async ({ data }: { data: Row }) => {
        for (const [k, v] of Object.entries(data)) {
          const up = v as { increment?: number }
          db.hand![k] = up.increment ? (db.hand![k] as number) + up.increment : v
        }
        return structuredClone(db.hand)
      }),
    },
  }
  const prisma = {
    ...tx,
    dungeon: { findUnique: vi.fn(async () => ({ isActive: throneOpen })) },
    $transaction: async (run: (t: unknown) => unknown) => run(tx),
  }
  return { db, prisma: prisma as never }
}

const hero = { id: 'hero', userId: 'me' }
const day = (n: number) => new Date(Date.UTC(2027, 0, n, 12))

describe('who holds the fingers', () => {
  it('every holder is really in the game, each finger with one of them', () => {
    for (const throne of [false, true]) {
      const holders = Object.values(fingerHolders(throne))
      expect(new Set(holders.map((h) => h.boss)).size).toBe(BONES.length)
      for (const h of holders) {
        if (h.kind === 'beast') expect(worldBeast(h.beastId)?.name).toBe(h.boss)
        else expect(DUNGEON_LOOT[h.dungeonId]?.some((d) => d.floor === h.floor)).toBe(true)
      }
    }
  })

  it('Nyxul keeps the thumb only while the Throne is shut', () => {
    expect(fingerOf(THUMB_AT_NYXUL, false)?.key).toBe('thumb')
    expect(fingerOf(MALACHAR, false)).toBeNull()
    expect(fingerOf(MALACHAR, true)?.key).toBe('thumb')
    expect(fingerOf(THUMB_AT_NYXUL, true)).toBeNull()
  })

  it('only the last boss of the dungeon holds one', () => {
    expect(fingerOf({ dungeonId: 'fungal_grotto', floor: 9 }, false)).toBeNull()
    expect(fingerOf({ beastId: 'beast_snuffer' }, false)).toBeNull()
  })
})

describe('the chance', () => {
  it('is certain the first time, then grows until it drops', () => {
    expect(fingerChance(undefined)).toBe(100)
    let note = settleFinger(undefined, 'd1', 0.999)!
    expect(note).toEqual({ dropped: true, note: { had: true, misses: 0, day: 'd1' } })
    expect(fingerChance(note.note)).toBe(FINGER_CHANCE)
    note = settleFinger(note.note, 'd2', 0.999)!
    expect(note.dropped).toBe(false)
    expect(fingerChance(note.note)).toBe(FINGER_CHANCE + FINGER_PITY)
    note = settleFinger(note.note, 'd3', 0.34)!
    expect(note.dropped).toBe(true)
    expect(fingerChance(note.note)).toBe(FINGER_CHANCE)
  })

  it('never takes more than nine wins', () => {
    let note: FingerNote = { had: true, misses: 0, day: '' }
    let wins = 0
    for (;;) {
      const s = settleFinger(note, `d${++wins}`, 0.9999)!
      note = s.note
      if (s.dropped) break
    }
    expect(wins).toBe(9)
  })
})

describe('rollFinger', () => {
  beforeEach(() => { open.mockReset().mockResolvedValue(true) })

  it('gives the first one and says how many he has', async () => {
    const { db, prisma } = world()
    expect(await rollFinger(prisma, hero, MYCORA, day(1), () => 0.99))
      .toEqual({ finger: 'middle', boss: 'Mycora, the Overgrowth', bones: [0, 0, 1, 0, 0] })
    expect(db.hand?.middle).toBe(1)
  })

  it('pays one win a day, and the second does not count as a miss', async () => {
    const { db, prisma } = world()
    await rollFinger(prisma, hero, MYCORA, day(1), () => 0)
    expect(await rollFinger(prisma, hero, MYCORA, day(1), () => 0)).toBeNull()
    expect(db.hand?.middle).toBe(1)
    expect((db.hand?.fingerNotes as Row).middle).toEqual({ had: true, misses: 0, day: '2027-01-01' })
    expect(await rollFinger(prisma, hero, MYCORA, day(2), () => 0)).toMatchObject({ bones: [0, 0, 2, 0, 0] })
  })

  it('keeps each finger its own count', async () => {
    const { db, prisma } = world()
    await rollFinger(prisma, hero, MYCORA, day(1), () => 0)
    await rollFinger(prisma, hero, MYCORA, day(2), () => 0.99)
    expect(await rollFinger(prisma, hero, { beastId: 'beast_rime_scavenger' }, day(2), () => 0.99)).toMatchObject({ finger: 'forefinger' })
    expect((db.hand?.fingerNotes as Record<string, FingerNote>).middle.misses).toBe(1)
  })

  it('gives nothing and writes nothing while the raid is shut, or for anybody else', async () => {
    const shut = world()
    open.mockResolvedValue(false)
    expect(await rollFinger(shut.prisma, hero, MYCORA, day(1))).toBeNull()
    expect(await fingerTable(shut.prisma, 'me')).toEqual([])
    expect(shut.db.asked).toBe(0)
    open.mockClear()
    expect(await rollFinger(shut.prisma, hero, { dungeonId: 'fungal_grotto', floor: 3 }, day(1))).toBeNull()
    expect(open).not.toHaveBeenCalled()
  })

  it('the cards name the same holders', async () => {
    const { prisma } = world()
    const table = await fingerTable(prisma, 'me')
    expect(table.map((f) => f.finger)).toEqual([...BONES])
    expect(table.find((f) => f.finger === 'thumb')).toMatchObject({ dungeon_id: 'shadow_realm', floor: 10, beast_id: null, chance: FINGER_CHANCE })
  })
})
