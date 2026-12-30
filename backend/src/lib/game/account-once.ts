// =============================================================================
// account-once.ts — one-time rewards per ACCOUNT, not per character
// =============================================================================
//
// Gold and gems live on the account (User), but the tutorial rewards were
// guarded by character state (tutorial_step, tutorial_completed, the quest
// rows). Create a character, take the welcome gold, the scripted-fight purse
// and the starter quests, delete it, repeat: ~1 500 gold per cycle with no
// play (2026-12-16 audit, K4).
//
// The claim marker reuses milestone_claims, whose (user_id, milestone_level)
// unique key is exactly the per-account guard we need, so this ships without
// a migration. Real milestones are levels 1..50; these markers use negative
// levels, which no milestone query matches (they filter by MILESTONES).
// Never renumber an existing key: that would pay every account again.

import type { Prisma } from '@prisma/client'

export const ACCOUNT_ONCE = {
  welcomeGold: -1001,
  referredBonusGold: -1002,
  scriptedFightGold: -1003,
  // The gift for binding a guest's hero (guest-bind.ts).
  bindGift: -1004,
  // This player has been counted as somebody's friend (REFERRAL_BONUS).
  countedAsFriend: -1005,
  // The thing to wear in the second day's chest (day-two-gift.ts).
  dayTwoGift: -1006,
  // The hero's glove, given back by the Thief (tavern.ts).
  thiefGlove: -1007,
  // Starter quests (TUTORIAL_QUESTS ids).
  'quest:equip_gear': -1101,
  'quest:win_3_pvp': -1102,
  'quest:first_dungeon': -1103,
  'quest:start_mining': -1104,
  'quest:try_tavern': -1105,
  'quest:explore_endgame': -1106,
  'quest:join_guild': -1107,
  // The purses in the Knot's nest (face-door.ts).
  'faceDoor:purse1': -1201,
  'faceDoor:purse2': -1202,
} as const

export type AccountOnceKey = keyof typeof ACCOUNT_ONCE

export function questAccountOnceKey(questId: string): AccountOnceKey | null {
  const key = `quest:${questId}`
  return key in ACCOUNT_ONCE ? (key as AccountOnceKey) : null
}

/**
 * The crystal in a boss's room, once per account. -2000 - dungeon * 100 - floor;
 * the numbers of the dungeons never change.
 */
const GEM_DUNGEONS: Record<string, number> = {
  training_camp: 0, desecrated_catacombs: 1, volcanic_forge: 2, fungal_grotto: 3, scorched_mines: 4, frozen_abyss: 5,
  realm_of_light: 6, shadow_realm: 7, clockwork_citadel: 8, abyssal_depths: 9, infernal_throne: 10,
}
export function crystalMark(dungeonId: string, floor: number): number | null {
  const dungeon = GEM_DUNGEONS[dungeonId]
  return dungeon === undefined ? null : -2000 - dungeon * 100 - floor
}

/** The crystal hidden on the way (dungeon-finds.ts), once per account. */
export function findMark(dungeonId: string, place: number): number | null {
  const dungeon = GEM_DUNGEONS[dungeonId]
  return dungeon === undefined ? null : -4000 - dungeon * 100 - place
}

/** The n-th friend this account was paid for (REFERRAL_BONUS.maxReferrals). */
export const friendMark = (n: number): number => -6000 - n

/**
 * Records that this account received `key`. Returns true the first time,
 * false on every later call. ON CONFLICT DO NOTHING keeps the caller's
 * transaction usable, unlike catching a P2002.
 */
export async function claimAccountOnce(
  tx: Pick<Prisma.TransactionClient, 'milestoneClaim'>,
  userId: string,
  key: AccountOnceKey | number,
  characterId?: string,
): Promise<boolean> {
  const { count } = await tx.milestoneClaim.createMany({
    data: [{ userId, characterId: characterId ?? null, milestoneLevel: typeof key === 'number' ? key : ACCOUNT_ONCE[key] }],
    skipDuplicates: true,
  })
  return count === 1
}
