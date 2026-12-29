// =============================================================================
// fight-hp.ts — the HP a hero needs to start a fight, and keeps after one
// =============================================================================
//
// A hero needs 30% of max HP to start an arena or boss fight. Dice fights
// begin at full HP, so the HP saved after one never fed the next: its only
// effect was this gate. Saving the real leftover closed the gate after every
// loss (0 HP) and after about every fourth win of a new player, until a potion
// (300-350 gold after a loss, two wins' worth) or 150 minutes of regen.
// In the first store cohort that is where sessions ended, with 121-180 of 180
// stamina unspent (funnel 2026-12-18).
//
// Rule since 2026-12-18, the owner's call:
//   - a fight never leaves the hero under what the next fight needs;
//   - a defender's HP is not touched by someone else's attack.
// Stamina is the session limiter. HP between fights is a state the hero shows
// and regenerates, never a lock.
//
// Since 2026-12-28 an arena duel (a hero or an arena bot) does not ask for the
// 30% at all: gear that raised max HP after a fight could still shut the arena.

/** Share of max HP a hero needs to start a fight. */
export const MIN_FIGHT_HP_FRACTION = 0.3

/**
 * HP a hero needs to start a fight. The iOS pre-check before a boss fight
 * computes the same number the same way; keep the two in step.
 */
export function minFightHp(maxHp: number): number {
  return Math.ceil(maxHp * MIN_FIGHT_HP_FRACTION)
}

/**
 * HP when max HP changes (gear on or off, stat points, talents, a level): the
 * share stays. A hero left at 30% who buys armour is still at 30% of the new
 * maximum. The old number kept as it was put him under the gate, so the armour
 * he bought shut the boss until he drank a potion (QA 2026-12-28).
 */
export function hpAtNewMax(currentHp: number, oldMaxHp: number, newMaxHp: number): number {
  if (oldMaxHp <= 0 || oldMaxHp === newMaxHp) return Math.min(currentHp, newMaxHp)
  return Math.min(newMaxHp, Math.ceil((Math.max(0, currentHp) * newMaxHp) / oldMaxHp))
}

/** HP a hero keeps after a fight: what the fight left, never under the gate. */
export function restHpAfterFight(fightEndHp: number, maxHp: number): number {
  return Math.max(fightEndHp, minFightHp(maxHp), 0)
}
