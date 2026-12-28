// =============================================================================
// world-deeds.ts — what a spot's own business beyond the wall pays
// =============================================================================
//
// Every spot of the open world has a small game of its own, a "deed": a puzzle,
// a throw of the arena dice, a steady hand. The game runs in the app, so how it
// went is reported, not known. The server owns everything that has a price:
// what a go costs, whether the place still pays today, and how much.
//
// A place pays gold and XP once per UTC day per account (its heroes share one
// wallet, and the account remembers it, not the hero: account-day.ts). A go at
// a place that still pays costs its stamina; once the place has paid, playing
// it again that day is free and pays nothing. Nothing here
// can tell a played win from a claimed one, so the day's sum is what holds the
// economy: ECONOMY_RULES R20, tests/economy/world-deeds-share.test.ts.
//
// Closed to everybody until the `world_deeds` flag opens it (`isFeatureOpen`).
//
// Every game has ten notches of difficulty (`DEED_NOTCHES`, 2026-12-27). A win
// on the highest open one opens the next, at most one a day at a place. What is
// open is the account's, like the pay: a mark for every notch opened.
//
// One kind of place is not a game but a fight (`duel`): the Crossroads, where
// another player's hero waits. It is fought on the arena's dice board like
// every fight in the game, so there the server does know who won. Its go is
// opened here like any other, and settled by the fight: lib/game/deed-duel.ts.

import type { Prisma, PrismaClient } from '@prisma/client'
import { ANY_NOTCH_MARK, deedPaidMark, readNotchMark, takenToday, utcDayStart } from './account-day'
import { GOLD_REWARDS, levelScaledReward, XP_REWARDS } from './balance'

export const DEED_FLAG = 'world_deeds'
export const DEED_GAME_TYPE = 'world_deed'
/** A puzzle may be thought over; the stamina is spent either way. */
export const DEED_SESSION_TTL_SEC = 1800
/** The least a reported win pays: push-your-luck games bank less than the top. */
export const DEED_MIN_SHARE = 0.1
/** A deed teaches half of what its share of an arena win would: fights stay the way to level (R20). */
export const DEED_XP_PART = 0.5

/** Notches of difficulty at a place, 1 the easiest. The third is what the games were before there were any. */
export const DEED_NOTCHES = 10
/** Gold a clean win adds for every notch over the first (R20). XP does not grow. */
export const DEED_NOTCH_GOLD = 0.02
/** A win worth less of the place's pay than this opens no new notch: a pot taken at the first guard is no climb. */
export const DEED_NOTCH_SHARE = 0.5

export interface WorldDeed {
  /** The spot's id on the deeds page (`WorldDeed.id` in the app). */
  id: string
  /** Its number in the account's marks (account-day.ts), 1 to 99: a new place takes the next one, none is ever reused. */
  mark: number
  /** `WorldSpot.name` in the app (WorldMap.swift). */
  spot: string
  /** Hero level the place opens at. */
  level: number
  /** Stamina for a go while the place still pays today. */
  stamina: number
  /** Gold and XP of a clean win, as shares of an arena win at the hero's level (XP then by DEED_XP_PART). */
  gold: number
  xp: number
  /** A fight against another player's hero, on the arena's dice board (lib/game/deed-duel.ts). */
  duel?: true
  /** One button and nothing to be good at, or nobody else to pick: no notches. */
  plain?: true
  /** Not a spot of the map but somebody who walks it: Your Outline, the hero's own copy (lib/game/deed-duel.ts). */
  walker?: true
}

