/**
 * Why the wallet moved.
 *
 * Every change of `users.gold` / `users.gems` becomes one row in
 * `wallet_ledger`. The row is written by a database trigger
 * (migration 20261227b_wallet_ledger), so no path can skip it. What the
 * trigger cannot know is the reason: the update carries it in two columns the
 * trigger reads and clears in the same statement, so they are always NULL at
 * rest.
 *
 *   tx.user.update({
 *     where: { id: user.id },
 *     data: { gold: { decrement: price }, ...walletNote('shop_item', characterId) },
 *   })
 *
 * An update without a note still lands in the ledger, as 'unknown'.
 * `tests/lib/wallet-ledger.test.ts` fails on any update that forgets it.
 * A new reason also needs its Russian name in `admin/src/lib/wallet-reasons.ts`.
 */
export const WALLET_REASONS = [
  // Fights
  'fight_arena', 'fight_defense', 'fight_bot', 'fight_revenge', 'fight_challenge',
  'fight_boss', 'fight_beast', 'boss_chest', 'boss_crystal', 'dungeon_find', 'dungeon_wake',
  'descent', 'descent_shop',
  // Tasks and gifts
  'daily_quest', 'daily_quest_bonus', 'daily_login', 'premium_daily', 'gem_card',
  'achievement', 'milestone', 'battle_pass', 'guild_challenge', 'world_deed', 'world_find',
  'tutorial', 'referral', 'mail', 'bind_gift',
  // Mine and tavern
  'mine_cart', 'mine_ride', 'mine_minigame', 'mine_chest', 'mine_boost', 'mine_slot',
  'shell_game', 'fortune_wheel', 'fortune_table', 'tavern_find', 'tavern_drink',
  // Shop and gear
  'shop_item', 'shop_potion', 'shop_potion_large', 'shop_offer', 'black_market', 'sell_item', 'repair',
  'upgrade', 'upgrade_protection', 'upgrade_move', 'inventory_slots', 'stash_chest', 'focus_potion',
  // Hero
  'skill_learn', 'skill_upgrade', 'stat_points', 'stat_respec', 'talent_respec',
  'talent_slot', 'origin_change', 'appearance', 'frame', 'hall', 'nest', 'stamina_refill', 'fight_skip',
  'battle_pass_premium',
  // Money and exchange
  'iap', 'iap_refund', 'gems_to_gold', 'gold_to_gems', 'account_merge',
] as const

export type WalletReason = (typeof WALLET_REASONS)[number]

/** Spread into the `data` of a user update that moves gold or gems. */
export function walletNote(reason: WalletReason, characterId?: string | null) {
  return { walletReason: reason, walletCharacterId: characterId ?? null }
}
