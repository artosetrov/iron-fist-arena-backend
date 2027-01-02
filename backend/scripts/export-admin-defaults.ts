// =============================================================================
// export-admin-defaults.ts — the admin panel's only copy of the game's numbers
// =============================================================================
//
// The admin is deployed from its own subtree and cannot import backend code. It
// used to carry hand-typed defaults, and by 2026-12-23 thirteen of them were
// stale (stamina 120 vs 180, Battle Pass 500 vs 700, ...). This script runs the
// real config readers with a recording stub in place of `./config`, so every
// key the server asks for lands in admin/src/lib/game-defaults.json together
// with the fallback the server would use.
//
//   npm run admin:defaults            # regenerate
//   npm run admin:defaults -- --check # fail when the file is stale (CI)
//
// Reads code only. No database, no network.
// =============================================================================

import { existsSync, readFileSync, writeFileSync } from 'node:fs'
import { resolve } from 'node:path'

const OUT = resolve(__dirname, '../../admin/src/lib/game-defaults.json')
const recorded: Record<string, unknown> = {}

const plain = (value: unknown) => JSON.parse(JSON.stringify(value)) as unknown

// Swap the config module before anything imports it.
const configPath = require.resolve('../src/lib/game/config')
require.cache[configPath] = {
  id: configPath,
  filename: configPath,
  loaded: true,
  exports: {
    getGameConfig: async (key: string, fallback: unknown) => {
      recorded[key] = plain(fallback)
      return fallback
    },
    getGameConfigs: async (keys: Record<string, unknown>) => {
      Object.assign(recorded, plain(keys))
      return keys
    },
    invalidateGameConfigCache: async () => undefined,
  },
} as unknown as NodeJS.Module

// No database: the readers above never reach it, but some modules import the client.
const prismaPath = require.resolve('../src/lib/prisma')
require.cache[prismaPath] = {
  id: prismaPath, filename: prismaPath, loaded: true, exports: { prisma: {} },
} as unknown as NodeJS.Module

async function main() {
  const live = await import('../src/lib/game/live-config')
  const itemBalance = await import('../src/lib/game/item-balance')
  const pricing = await import('../src/lib/game/consumable-pricing')
  const effects = await import('../src/lib/game/consumable-effects')
  const balance = await import('../src/lib/game/balance')
  const { PORTRAIT_FRAMES } = await import('../src/lib/game/portrait-frames')
  const { HERO_HALLS } = await import('../src/lib/game/hero-halls')
  const { DICE_NESTS } = await import('../src/lib/game/dice-nests')
  const { MILESTONES } = await import('../src/lib/game/milestones')
  const { RUNES } = await import('../src/lib/game/runes')
  const mine = await import('../src/lib/game/gold-mine')

  for (const [name, fn] of Object.entries(live)) {
    if (/^get\w+Config$/.test(name)) await (fn as () => Promise<unknown>)()
  }
  await itemBalance.getUpgradeCost(0)
  await itemBalance.getUpgradeProtectionCost()
  await itemBalance.getUpgradeDowngradeThreshold()
  await itemBalance.getUpgradeStatBonus()
  await itemBalance.getUpgradeMoveShare()
  await itemBalance.getClassDamageFormula('warrior')
  await itemBalance.getDropTuningConfig()
  await itemBalance.calculateDerivedStatsFromConfig({
    str: 0, agi: 0, vit: 0, end: 0, int: 0, wis: 0, luk: 0, cha: 0,
  } as never)
  await pricing.getConsumablePriceMap()
  await pricing.getLargeStaminaAgainPrice()
  for (const type of pricing.DIRECT_PURCHASE_CONSUMABLES) {
    for (const [name, fn] of Object.entries(effects)) {
      if (/^get\w+$/.test(name)) await Promise.resolve((fn as (t: string) => unknown)(type)).catch(() => undefined)
    }
  }

  // The zone matrix default is an env switch, not a number the panel edits.
  delete recorded['combat.zone_matrix_v2']

  const out = {
    _note: 'Generated from backend code by backend/scripts/export-admin-defaults.ts. Do not edit by hand.',
    config: Object.fromEntries(Object.entries(recorded).sort(([a], [b]) => (a < b ? -1 : 1))),
    facts: {
      xpPerLevel: Array.from({ length: 49 }, (_, i) => balance.xpToNextLevel(i + 1)),
      levelRewardStep: balance.levelScaledReward(10_000, 2) / 10_000 - 1,
      bpXpPerLevel: Array.from({ length: 30 }, (_, i) => balance.bpXpForLevel(i + 1)),
      statPurchase: balance.STAT_PURCHASE,
      passives: balance.PASSIVES,
      repair: {
        goldPerPoint: itemBalance.REPAIR_GOLD_PER_POINT,
        rarity: itemBalance.REPAIR_RARITY_MULTIPLIERS,
      },
      mine: {
        hours: mine.MINE_DURATION_HOURS,
        min: mine.MINE_REWARD_MIN,
        max: mine.MINE_REWARD_MAX,
        slots: mine.MAX_GOLD_MINE_SLOTS,
        boost: mine.BOOST_MULTIPLIER,
      },
      gemCard: balance.MONTHLY_GEM_CARD,
      iap: balance.IAP_PRODUCTS,
      milestones: MILESTONES.map((m) => ({ level: m.level, gold: m.reward.gold, gems: m.reward.gems })),
      halls: HERO_HALLS,
      nests: DICE_NESTS.filter((n) => n.source.kind !== 'hall'),
      frames: PORTRAIT_FRAMES,
      runes: RUNES.map(({ key, class: cls, tier, die, name, desc, asset }) => ({ key, class: cls, tier, die, name, desc, asset })),
    },
  }

  const text = JSON.stringify(out, null, 2) + '\n'
  if (process.argv.includes('--check')) {
    const current = existsSync(OUT) ? readFileSync(OUT, 'utf8') : ''
    if (current !== text) {
      console.error('admin/src/lib/game-defaults.json is stale. Run: cd backend && npm run admin:defaults')
      process.exit(1)
    }
    console.log('admin game defaults are up to date')
    return
  }
  writeFileSync(OUT, text)
  console.log(`wrote ${Object.keys(out.config).length} config keys`)
}

main().catch((error) => {
  console.error(error)
  process.exit(1)
})
