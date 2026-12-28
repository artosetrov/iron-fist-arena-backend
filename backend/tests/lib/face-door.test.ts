import { readFileSync } from 'node:fs'
import { join } from 'node:path'
import { describe, expect, it, vi } from 'vitest'

vi.mock('@/lib/prisma', () => ({ prisma: {} }))
vi.mock('@prisma/client', () => ({ Prisma: {}, PrismaClient: class {} }))
vi.mock('../../src/lib/game/config', () => ({
  getGameConfig: async (_k: string, fallback: unknown) => fallback,
  getGameConfigs: async (defaults: Record<string, unknown>) => defaults,
}))

import { DICE } from '@/lib/game/balance'
import { diceHitProfile } from '@/lib/game/combat'
import { createDiceState, monsterWard, resolveRound, rollRound } from '@/lib/game/dice'
import { emptyLoadout } from '@/lib/game/dice-loadout'
import {
  FACE_DOOR_LEVEL, KNOT, claimPurse, enterFaceDoor, faceDoorRowId, faceDoorStage, faceDoorView, knotEnemy, knotRefusal,
  loadFaceDoor, moveFaceDoor, parseFaceDoor, purseGold, slayKnot,
} from '@/lib/game/face-door'
import { BUILDING_UNLOCK_LEVELS } from '@/lib/game/tutorial'
import { hero } from '../helpers/talent-sim'

/** The rows the quest lives in, in memory. */
function world() {
  const rows = new Map<string, unknown>()
  const marks = new Set<string>()
  const tx = {
    minigameSession: {
      findUnique: async ({ where }: { where: { id: string } }) => (rows.has(where.id) ? { secretData: rows.get(where.id) } : null),
      upsert: async ({ where, update }: { where: { id: string }; update: { secretData: unknown } }) => { rows.set(where.id, update.secretData) },
    },
    milestoneClaim: {
      createMany: async ({ data: [d] }: { data: Array<{ userId: string; milestoneLevel: number }> }) => {
        const key = `${d.userId}:${d.milestoneLevel}`
        if (marks.has(key)) return { count: 0 }
        marks.add(key)
        return { count: 1 }
      },
    },
  } as never
  return { tx, rows }
}

