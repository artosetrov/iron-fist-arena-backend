// =============================================================================
// deed-settle.ts — the end of a go at a spot's own business
// =============================================================================
//
// One settlement for both ways a go can end: the page reports how its game
// went (/world/deeds/finish), or the server saw the fight itself
// (/pvp/match/complete for a place that is a duel, lib/game/deed-duel.ts).
// Either way the place pays its gold and XP once per UTC day per account
// (lib/game/world-deeds.ts, ECONOMY_RULES R20): the account's mark is the guard,
// and it outlives the hero who was there (account-day.ts).

import type { Prisma } from '@prisma/client'
import { claimAccountDay, deedNotchMark, deedPaidMark } from './account-day'
import { claimAccountOnce } from './account-once'
import type { LevelUpResult } from './progression'
import { grantRewardEntries } from './reward-grants'
import {
  DEED_NOTCH_SHARE, canClimb, climbAt, deedClimbs, deedPay, deedShare, type DeedGo, type WorldDeed,
} from './world-deeds'

export interface DeedSettlement {
  paid: { gold: number; xp: number }
  levelUp: LevelUpResult | null
  /** The notch this win has opened, if it did. */
  opened: number | null
}

/**
 * Closes an open go and pays it if it was won, the go was opened as a paying
 * one, and the place has not paid this account since. The caller holds the
 * hero's row; the wallet's row is locked here, so the place pays one of the
 * account's heroes a day.
 *
 * A win on the highest open notch opens the next, once a day at a place,
 * whether or not the place still paid: the wallet's row is the lock here too.
 *
 * `mayPay: false` settles without paying whatever happened (the `world_deeds`
 * flag was shut while the go was open).
 */
export async function settleDeedGo(
  tx: Prisma.TransactionClient,
  args: {
    goId: string
    promised: DeedGo
    deed: WorldDeed
    userId: string
    characterId: string
    won: boolean
    /** How well it went, as reported; a fight the server saw is 1. */
    share?: unknown
    now: Date
    mayPay?: boolean
  },
): Promise<DeedSettlement> {
  const { goId, promised, deed, userId, characterId, won, now } = args
  const share = deedShare(args.share)

  await tx.$queryRawUnsafe(`SELECT id FROM users WHERE id = $1 FOR UPDATE`, userId)
  const pays = won && promised.pays && args.mayPay !== false && await claimAccountDay(tx, userId, deedPaidMark(deed.mark), now)

  let paid = { gold: 0, xp: 0 }
  let levelUp: LevelUpResult | null = null
  if (pays) {
    paid = deedPay(deed, promised.level, share, promised.notch)
    const granted = await grantRewardEntries(tx, {
      reason: 'world_deed',
      userId,
      characterId,
      rewards: [
        { type: 'gold', quantity: paid.gold },
        { type: 'xp', quantity: paid.xp },
      ],
    })
    levelUp = granted.levelUpResult
  }
  let opened: number | null = null
  if (won && share >= DEED_NOTCH_SHARE && promised.notch !== undefined && !deed.plain && args.mayPay !== false) {
    const climb = climbAt(await deedClimbs(tx, userId, now), deed.id)
    if (canClimb(climb, promised.notch)) {
      opened = promised.notch + 1
      await claimAccountOnce(tx, userId, deedNotchMark(deed.mark, opened))
    }
  }
  await tx.minigameSession.update({
    where: { id: goId },
    data: {
      status: pays ? 'claimed' : won ? 'played' : 'lost',
      claimedGold: paid.gold,
      claimedAt: now,
      result: { win: won, share, xp: paid.xp, ...(opened === null ? {} : { opened }) },
    },
  })
  return { paid, levelUp, opened }
}
