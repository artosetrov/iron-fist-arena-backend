// =============================================================================
// courage.ts — a hero who calls out a stronger one (2026-12-29)
//
// Gear decides an arena duel before the dice do: with one rarity between them the
// weaker hero wins 13 fights in a hundred at level 20, however well he plays. So
// the one who opens a duel against a stronger hero fights with Courage: half of
// what the rival is ahead is taken off, his own blows land harder and the
// rival's weaker by the same factor. The stronger one is still the stronger one.
//
// Only for the one who calls, and only upward. A duel with an equal or a weaker
// hero is not touched: halving every gap would have broken the easy bots of the
// first levels (a newcomer on AUTO: 78% -> 59%). Taking gear off does not pay:
// what is left of the gap still grows with it.
//
// Ranked duels and revenge, against a hero or an arena bot of the roster. Not a
// challenge (its caller is not here), a friendly duel (even sides), a deed, a
// starter bot (built from the hero himself) or any monster.
//
// Shut until the `courage` feature flag opens it. Numbers: COURAGE in balance.ts,
// live as `courage.*`. The measurements: docs/06_game_systems/COURAGE_2026-12-29.md
// =============================================================================

import { COURAGE } from './balance'
import { isFeatureOpen } from './feature-flags'
import { getCourageConfig } from './live-config'
import type { PvpMatchKind } from './pvp-match-kind'

export const COURAGE_FLAG = 'courage'

export type CourageConfig = { -readonly [K in keyof typeof COURAGE]: number }

/** What a side brings to the count: how much it stands and how hard it strikes this rival. */
export interface CourageSide { maxHp: number; hit: number }

export interface Courage {
  /** Added to the caller's blow, a whole percent as a share: 0.28. */
  bonus: number
  /** The caller's blow is multiplied by this. */
  hero: number
  /** The rival's blow is multiplied by this. */
  foe: number
}

const NONE: Courage = { bonus: 0, hero: 1, foe: 1 }

export function courage(me: CourageSide, rival: CourageSide, cfg: CourageConfig = COURAGE): Courage {
  // Above 1 the rival is ahead: he needs fewer blows to end it.
  const ahead = (rival.maxHp * rival.hit) / (me.maxHp * me.hit)
  if (!Number.isFinite(ahead) || ahead <= 1) return NONE
  const share = Math.max(0, Math.min(1, cfg.SHARE))
  // Half of the taken share goes to each blow. Whole percents: the app shows them as they are.
  const bonus = Math.round(Math.min(Math.max(0, cfg.CAP), ahead ** (share / 2) - 1) * 100) / 100
  return bonus > 0 ? { bonus, hero: 1 + bonus, foe: 1 / (1 + bonus) } : NONE
}

/** The two blows with Courage in them. Never under 1: a blow always lands. */
export function withCourage(heroHit: number, foeHit: number, c: Courage): { heroHit: number; foeHit: number } {
  if (c.bonus <= 0) return { heroHit, foeHit }
  return { heroHit: Math.max(1, Math.round(heroHit * c.hero)), foeHit: Math.max(1, Math.round(foeHit * c.foe)) }
}

export interface CourageView { hero_blow: number; foe_blow: number }

/** What the app shows: `{ hero_blow: 28, foe_blow: -22 }` in percent, or null without Courage. */
export function courageView(c: Courage): CourageView | null {
  return c.bonus > 0 ? { hero_blow: Math.round(c.bonus * 100), foe_blow: -Math.round((1 - c.foe) * 100) } : null
}

/** The same out of a stored match, for the history of both fighters. */
export function courageOfMatch(interactiveActives: unknown): CourageView | null {
  const c = (interactiveActives as { dice?: { courage?: Partial<CourageView> } } | null)?.dice?.courage
  return typeof c?.hero_blow === 'number' && typeof c.foe_blow === 'number' ? { hero_blow: c.hero_blow, foe_blow: c.foe_blow } : null
}

/** The duels it belongs to: the hero himself picked this rival. */
export const courageousKind = (kind: PvpMatchKind): boolean => kind === 'ranked' || kind === 'revenge'

/** The numbers of the rule for this player, or null while it is shut for him. */
export async function courageRule(userId: string): Promise<CourageConfig | null> {
  return (await isFeatureOpen(COURAGE_FLAG, userId)) ? getCourageConfig() : null
}
