// =============================================================================
// skargath/fingers.ts — who holds the five bones of the hand
// =============================================================================
//
// Art, 2026-12-28: "read the lore, scatter them over the world, among the
// bosses". Each finger lies with the boss the Book gives a reason to hold it
// (pages `the-right-hand` and `the-dragons-lair`; the two must say the same).
//
// The first paying win over the holder gives his finger for certain, also to a
// hero who beat him long ago. Then a chance that grows with every paying win
// without it. One win a UTC day pays, so a dungeon woken for gold is not a
// second try. Shut with the raid behind `skargath_raid`. ECONOMY_RULES R24.

import type { Prisma, PrismaClient } from '@prisma/client'
import { isFeatureOpen } from '../feature-flags'
import { BONES, RAID_FLAG } from './raid'

export type FingerKey = (typeof BONES)[number]

/** Percent, after the first. */
export const FINGER_CHANCE = 25
/** Points added for every paying win without it. */
export const FINGER_PITY = 10

export type Holder =
  | { kind: 'dungeon'; dungeonId: string; floor: number; boss: string }
  | { kind: 'beast'; beastId: string; boss: string }

const THRONE = 'infernal_throne'

/** Who holds what. The thumb is Nyxul's to keep while the Throne is shut. */
export function fingerHolders(throneOpen: boolean): Record<FingerKey, Holder> {
  return {
    pinky: { kind: 'beast', beastId: 'beast_nameless_drowned', boss: 'The Nameless Drowned' },
    ring: { kind: 'dungeon', dungeonId: 'scorched_mines', floor: 10, boss: 'Magroth the Molten King' },
    middle: { kind: 'dungeon', dungeonId: 'fungal_grotto', floor: 10, boss: 'Mycora, the Overgrowth' },
    forefinger: { kind: 'beast', beastId: 'beast_rime_scavenger', boss: 'The Rime Scavenger' },
    thumb: throneOpen
      ? { kind: 'dungeon', dungeonId: THRONE, floor: 10, boss: 'Archfiend Malachar' }
      : { kind: 'dungeon', dungeonId: 'shadow_realm', floor: 10, boss: 'Nyxul, the Whispering Dark' },
  }
}

export async function isThroneOpen(db: Pick<PrismaClient, 'dungeon'>): Promise<boolean> {
  const row = await db.dungeon.findUnique({ where: { slug: THRONE }, select: { isActive: true } })
  return row?.isActive === true
}

/** Who has just fallen. */
export type Slain = { dungeonId: string; floor: number } | { beastId: string }

export function fingerOf(slain: Slain, throneOpen: boolean): { key: FingerKey; boss: string } | null {
  const holders = fingerHolders(throneOpen)
  const key = BONES.find((k) => {
    const h = holders[k]
    return h.kind === 'beast'
      ? 'beastId' in slain && slain.beastId === h.beastId
      : 'dungeonId' in slain && slain.dungeonId === h.dungeonId && slain.floor === h.floor
  })
  return key ? { key, boss: holders[key].boss } : null
}

/** What is remembered of one finger: whether it ever dropped, the paying wins since, the day of the last. */
export interface FingerNote { had: boolean; misses: number; day: string }
type Notes = Partial<Record<FingerKey, FingerNote>>

const utcDay = (at: Date) => at.toISOString().slice(0, 10)

export const fingerChance = (note: FingerNote | undefined): number =>
  note?.had ? Math.min(100, FINGER_CHANCE + FINGER_PITY * note.misses) : 100

/** One win over the holder. `null`: this day has paid already. */
export function settleFinger(
  note: FingerNote | undefined, day: string, roll: number,
): { dropped: boolean; note: FingerNote } | null {
  if (note?.day === day) return null
  const dropped = roll * 100 < fingerChance(note)
  return { dropped, note: { had: note?.had === true || dropped, misses: dropped ? 0 : (note?.misses ?? 0) + 1, day } }
}

/** A finger just won, for the app to show falling out of its holder. */
export interface WonFinger {
  finger: FingerKey
  boss: string
  /** How many of each he has now, in the order of the lock. */
  bones: number[]
}

/** Called once, after a won fight has been settled. Null when there is nothing to take. */
export async function rollFinger(
  db: PrismaClient,
  hero: { id: string; userId: string },
  slain: Slain,
  now: Date = new Date(),
  rng: () => number = Math.random,
): Promise<WonFinger | null> {
  // Most fights are not with a holder: ask nothing of the database for them.
  if (!fingerOf(slain, true) && !fingerOf(slain, false)) return null
  if (!(await isFeatureOpen(RAID_FLAG, hero.userId))) return null
  const held = fingerOf(slain, await isThroneOpen(db))
  if (!held) return null

  return db.$transaction(async (tx) => {
    await tx.skargathHand.upsert({ where: { characterId: hero.id }, create: { characterId: hero.id }, update: {} })
    // Two wins side by side must not both be the day's first.
    await tx.$queryRaw`SELECT 1 FROM skargath_hands WHERE character_id = ${hero.id} FOR UPDATE`
    const row = await tx.skargathHand.findUniqueOrThrow({ where: { characterId: hero.id } })
    const notes = (row.fingerNotes as unknown as Notes | null) ?? {}
    const settled = settleFinger(notes[held.key], utcDay(now), rng())
    if (!settled) return null
    const after = await tx.skargathHand.update({
      where: { characterId: hero.id },
      data: {
        fingerNotes: { ...notes, [held.key]: settled.note } as unknown as Prisma.InputJsonValue,
        ...(settled.dropped ? { [held.key]: { increment: 1 } } : {}),
      },
    })
    return settled.dropped ? { finger: held.key, boss: held.boss, bones: BONES.map((b) => after[b]) } : null
  }, { maxWait: 5_000, timeout: 10_000 })
}

/**
 * For the cards of bosses and beasts: who holds what. Empty while the raid is
 * shut to this player, and when it cannot be read: the cards do without it.
 */
export async function fingerTable(db: PrismaClient, userId: string) {
  const holders = await isFeatureOpen(RAID_FLAG, userId)
    .then(async (open) => (open ? fingerHolders(await isThroneOpen(db)) : null))
    .catch((error) => {
      console.error('finger table:', error)
      return null
    })
  if (!holders) return []
  return BONES.map((finger) => {
    const h = holders[finger]
    return {
      finger,
      boss: h.boss,
      dungeon_id: h.kind === 'dungeon' ? h.dungeonId : null,
      floor: h.kind === 'dungeon' ? h.floor : null,
      beast_id: h.kind === 'beast' ? h.beastId : null,
      chance: FINGER_CHANCE,
    }
  })
}
