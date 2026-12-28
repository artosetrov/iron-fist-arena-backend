// =============================================================================
// world-finds.ts — small things lying about beyond the wall (ECONOMY_RULES R23)
// =============================================================================
//
// Zoomed in, the open world is full of things that open under a finger: a fist
// that lets go of its coin, a nest, a dropped sack. Every UTC day eight of the
// places below hold something, dealt from the account and the day, so the app
// is told where to look and never decides it. Three of the walkers carry a coin
// of their own (a log, a beetle, a crow): they are always about.
//
// Each pays once per ACCOUNT per UTC day, whichever of its heroes stoops for
// it. The account itself remembers what it took (account-day.ts).

import { GOLD_REWARDS, levelScaledReward } from './balance'
import { roadFindMark } from './account-day'
import { utcDay } from './tavern'

/** The flag that opens the finds. Shut until somebody opens it. */
export const FINDS_FLAG = 'world_finds'
/** How many of the places hold something on one day. */
export const FINDS_A_DAY = 8
/** What a find holds, in arena wins of gold at the hero's level. */
export const FIND_GOLD = 0.05
/** What a walker drops, on the same scale. */
export const WALKER_GOLD = 0.03

interface FindKind {
  id: string
  /** Its own number in what the account has taken. Never changes, never goes to another. */
  mark: number
  /** How many places it can turn up at; where they are is the app's (`WorldFolkArt`). */
  places: number
  /** Holds the week's gem, if the week still has one. */
  gem?: true
  /** Tells something instead of paying. */
  rumour?: true
}

export const FIND_KINDS: readonly FindKind[] = [
  { id: 'hand', mark: 1, places: 3 },
  { id: 'husk', mark: 2, places: 3 },
  { id: 'bag', mark: 3, places: 3 },
  { id: 'jar', mark: 4, places: 2 },
  { id: 'nest', mark: 5, places: 3, gem: true },
  { id: 'ice', mark: 6, places: 3, gem: true },
  { id: 'slag', mark: 7, places: 2 },
  { id: 'box', mark: 8, places: 2 },
  { id: 'ears', mark: 9, places: 3, rumour: true },
  { id: 'clam', mark: 10, places: 2 },
]

/** Those who walk about with a coin on them, each by his number among them. */
const WALKER_MARK = 90
export const PAYING_WALKERS = ['stump', 'beetle', 'crow'] as const

export type FindPay = { kind: 'gold'; amount: number } | { kind: 'gem'; amount: 1 } | { kind: 'rumour' }

function seeded(text: string): () => number {
  // FNV-1a into mulberry32: the same account and day always deal the same places.
  let h = 0x811c9dc5
  for (let i = 0; i < text.length; i++) h = Math.imul(h ^ text.charCodeAt(i), 0x01000193)
  return () => {
    h = (h + 0x6d2b79f5) | 0
    let t = Math.imul(h ^ (h >>> 15), 1 | h)
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296
  }
}

/**
 * Where something lies for this account today: `<kind>-<place>`. No kind lies
 * in two places while another has none.
 */
export function dealFinds(userId: string, now: Date): string[] {
  const roll = seeded(`${userId}:${utcDay(now)}`)
  const every = FIND_KINDS.flatMap((kind) => Array.from({ length: kind.places }, (_, i) => ({ kind: kind.id, id: `${kind.id}-${i}`, order: roll() })))
  every.sort((a, b) => a.order - b.order)
  const had = new Set<string>()
  const first = every.filter((f) => !had.has(f.kind) && had.add(f.kind))
  return [...first, ...every.filter((f) => !first.includes(f))].slice(0, FINDS_A_DAY).map((f) => f.id)
}

/** Everything that pays this account today: the finds, then the walkers. */
export function payingToday(userId: string, now: Date): string[] {
  return [...dealFinds(userId, now), ...PAYING_WALKERS]
}

export const findKind = (id: string): FindKind | undefined => FIND_KINDS.find((kind) => kind.id === id.replace(/-\d+$/, ''))

/** What it pays. `weekHasGem`: no gem has been found since Monday. */
export function findPay(id: string, level: number, weekHasGem: boolean): FindPay {
  const kind = findKind(id)
  if (kind?.rumour) return { kind: 'rumour' }
  if (kind?.gem && weekHasGem) return { kind: 'gem', amount: 1 }
  return { kind: 'gold', amount: Math.round(levelScaledReward(GOLD_REWARDS.PVP_WIN_BASE, level) * (kind ? FIND_GOLD : WALKER_GOLD)) }
}

/** The mark of a find or a walker in what the account has taken; null for what is neither. */
export function findMark(id: string): number | null {
  const walker = (PAYING_WALKERS as readonly string[]).indexOf(id)
  if (walker >= 0) return roadFindMark(WALKER_MARK, walker)
  const kind = findKind(id)
  const place = Number(id.split('-')[1])
  return kind && place < kind.places ? roadFindMark(kind.mark, place) : null
}

/** Monday, 00:00 UTC. */
export function weekStart(now: Date): Date {
  return new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate() - ((now.getUTCDay() + 6) % 7)))
}
