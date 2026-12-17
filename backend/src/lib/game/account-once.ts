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
  // Starter quests (TUTORIAL_QUESTS ids).
  'quest:equip_gear': -1101,
  'quest:win_3_pvp': -1102,
  'quest:first_dungeon': -1103,
  'quest:start_mining': -1104,
  'quest:try_tavern': -1105,
  'quest:explore_endgame': -1106,
  'quest:join_guild': -1107,
} as const

export type AccountOnceKey = keyof typeof ACCOUNT_ONCE

export function questAccountOnceKey(questId: string): AccountOnceKey | null {
  const key = `quest:${questId}`
  return key in ACCOUNT_ONCE ? (key as AccountOnceKey) : null
}

/**
 * Records that this account received `key`. Returns true the first time,
 * false on every later call. ON CONFLICT DO NOTHING keeps the caller's
 * transaction usable, unlike catching a P2002.
 */
export async function claimAccountOnce(
  tx: Prisma.TransactionClient,
  userId: string,
  key: AccountOnceKey,
  characterId?: string,
): Promise<boolean> {
  const { count } = await tx.milestoneClaim.createMany({
    data: [{ userId, characterId: characterId ?? null, milestoneLevel: ACCOUNT_ONCE[key] }],
    skipDuplicates: true,
  })
  return count === 1
}