// Half of the prototype's sample shares, the bridge and the two locks cut
// further: a full round of every place a level-30 hero can reach is about 3.5
// arena wins of gold and 1.6 of XP. Levels and stamina are the prototype's.
// The sums these numbers must keep are ECONOMY_RULES R20; change them only
// together with tests/economy/world-deeds-share.test.ts.
export const WORLD_DEEDS: readonly WorldDeed[] = [
  { id: 'stones', mark: 1, spot: 'Standing Stones', level: 1, stamina: 5, gold: 0.15, xp: 0.15 },
  { id: 'sword', mark: 2, spot: "The Giant's Sword", level: 1, stamina: 0, gold: 0.05, xp: 0.1 },
  { id: 'pines', mark: 3, spot: 'Pine Trail', level: 1, stamina: 5, gold: 0.15, xp: 0.15 },
  { id: 'lantern', mark: 4, spot: 'The Hanged Lantern', level: 1, stamina: 0, gold: 0, xp: 0.05, plain: true },
  { id: 'bones', mark: 5, spot: 'Beast Bones', level: 4, stamina: 5, gold: 0.25, xp: 0.15 },
  { id: 'wreck', mark: 6, spot: 'The Wreck', level: 4, stamina: 0, gold: 0.3, xp: 0.3 },
  { id: 'rock', mark: 7, spot: 'The Lone Rock', level: 4, stamina: 0, gold: 0.05, xp: 0.05, plain: true },
  { id: 'shallows', mark: 8, spot: 'The Shallows', level: 4, stamina: 0, gold: 0.1, xp: 0.1 },
  { id: 'burrow', mark: 9, spot: 'Root Burrow', level: 4, stamina: 5, gold: 0.15, xp: 0.15 },
  { id: 'cart', mark: 10, spot: 'The Lost Cart', level: 6, stamina: 0, gold: 0.15, xp: 0.1 },
  { id: 'colossus', mark: 11, spot: 'The Fallen Colossus', level: 10, stamina: 5, gold: 0.2, xp: 0.15 },
  { id: 'ice', mark: 12, spot: 'Glacier Edge', level: 10, stamina: 5, gold: 0.15, xp: 0.15 },
  { id: 'graves', mark: 13, spot: 'The Drowned Yard', level: 10, stamina: 5, gold: 0.15, xp: 0.15 },
  { id: 'cross', mark: 14, spot: 'The Crossroads', level: 10, stamina: 10, gold: 0.4, xp: 0.4, duel: true },
  { id: 'mill', mark: 15, spot: 'The Old Mill', level: 20, stamina: 5, gold: 0.2, xp: 0.15 },
  { id: 'camp', mark: 16, spot: 'The Bridge Camp', level: 20, stamina: 10, gold: 0.5, xp: 0.25 },
  { id: 'skull', mark: 17, spot: 'Horned Skull', level: 20, stamina: 5, gold: 0.15, xp: 0.15 },
  { id: 'shore', mark: 18, spot: 'Cracked Shore', level: 20, stamina: 5, gold: 0.25, xp: 0.2 },
  { id: 'pool', mark: 19, spot: 'Glow Pool', level: 30, stamina: 10, gold: 0.1, xp: 0.2 },
  { id: 'gallery', mark: 20, spot: 'The Old Gallery', level: 35, stamina: 0, gold: 0.35, xp: 0.35 },
  { id: 'wheel', mark: 21, spot: 'The Great Wheel', level: 42, stamina: 0, gold: 0.1, xp: 0.1 },
  { id: 'tower', mark: 22, spot: 'The Watchtower', level: 45, stamina: 5, gold: 0.15, xp: 0.15 },
  { id: 'bell', mark: 23, spot: 'Buried Bell', level: 45, stamina: 5, gold: 0.15, xp: 0.15 },
  // Whoever wins against himself learns more than he earns: the map has 0.05 of a win of gold left (R20).
  { id: 'shadow', mark: 24, spot: 'Your Outline', level: 15, stamina: 0, gold: 0.05, xp: 0.1, duel: true, plain: true, walker: true },
]

export const worldDeed = (id: string): WorldDeed | undefined => WORLD_DEEDS.find((d) => d.id === id)

/** What a go's session row remembers (`minigame_sessions.secret_data`). */
export interface DeedGo {
  /** The place. */
  deed: string
  /** Whether the place still paid when the go was opened. */
  pays: boolean
  /** The hero's level then: a win pays what the start promised. */
  level: number
  /** The stamina the go took. */
  stamina: number
  /** The notch it is played on. None: an app older than the notches, or a place that has none. */
  notch?: number
  /** A duel: the hero who waits there (a character id). */
  rival?: string
  /** A duel: the fight this go was spent on (a pvp_matches id). One go, one fight. */
  match?: string
}

export const isNotch = (n: unknown): n is number =>
  typeof n === 'number' && Number.isInteger(n) && n >= 1 && n <= DEED_NOTCHES

export function parseDeedGo(data: unknown): DeedGo | null {
  if (!data || typeof data !== 'object') return null
  const go = data as Partial<DeedGo>
  if (typeof go.deed !== 'string' || typeof go.level !== 'number') return null
  return {
    deed: go.deed, pays: go.pays === true, level: go.level, stamina: Number(go.stamina) || 0,
    ...(isNotch(go.notch) ? { notch: go.notch } : {}),
    ...(typeof go.rival === 'string' ? { rival: go.rival } : {}),
    ...(typeof go.match === 'string' ? { match: go.match } : {}),
  }
}

/**
 * How well it went, as the app reports it: 1 is a clean win, bounded to
 * DEED_MIN_SHARE…1. No share, or one that is no number, is a clean win: the
 * report is not trusted either way, the day's sum is the guard (R20).
 */
export function deedShare(reported: unknown): number {
  if (typeof reported !== 'number' || !Number.isFinite(reported)) return 1
  return Math.min(1, Math.max(DEED_MIN_SHARE, reported))
}

/**
 * What a win at this place pays a hero of this level. Gold in fives; XP never
 * falls under half, so a careful win still teaches.
 *
 * A banked win is its share of the clean win's gold as the app was told it,
 * again in fives: the page counts the pot on the bridge the same way from the
 * same number, so what it shows and what is paid agree to the coin.
 */
