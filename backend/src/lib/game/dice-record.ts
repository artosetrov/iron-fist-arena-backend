// =============================================================================
// dice-record.ts — one fought round of a dice duel, as the match row keeps it
// =============================================================================
//
// Every round is appended to pvp_matches.interactive_choices in the shape
// /pvp/match/complete has always read, with the dice's own detail beside it.
// Pure: the duel fought alone (/pvp/dice/resolve) and the live one
// (live-duel.ts) write the same record.

import { zoneOf, type DiceAction, type DiceEvent, type DiceRoll, type DiceState, type SideId } from './dice'

/** Shape /pvp/match/complete already reads (StoredRound) + the dice detail. */
export interface DiceStoredRound {
  idx: number
  player_atk: string
  player_def: string
  opp_atk: string
  opp_def: string
  player_strike: {
    attackerId: string; defenderId: string; damage: number; isCrit: boolean
    targetZone?: string; defendZone?: string; outcome?: string; healAmount?: number
  }
  opp_strike: DiceStoredRound['player_strike'] | null
  attacker_hp_after: number
  defender_hp_after: number
  dice: unknown
}

/** How a settled dice fight stood, for the `fight_end` event; nulls where the row holds no dice. */
export function fightEndFigures(actives: unknown, choices: unknown): {
  rounds: number; actions: number
  hpLeft: number | null; hpMax: number | null; foeHpLeft: number | null; foeHpMax: number | null
} {
  const dice = (actives as { dice?: { p?: { hp?: number; maxHp?: number }; o?: { hp?: number; maxHp?: number } } } | null)?.dice
  const rounds = Array.isArray(choices) ? (choices as Array<{ dice?: { player_action?: unknown } } | null>) : []
  const whole = (n: unknown): number | null => (typeof n === 'number' && Number.isFinite(n) ? Math.round(n) : null)
  return {
    rounds: rounds.length,
    actions: rounds.filter((r) => r?.dice?.player_action != null).length,
    hpLeft: whole(dice?.p?.hp), hpMax: whole(dice?.p?.maxHp),
    foeHpLeft: whole(dice?.o?.hp), foeHpMax: whole(dice?.o?.maxHp),
  }
}

/**
 * One fought round as /pvp/match/complete reads it. `final` is what the four
 * dice showed when the blows fell, after both sides' changes.
 */
export function storedDiceRound(
  state: DiceState,
  round: number,
  final: { p: DiceRoll; o: DiceRoll },
  playerAction: DiceAction | null,
  events: DiceEvent[],
  more: Record<string, unknown> = {},
): DiceStoredRound {
  const strikeOf = (from: SideId) => {
    const hits = events.filter((e): e is Extract<DiceEvent, { t: 'strike' }> => e.t === 'strike' && e.from === from)
    if (hits.length === 0) return null
    const main = hits[0]
    return {
      attackerId: from === 'p' ? state.p.id : state.o.id,
      defenderId: from === 'p' ? state.o.id : state.p.id,
      damage: hits.reduce((t, h) => t + h.dmg, 0),
      isCrit: hits.some((h) => h.out === 'crit'),
      targetZone: main.zone,
      defendZone: main.guard,
      outcome: main.out,
      healAmount: hits.reduce((t, h) => t + h.heal, 0) || undefined,
    }
  }
  return {
    idx: round - 1,
    player_atk: zoneOf(final.p.a),
    player_def: zoneOf(final.p.d),
    opp_atk: zoneOf(final.o.a),
    opp_def: zoneOf(final.o.d),
    player_strike: strikeOf('p') ?? {
      attackerId: state.p.id, defenderId: state.o.id, damage: 0, isCrit: false, outcome: 'none',
    },
    opp_strike: strikeOf('o'),
    attacker_hp_after: state.p.hp,
    defender_hp_after: state.o.hp,
    dice: { round, roll: final, player_action: playerAction, events, ...more },
  }
}
