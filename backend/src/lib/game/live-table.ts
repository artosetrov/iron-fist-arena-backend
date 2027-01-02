// =============================================================================
// live-table.ts — a live duel between the database and the /pvp/live/* routes
// =============================================================================
//
// The rules are in live-duel.ts and touch nothing. Here: load the duel and the
// caller's seat, let the clock do what is due, let the route make its move,
// write the state once, and answer in the words the app's duel screen already
// reads (/pvp/match/start, /pvp/dice/act, /pvp/dice/resolve).

import { NextResponse } from 'next/server'
import { Prisma, type PvpMatch } from '@prisma/client'
import { prisma } from '@/lib/prisma'
import { loadLiveMatch, saveDiceMatch } from './dice-match'
import type { DiceStoredRound } from './dice-record'
import type { DiceState, SideId } from './dice'
import { findRound, liveInfo, liveView, roundEvents, runClock, type LiveRound } from './live-duel'
import { forfeitMatchNow } from './pvp-forfeit'
import { pvpMatchKind } from './pvp-match-kind'
import { runeInfoFor } from './dice-loadout'
import { diceTableFor } from './dice-tables'
import { wearableFrame } from './portrait-frames'
import { wornHall } from './hero-halls'
import { wornNest } from './dice-nests'
import { loadWornLook, type WornLook } from './worn-look'

/** How a duel that is no longer fought came to its end, for whoever still asks. */
export type LiveOver =
  /** Fought to the last blow. */
  | 'finished'
  /** The owner of the table left it: the duel is his loss. */
  | 'walkout'
  /** Nobody ended it in time. */
  | 'expired'

export interface LiveTable {
  match: PvpMatch
  state: DiceState
  seat: SideId
  now: number
  /** Still being fought: not settled, not out of time. */
  open: boolean
  /** Every fought round, those of this request included. */
  rounds: DiceStoredRound[]
}

export interface LiveMove {
  /** The state moved and has to be written. */
  changed?: boolean
  /** A round fought by this move. */
  round?: LiveRound | null
  /** Built after the write went through, from the table as it now stands. */
  respond: () => NextResponse | Promise<NextResponse>
}

const TRIES = 4

export function liveOver(table: Pick<LiveTable, 'match' | 'state' | 'open'>): LiveOver | null {
  if (table.state.finished) return 'finished'
  if (table.open) return null
  return table.match.status === 'completed' ? 'walkout' : 'expired'
}

/**
 * One request against a live duel. `play` may run more than once: when the
 * other fighter wrote first, the table is read again and the move replayed.
 */
export async function withLiveTable(
  userId: string,
  matchId: unknown,
  play: (table: LiveTable) => LiveMove | Promise<LiveMove>,
): Promise<NextResponse> {
  for (let attempt = 0; attempt < TRIES; attempt++) {
    const loaded = await loadLiveMatch(userId, matchId)
    if (!loaded.ok) return loaded.res
    const { match, state, seat } = loaded
    const now = Date.now()
    const timedOut = !!match.interactiveTimeoutAt && match.interactiveTimeoutAt.getTime() < now
    const table: LiveTable = {
      match, state, seat, now,
      open: match.status === 'in_progress' && !timedOut,
      rounds: Array.isArray(match.interactiveChoices) ? [...(match.interactiveChoices as unknown as DiceStoredRound[])] : [],
    }

    let changed = false
    const fought: LiveRound[] = []
    if (table.open) {
      const tick = runClock(state, now, match.id)
      if (tick.walkout) {
        // The owner let the table stand: it is lost as any duel he walks out of.
        await forfeitMatchNow(prisma, match.id, match.player1Id)
        continue
      }
      changed = tick.changed
      if (tick.round) fought.push(tick.round)
    }

    const move = await play(table)
    changed = changed || move.changed === true || !!move.round
    if (move.round) fought.push(move.round)
    for (const round of fought) table.rounds.push(round.stored)

    if (changed && table.open) {
      const last = fought[fought.length - 1]
      const saved = await saveDiceMatch(match, state, last ? {
        interactiveChoices: table.rounds as unknown as Prisma.InputJsonValue,
        interactiveStrikeIndex: last.round,
        turnsTaken: last.round,
      } : {})
      if (!saved) continue
    }
    return move.respond()
  }
  return NextResponse.json({ error: 'The table is busy, try again', code: 'LIVE_BUSY' }, { status: 409 })
}