describe('the door with a face', () => {
  it('opens the tavern together with the quest it is given in', () => {
    expect(BUILDING_UNLOCK_LEVELS.tavern).toBe(FACE_DOOR_LEVEL)
    expect(BUILDING_UNLOCK_LEVELS.dungeon).toBe(FACE_DOOR_LEVEL)
  })

  it('is offered from level 4', () => {
    expect(faceDoorStage(null, 3)).toBe('locked')
    expect(faceDoorStage(null, 4)).toBe('offered')
  })

  it('goes from Gretta to the open door, and the first descent is free once', async () => {
    const { tx } = world()
    expect((await moveFaceDoor(tx, 'h', 4, 'take'))?.step).toBe('taken')
    expect(knotRefusal(KNOT.id, await loadFaceDoor(tx, 'h'))).toBeNull()
    expect(await slayKnot(tx, 'h')).toBe(true)
    expect((await moveFaceDoor(tx, 'h', 4, 'shard'))?.step).toBe('jaw_whole')
    expect(await moveFaceDoor(tx, 'h', 4, 'open')).toEqual({ step: 'open', freeDescent: true })
    expect(await enterFaceDoor(tx, 'h', true)).toEqual({ shut: false, free: true })
    expect(await enterFaceDoor(tx, 'h', true)).toEqual({ shut: false, free: false })
  })

  it('takes no step before its time', async () => {
    const { tx } = world()
    expect(await moveFaceDoor(tx, 'h', 3, 'take')).toBeNull()
    expect(await moveFaceDoor(tx, 'h', 4, 'shard')).toBeNull()
    expect(await moveFaceDoor(tx, 'h', 4, 'open')).toBeNull()
    await moveFaceDoor(tx, 'h', 4, 'take')
    expect(await moveFaceDoor(tx, 'h', 4, 'shard')).toBeNull()
    expect(await enterFaceDoor(tx, 'h', true)).toEqual({ shut: true, free: false })
    expect((await loadFaceDoor(tx, 'h'))?.step).toBe('taken')
  })

  it('answers a step asked for twice with where the quest stands, and gives no second free descent', async () => {
    const { tx } = world()
    await moveFaceDoor(tx, 'h', 4, 'take')
    await slayKnot(tx, 'h')
    expect((await moveFaceDoor(tx, 'h', 4, 'take'))?.step).toBe('knot_slain')
    await moveFaceDoor(tx, 'h', 4, 'shard')
    await moveFaceDoor(tx, 'h', 4, 'open')
    await enterFaceDoor(tx, 'h', true)
    expect(await moveFaceDoor(tx, 'h', 4, 'open')).toEqual({ step: 'open', freeDescent: false })
  })

  it('lets the Knot be fought only on the quest, and die once', async () => {
    const { tx } = world()
    expect(knotRefusal(KNOT.id, null)).toMatch(/Gretta/)
    expect(await slayKnot(tx, 'h')).toBe(false)
    await moveFaceDoor(tx, 'h', 4, 'take')
    expect(knotRefusal('beast_rootmother', await loadFaceDoor(tx, 'h'))).toBeTruthy()
    await slayKnot(tx, 'h')
    expect(await slayKnot(tx, 'h')).toBe(false)
    expect(knotRefusal(KNOT.id, await loadFaceDoor(tx, 'h'))).toMatch(/dead/)
  })

  it('stands open for an app that does not know of it, for good and at the usual price', async () => {
    const { tx } = world()
    expect(await enterFaceDoor(tx, 'h', false)).toEqual({ shut: false, free: false })
    expect(await enterFaceDoor(tx, 'h', true)).toEqual({ shut: false, free: false })
  })

  it('pays each purse of the nest once per account, not per hero, and never before the Knot is dead', async () => {
    const { tx } = world()
    expect(await claimPurse(tx, 'me', 'h1', 0)).toBe('early')
    for (const h of ['h1', 'h2']) { await moveFaceDoor(tx, h, 4, 'take'); if (h === 'h1') expect(await claimPurse(tx, 'me', h, 0)).toBe('early'); await slayKnot(tx, h) }
    expect(await claimPurse(tx, 'me', 'h1', 0)).toBe('paid')
    expect(await claimPurse(tx, 'me', 'h1', 0)).toBe('gone')
    expect(await claimPurse(tx, 'me', 'h2', 0)).toBe('gone')
    expect(await claimPurse(tx, 'me', 'h2', 1)).toBe('paid')
    expect(purseGold(100, 4)).toBeGreaterThan(0)
  })

  it('tells the app which halves of the jaw the hero holds', () => {
    const shards = (step: string) => faceDoorView(parseFaceDoor({ step }), 4, [false, false]).shards
    expect(faceDoorView(null, 4, [false, false])).toMatchObject({ stage: 'offered', shards: [false, false], free_descent: false })
    expect(shards('taken')).toEqual([false, false])
    expect(shards('knot_slain')).toEqual([true, false])
    expect(shards('jaw_whole')).toEqual([true, true])
    expect(parseFaceDoor({ step: 'nonsense' })).toBeNull()
  })

  it('the migration writes the row the code reads', () => {
    const sql = readFileSync(join(__dirname, '../../prisma/migrations/20261228c_face_door_open/migration.sql'), 'utf8')
    expect(sql).toContain(`'${faceDoorRowId('')}' || id`)
    expect(sql).toContain(`level >= ${FACE_DOOR_LEVEL}`)
    expect(parseFaceDoor(JSON.parse(/'(\{.*\})'/.exec(sql)![1]))).toEqual({ step: 'open', freeDescent: false })
  })
})

describe('the Knot', () => {
  const rng = (seed: number) => {
    let a = seed >>> 0
    return () => { a = (a + 0x6d2b79f5) | 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296 }
  }
  /** Win % of a level 4 hero with no talents or runes, on auto play. */
  async function wins(cls: string, rarity: string, n = 400): Promise<number> {
    const foe = knotEnemy()
    const h = hero(cls, 4, rarity, {})
    const d = {
      ...foe, class: 'warrior', vit: Math.round(foe.maxHp / 8), end: Math.round(foe.armor / 2), int: foe.magicResist,
      wis: 5, luk: 5, cha: 1, combatStance: { attack: 'chest', defense: 'chest' },
    }
    const [p, o] = [await diceHitProfile(h, d as never), await diceHitProfile(d as never, h)]
    let won = 0
    for (let i = 0; i < n; i++) {
      const r = rng(i * 7919 + 13)
      const s = createDiceState(
        { id: 'h', name: 'h', maxHp: h.maxHp, hit: p.hit, agi: h.agi, trait: h.trait, gear: h.gear, ...emptyLoadout(), ward: monsterWard(cls, h.maxHp, DICE) } as never,
        { id: 'k', name: 'k', maxHp: foe.maxHp, hit: o.hit, agi: foe.agi, boss: true, ...emptyLoadout() } as never,
        DICE,
      )
      rollRound(s, r)
      for (let g = 0; !s.finished && g < 60; g++) resolveRound(s, r, r)
      if (s.winner === 'p') won++
    }
    return (100 * won) / n
  }

  it('is a fight a level 4 hero in plain gear can lose, and one in good gear hardly can', async () => {
    for (const cls of ['warrior', 'tank', 'rogue', 'mage']) {
      const plain = await wins(cls, 'common')
      expect(plain, cls).toBeGreaterThan(55)
      expect(plain, cls).toBeLessThan(85)
      expect(await wins(cls, 'uncommon'), cls).toBeGreaterThan(90)
    }
  })
})
