// =============================================================================
// fight-skip.ts — the rest of a fight, thrown by the server at once, for gems
// =============================================================================
//
// Art, 2026-12-31: "skip the fight for money: it is put on auto and the result
// shows at once. The price must bite." The price is `dice.skip_gems`, fixed in
// the fight's state when it starts; the fight is the same fight: every round is
// thrown from the same seeds /pvp/dice/resolve would use, with the app's AUTO
// making the player's one change, and /pvp/match/complete settles it as always.
// AUTO wins less often than a hand does (BALANCE_TEST 2026-12-29: about 81%
// against 95% at an even level), so a skip buys time, not the win.

import { createSeededRng } from './combat'
import { deriveCombatSeed } from './combat-seed'
import {
  applyAction, previewStrike, resolveRound, rollRound, validateAction,
  type DiceAction, type DiceEvent, type DiceRoll, type DiceState,
} from './dice'
import { storedDiceRound, type DiceStoredRound } from './dice-record'

/** Shut until somebody opens it: first for the owner's accounts, then for all. */
export const FIGHT_SKIP_FLAG = 'fight_skip'

/** The fights a skip is sold in: the arena (heroes and bots), dungeon bosses, beasts of the world. */
export function skipIsOffered(fight: { gems: number | undefined; opponentType: string; isBeast: boolean; special: boolean }): boolean {
  if (!fight.gems || fight.gems <= 0 || fight.special) return false
  return fight.isBeast || fight.opponentType === 'pvp' || fight.opponentType === 'bot' || fight.opponentType === 'dungeon_boss'
}

/**
 * The player's one change of the round, as the app's AUTO makes it
 * (DiceBattleViewModel.runAuto): throw the strike again when it would be
 * blocked, else the guard when a critical is coming. Null: fight as it lies.
 */
export function autopilot(s: DiceState): DiceAction | null {
  if (s.finished || s.acted.p || s.p.focus < s.cfg.REROLL_COST) return null
  const strike: DiceAction = { type: 'reroll', die: 'a' }
  if (previewStrike(s, 'p').out === 'blocked' && validateAction(s, 'p', strike) === null) return strike
  const guard: DiceAction = { type: 'reroll', die: 'd' }
  if (previewStrike(s, 'o').out === 'crit' && validateAction(s, 'p', guard) === null) return guard
  return null
}

/** Fights thrown to tell the buyer his chances: enough for a steady whole percent, a few tens of milliseconds. */
const CHANCE_FIGHTS = 200

/**
 * How often AUTO wins this fight from its first throw, as a whole percent.
 * Other dice than the match's own: an honest estimate, not a look at the answer.
 */
export function autoWinChance(matchId: string, s: DiceState, fights = CHANCE_FIGHTS): number {
  let won = 0
  for (let i = 0; i < fights; i++) {
    const trial: DiceState = structuredClone(s)
    const id = `${matchId}:odds:${i}`
    rollRound(trial, createSeededRng(deriveCombatSeed(id, 1, 'roll')))
    fightToTheEnd(id, trial)
    if (trial.winner === 'p') won++
  }
  return Math.round((100 * won) / fights)
}

export interface SkippedRound {
  round: number
  events: DiceEvent[]
}

/**
 * Fights every round that is left. Mutates `s`; returns the rounds as the app
 * reads them and as /pvp/match/complete reads them from interactive_choices.
 */
export function fightToTheEnd(matchId: string, s: DiceState): { rounds: SkippedRound[]; stored: DiceStoredRound[] } {
  const rounds: SkippedRound[] = []
  const stored: DiceStoredRound[] = []
  // A fight ends by its last round; the bound is against a state that never would.
  for (let guard = 0; !s.finished && guard < s.cfg.MAX_ROUNDS + 5; guard++) {
    const round = s.round
    const action = autopilot(s)
    if (action) applyAction(s, 'p', action, createSeededRng(deriveCombatSeed(matchId, round, 'p-act')))
    const rollBefore: { p: DiceRoll; o: DiceRoll } = { p: { ...s.roll.p }, o: { ...s.roll.o } }
    const playerAction = s.acted.p
    const events = resolveRound(
      s,
      createSeededRng(deriveCombatSeed(matchId, round, 'resolve')),
      createSeededRng(deriveCombatSeed(matchId, round + 1, 'roll')),
    )
    const oAct = events.find((e): e is Extract<DiceEvent, { t: 'act' }> => e.t === 'act' && e.side === 'o')
    const final = {
      p: { ...rollBefore.p },
      o: { ...rollBefore.o, ...(oAct ? { [oAct.action.die]: oAct.face } : {}) },
    }
    stored.push(storedDiceRound(s, round, final, playerAction, events))
    rounds.push({ round, events })
  }
  return { rounds, stored }
}
