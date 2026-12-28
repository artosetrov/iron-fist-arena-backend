/**
 * Gold Mine Expedition Shafts (Variant D mini-game)
 *
 * Players commit to one shaft at a time. Each shaft cycle takes N extractions
 * (Collect All plays) to clear. While a shaft is active, the player cannot
 * switch. Background art + thumb art change per shaft; the mini-game mechanics
 * are identical.
 *
 * Unlock is gated by gold_mine_slots (level of mine expansion).
 *
 * New shafts are added by appending to SHAFTS and bumping SHAFT_KEY_VALUES.
 * See docs/06_game_systems/BALANCE_CONSTANTS.md for economy rationale.
 */

export type ShaftKey = 'stone' | 'ice'

export const SHAFT_KEY_VALUES: ShaftKey[] = ['stone', 'ice']

export interface ShaftConfig {
  key: ShaftKey
  displayName: string
  backgroundAssetName: string
  thumbAssetName: string
  unlockSlotLevel: number
}

export const SHAFTS: Record<ShaftKey, ShaftConfig> = {
  stone: {
    key: 'stone',
    displayName: 'Stone Shaft',
    backgroundAssetName: 'mine-slot-1',
    thumbAssetName: 'mine-slot-1',
    unlockSlotLevel: 1,
  },
  ice: {
    key: 'ice',
    displayName: 'Ice Shaft',
    backgroundAssetName: 'mine-slot-4',
    thumbAssetName: 'mine-slot-4',
    unlockSlotLevel: 2,
  },
}

/**
 * Carts per expedition (the chest opens on the last one).
 * Every collected cart counts as one haul — see gold-mine-expedition.ts.
 * Balance: see docs/features/gold-mine/GOLD_MINE_MINIGAME_BALANCE_AUDIT.md Section 6.
 */
export const SHAFT_TOTAL_EXTRACTIONS = 5

/**
 * The falling-coins round of a cart: retired 2026-12-28, the Runaway Cart
 * (runaway-cart.ts) took its place. /gold-mine/status still sends its numbers,
 * because the apps before it read them.
 */
export const MINIGAME_DURATION_SEC = 60
export const MINIGAME_CAP_PERCENT = 0.15 // 15% cap on passive pool
// Max bonus gems per 60s session. Was 3 while the design note 40 lines below
// said 1 — at 3 gems × 3 slots × ~2 cycles this was the single largest hard
// currency faucet in the game (~90 gems/day/account). Back to the documented
// value.
export const MINIGAME_GEM_CAP = 1
// Share of spawned coins a player must catch to earn the gem. Below this the
// gem is not awarded at all — it is meant to be a reward for playing well, not
// a participation payout.
export const MINIGAME_GEM_CATCH_THRESHOLD = 0.75

export function isValidShaftKey(value: unknown): value is ShaftKey {
  return typeof value === 'string' && (SHAFT_KEY_VALUES as string[]).includes(value)
}

/**
 * Returns the list of shafts unlocked at a given gold-mine slot level.
 * Shafts unlock at slot level 1 (stone) and 2 (ice) — gated by the mine
 * expansion the player has already purchased via gems.
 */
export function getUnlockedShaftKeys(goldMineSlots: number): ShaftKey[] {
  return SHAFT_KEY_VALUES.filter((key) => SHAFTS[key].unlockSlotLevel <= goldMineSlots)
}

/** Share of a slot's haul the falling-coins round added at this mine level (0.15, 0.1725, 0.195). */
export function slotMinigameCapFraction(goldMineSlotsLevel: number): number {
  const levelMult = 1.0 + 0.15 * Math.max(0, goldMineSlotsLevel - 1)
  return MINIGAME_CAP_PERCENT * levelMult
}
