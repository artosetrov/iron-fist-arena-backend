/**
 * What the Runaway Cart reads and writes: chest history and gear.
 * Rules and numbers live in runaway-cart.ts.
 */
import type { Prisma, PrismaClient } from '@prisma/client'
import { ACCOUNT_USES, claimAccountUse, MOST_USES_A_DAY, usesToday } from './account-day'
import { grantRewardEntries } from './reward-grants'
import { grantChestGear, type LootResponseItem } from './loot'
import type { ItemPowerContext } from './item-balance'
import {
  isGearTier,
  RIDE_GAME_TYPE,
  SECRET_CHEST_PITY,
  SECRET_CHEST_POTION,
  tierWithPity,
  type ChestTier,
  type RideSecret,
} from './runaway-cart'
import { walletNote } from '@/lib/wallet-ledger'

type Reader = PrismaClient | Prisma.TransactionClient

export interface RideHistory {
  found: number
  sinceGear: number
  best: number
}

/**
 * Chests found, chests since the last gear, best ride. Kept in the session
 * rows themselves (`result.chest`), so the guarantee needs no counter that
 * could drift from what was actually paid.
 */
export async function loadRideHistory(db: Reader, characterId: string): Promise<RideHistory> {
  const [row] = await db.$queryRawUnsafe<
    Array<{ found: bigint | number; since_gear: bigint | number; best: number | null }>
  >(
    `WITH rides AS (
       SELECT claimed_at, claimed_gold, result->>'chest' AS chest
         FROM minigame_sessions
        WHERE character_id = $1 AND game_type = $2 AND status = 'claimed'
     ), last_gear AS (
       SELECT MAX(claimed_at) AS at FROM rides WHERE chest IN ('rare', 'epic', 'legendary')
     )
     SELECT COUNT(chest) AS found,
            COUNT(chest) FILTER (WHERE last_gear.at IS NULL OR rides.claimed_at > last_gear.at) AS since_gear,
            MAX(claimed_gold) AS best
       FROM rides CROSS JOIN last_gear`,
    characterId,
    RIDE_GAME_TYPE
  )
  return {
    found: Number(row?.found ?? 0),
    sinceGear: Math.min(SECRET_CHEST_PITY - 1, Number(row?.since_gear ?? 0)),
    best: Number(row?.best ?? 0),
  }
}

/**
 * Rides the account has used today, whichever of its heroes rode: they share
 * one wallet. With `open`, rides still running count too, so several tunnels
 * cannot be opened at once to get past the limit. A dropped ride costs nothing.
 */
export async function countRidesToday(
  db: Reader,
  userId: string,
  now: Date,
  options: { open: boolean }
): Promise<number> {
  const paid = await usesToday(db, userId, ACCOUNT_USES.mineRide, now)
  if (!options.open) return paid
  return paid + await db.minigameSession.count({
    where: { gameType: RIDE_GAME_TYPE, character: { userId }, status: 'pending', expiresAt: { gt: now } },
  })
}

/**
 * Writes a ride down against the account's day. The day's limit is asked when a
 * ride opens; one that was let in is paid even if the day has turned since.
 */
export async function markRideUsed(tx: Prisma.TransactionClient, userId: string, now: Date): Promise<void> {
  await tx.$queryRawUnsafe(`SELECT id FROM users WHERE id = $1 FOR UPDATE`, userId)
  await claimAccountUse(tx, userId, ACCOUNT_USES.mineRide, MOST_USES_A_DAY, now)
}

export interface SecretChest {
  tier: ChestTier
  gold: number
  consumable: string | null
  item: LootResponseItem | null
}

/** Pays the chest inside the caller's transaction. */
export async function openSecretChest(
  tx: Prisma.TransactionClient,
  args: { userId: string; characterId: string; secret: RideSecret; powerCtx: ItemPowerContext }
): Promise<SecretChest> {
  const { userId, characterId, secret, powerCtx } = args
  const history = await loadRideHistory(tx, characterId)
  const tier = tierWithPity(secret.tier, history.sinceGear)

  if (isGearTier(tier)) {
    const item = await grantChestGear(tx, characterId, tier, powerCtx)
    if (item) {
      return { tier: item.rarity as ChestTier, gold: 0, consumable: null, item }
    }
    // Only an empty catalog gets here; the chest still pays.
    console.error('runaway cart: no gear in the catalog for tier', tier)
  }
  if (tier === 'potion') {
    await grantRewardEntries(tx, {
      reason: 'mine_ride',
      userId,
      characterId,
      rewards: [{ type: 'consumable', id: SECRET_CHEST_POTION, quantity: 1 }],
    })
    return { tier, gold: 0, consumable: SECRET_CHEST_POTION, item: null }
  }
  await tx.user.update({ where: { id: userId }, data: { gold: { increment: secret.gold }, ...walletNote('mine_ride', characterId) } })
  return { tier: 'gold', gold: secret.gold, consumable: null, item: null }
}