/** The chairs, the clocks and how it ended, for the caller's seat. */
export function liveStatus(table: LiveTable) {
  return { ...liveInfo(table.state, table.seat, table.now), over: liveOver(table) }
}

/** Who won, as a hero's id; null while it is fought. A walkout is the far seat's win. */
function winnerId(table: LiveTable): string | null {
  const { state, match } = table
  if (state.finished) return state.winner === 'p' ? state.p.id : state.o.id
  return liveOver(table) === 'walkout' ? match.player2Id : null
}

/**
 * The answer to "what became of round `round`": fought (its events, read from
 * the caller's seat, and the table after it), or still open.
 * The shape of /pvp/dice/resolve, plus `resolved` and `live`.
 */
export function roundAnswer(table: LiveTable, round: number) {
  const { state, seat } = table
  const dice = liveView(state, seat)
  const live = liveStatus(table)
  const record = findRound(table.rounds, round)
  if (!record) {
    // Not fought, and never will be: the duel ended some other way.
    if (live.over) {
      return { resolved: true, round, events: [], dice, match_finished: true, winner_id: winnerId(table), resync: true, live }
    }
    return { resolved: false, round, live }
  }
  // The app plays one round and steps to the next; if the table has gone further
  // than that, it is shown as it stands and nothing in between is replayed.
  const inStep = state.finished ? record === table.rounds[table.rounds.length - 1] : state.round === round + 1
  return {
    resolved: true,
    round,
    events: inStep ? roundEvents(record, seat) : [],
    dice,
    match_finished: state.finished || live.over !== null,
    winner_id: winnerId(table),
    resync: !inStep,
    live,
  }
}

const HERO = {
  id: true, characterName: true, class: true, origin: true, gender: true, level: true,
  avatar: true, portraitFrame: true, heroHall: true, diceNest: true,
} as const

/**
 * The table as the app's duel screen opens on it: the shape of /pvp/match/start,
 * read from the caller's seat (he is `attacker`, his rival `defender`).
 *
 * `opensScreen`: also what each is seen striking and guarding with (`worn`), for
 * the one who sits down. The owner has it from /pvp/match/start, and while he
 * waits he asks for the table every second: no gear is read for that.
 */
export async function tableAnswer(table: LiveTable, opensScreen = false) {
  const { match, state, seat } = table
  const [heroes, ownerLook, guestLook] = await Promise.all([
    prisma.character.findMany({
      where: { id: { in: [match.player1Id, ...(match.player2Id ? [match.player2Id] : [])] } },
      select: HERO,
    }),
    opensScreen ? loadWornLook(prisma, match.player1Id) : null,
    opensScreen && match.player2Id ? loadWornLook(prisma, match.player2Id) : null,
  ])
  const owner = heroes.find((h) => h.id === match.player1Id)
  const guest = heroes.find((h) => h.id === match.player2Id)
  if (!owner || !guest) return null
  const card = (hero: typeof owner, side: SideId, look: WornLook | null) => ({
    id: hero.id,
    character_name: hero.characterName,
    class: hero.class,
    origin: hero.origin,
    level: hero.level,
    avatar: hero.avatar,
    frame: wearableFrame(hero.portraitFrame),
    hero_hall: wornHall(hero.heroHall, hero.level),
    dice_nest: wornNest(hero.diceNest),
    ...(opensScreen ? { worn: look } : {}),
    gender: hero.gender,
    is_bot: false,
    max_hp: state[side].maxHp,
    current_hp: state[side].hp,
  })
  return {
    match_id: match.id,
    max_rounds: state.cfg.MAX_ROUNDS,
    opponent_type: 'pvp',
    match_kind: pvpMatchKind(match.matchType, match.isRevenge),
    attacker: seat === 'p' ? card(owner, 'p', ownerLook) : card(guest, 'o', guestLook),
    defender: seat === 'p' ? card(guest, 'o', guestLook) : card(owner, 'p', ownerLook),
    dice: liveView(state, seat),
    rune_info: runeInfoFor({ atk: state.p.atk, grd: state.p.grd }, { atk: state.o.atk, grd: state.o.grd }),
    // Both sit at one table: the one it was opened against, as in a duel fought alone.
    dice_table: diceTableFor({ opponentType: 'pvp', defenderClass: guest.class }),
    live: liveStatus(table),
  }
}