export function deedPay(deed: WorldDeed, level: number, share = 1, notch = 1): { gold: number; xp: number } {
  const part = deedShare(share)
  const clean = Math.round(levelScaledReward(GOLD_REWARDS.PVP_WIN_BASE, level) * deed.gold * (1 + DEED_NOTCH_GOLD * (notch - 1)) / 5) * 5
  const xp = levelScaledReward(XP_REWARDS.PVP_WIN_XP, level) * deed.xp * DEED_XP_PART * Math.max(part, 0.5)
  return { gold: Math.round(clean * part / 5) * 5, xp: Math.round(xp) }
}

/** A full round at this level: every place the hero can reach, each won clean on the same notch. */
export function deedRound(level: number, notch = 1): { gold: number; xp: number; stamina: number } {
  return WORLD_DEEDS.filter((d) => d.level <= level).reduce((sum, d) => {
    const pay = deedPay(d, level, 1, d.plain ? 1 : notch)
    return { gold: sum.gold + pay.gold, xp: sum.xp + pay.xp, stamina: sum.stamina + d.stamina }
  }, { gold: 0, xp: 0, stamina: 0 })
}

type Reader = PrismaClient | Prisma.TransactionClient

/** The places that have paid this account today, whichever of its heroes was there. */
export async function deedsPaidToday(db: Reader, userId: string, now: Date = new Date()): Promise<Set<string>> {
  const taken = await takenToday(db, userId, WORLD_DEEDS.map((d) => deedPaidMark(d.mark)), now)
  return new Set(WORLD_DEEDS.filter((d) => taken.has(deedPaidMark(d.mark))).map((d) => d.id))
}

/** How far up its notches this account is at a place. */
export interface DeedClimb {
  /** The highest open notch. */
  open: number
  /** Today's one has been opened: the next win opens nothing. */
  climbedToday: boolean
}

const START: DeedClimb = { open: 1, climbedToday: false }

export const climbAt = (climbs: ReadonlyMap<string, DeedClimb>, id: string): DeedClimb => climbs.get(id) ?? START

/** Whether a win on this notch would open the next one now. */
export const canClimb = (climb: DeedClimb, notch: number | undefined): boolean =>
  notch !== undefined && notch === climb.open && notch < DEED_NOTCHES && !climb.climbedToday

/**
 * The open notches of this account's places. Those opened before 2026-12-28 are
 * only in the rows of the wins that opened them, so those are read as well.
 */
export async function deedClimbs(db: Reader, userId: string, now: Date = new Date()): Promise<Map<string, DeedClimb>> {
  const [marks, wins] = await Promise.all([
    db.milestoneClaim.findMany({
      where: { userId, milestoneLevel: ANY_NOTCH_MARK },
      select: { milestoneLevel: true, claimedAt: true },
    }),
    db.minigameSession.findMany({
      where: { gameType: DEED_GAME_TYPE, character: { userId }, result: { path: ['opened'], gte: 2 } },
      select: { secretData: true, result: true, claimedAt: true },
    }),
  ])
  const climbs = new Map<string, DeedClimb>()
  const climbed = (id: string | undefined, opened: unknown, at: Date | null) => {
    if (!id || !isNotch(opened)) return
    const was = climbAt(climbs, id)
    climbs.set(id, {
      open: Math.max(was.open, opened),
      climbedToday: was.climbedToday || (at !== null && at >= utcDayStart(now)),
    })
  }
  for (const row of marks) {
    const { place, notch } = readNotchMark(row.milestoneLevel)
    climbed(WORLD_DEEDS.find((d) => d.mark === place)?.id, notch, row.claimedAt)
  }
  for (const row of wins) {
    climbed(parseDeedGo(row.secretData)?.deed, (row.result as { opened?: unknown } | null)?.opened, row.claimedAt)
  }
  return climbs
}

/** The table for the app: what each place costs and pays this hero today. */
export function deedTable(
  level: number, paidToday: ReadonlySet<string>, climbs: ReadonlyMap<string, DeedClimb> = new Map(),
) {
  return WORLD_DEEDS.map((d) => {
    const paid = paidToday.has(d.id)
    const climb = climbAt(climbs, d.id)
    // A closed place shows what it will pay the day it opens.
    const pay = deedPay(d, Math.max(level, d.level))
    return {
      id: d.id,
      spot: d.spot,
      unlock_level: d.level,
      unlocked: level >= d.level,
      // A fight on the dice board, not a game on the page.
      duel: d.duel === true,
      paid_today: paid,
      stamina_cost: paid ? 0 : d.stamina,
      gold: paid ? 0 : pay.gold,
      xp: paid ? 0 : pay.xp,
      // The notches: how many are open, whether one may still be opened today,
      // and a clean win's gold on each (nothing where the place has none).
      notch_open: d.plain ? 0 : climb.open,
      notch_today: !d.plain && climb.open < DEED_NOTCHES && !climb.climbedToday,
      notch_gold: d.plain ? [] : Array.from({ length: DEED_NOTCHES },
        (_, i) => (paid ? 0 : deedPay(d, Math.max(level, d.level), 1, i + 1).gold)),
    }
  })
}
