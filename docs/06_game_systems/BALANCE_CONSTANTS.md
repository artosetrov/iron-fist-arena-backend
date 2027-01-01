# Game Balance Constants (Curated Narrative)

*Derived from backend: `src/lib/game/balance.ts`, `live-config.ts`, `loot.ts`, `gold-mine.ts`*
*Updated: 2026-04-29 — Economy v3 parity sync (see `ECONOMY_AUDIT_2026-04-13.md` + `ECONOMY_RULES.md`)*

> **Economy v3 highlights** (shipping in C1–C5):
> - `LEVEL_REWARD_SCALE: 0.02 → 0.04` — doubles level-scaled reward growth to match cost scaling (R3).
> - Stamina refill `30 → 50` gems + curve `[1, 1.5, 2.5, 4] → [1, 1.6, 2.8, 4.8]` → sequence 50 / 80 / 140 / 240 (R8.refill).
> - `premium_forever` **disabled for new purchases** (grandfathered for existing owners); replacement is a 30-day Premium Pass (R11, `PREMIUM_PASS_MIGRATION.md`).
> - Flat gold packs (`gold_500 … gold_20000`) **disabled**; replaced by mixed-currency Adventurer's Bundles I/II/III (R10.3).
> - Achievement rank targets corrected to real ELO ceilings: `rank_diamond 1800 → 3000`, `rank_grandmaster 2200 → 4250` (R5, PVP_RANKS).
>
> **Also shipping in v3 batch 2 (2026-04-13):**
> - Upgrade success curve `+9: 25% → 30%`, `+10: 15% → 20%` (R7.3).
> - Upgrade failure at +9/+10 = `downgrade-by-1` (default `getUpgradeDowngradeThreshold()` raised 5 → 8; **prod GameConfig must be set to 8** in admin panel as part of rollout).
> - `UPGRADE_PROTECTION` scroll: `50 → 40` gems (R7.3).
> - `BATTLE_PASS_PREMIUM`: `500 → 700` gems (R12).
> - `GOLD_MINE_BOOST`: `3 → 15` gems (R13).
>
> **Also shipping in v3 batch 3 (2026-04-14):**
> - Stamina cap `120 → 180` (R8.cap) — pure buff for existing players; migration `20260414_stamina_cap_180` applied to prod. 24h overnight regen at 1/8min.
> - Bundle extras: Adventurer's Bundle I/II/III now grant Protection Scrolls + Legendary Shards alongside currencies. Routes to user's most-recent character. `ConsumableType` enum extended (migration `20260414_consumable_type_extras`).
>
> **Storefront transition still partial:**
> - Premium Pass backend/runtime plumbing ships (`premium_pass_monthly`, receipt verification, Apple webhook updates, `PremiumSubscription` rows), but the dedicated iOS storefront/copy transition is not fully complete yet. See `PREMIUM_PASS_MIGRATION.md`.

> **⚠️ SSoT for raw numbers:** [`BALANCE_CONSTANTS_AUTO.md`](BALANCE_CONSTANTS_AUTO.md) — auto-generated from `backend/src/lib/game/balance.ts` via `npm run docs:balance`. Every constant, table, and formula below that lives in `balance.ts` is mirrored there and drift-checked in pre-commit.
>
> This file contains the **curated narrative**: design intent, timelines, gameplay notes, and systems that live outside `balance.ts` (Shell Game, Guild Weekly Challenges, Dungeon Rush Artifacts, Item Sets, Level Milestones). When a number here disagrees with the AUTO file, the AUTO file wins — update this file to match.

---

## Stamina System

### Maximum & Regeneration

| Property | Value | Details |
|----------|-------|---------|
| Maximum Stamina | 180 | Hard cap (v3 batch 3: was 120) |
| Regen Rate | 1 point | Per interval |
| Regen Interval | 8 minutes | Every 8 min → +1 stamina |
| Regen Duration | Infinite | Always regenerating |

**Regen Timeline:** At 0 stamina, reach full 180 in 1440 minutes (24 hours) — post Economy v3 batch 3 stamina cap bump.

### Stamina Costs by Activity

| Activity | Stamina Cost | Notes |
|----------|--------------|-------|
| PvP Match | 10 | Standard combat |
| Dungeon Easy | 15 | Tutorial difficulty |
| Dungeon Normal | 20 | Standard difficulty |
| Dungeon Hard | 25 | Challenging |
| Boss Fight | 40 | High-difficulty encounter |
| Training | 5 | Low-cost practice |
| Free PvP | 0 per match | Max 3/day (no cost) |
| Extra PvP (Gem) | +5 stamina | Purchased with 50 gems |

**Free PvP System:** Players get 3 free PvP matches per day (0 stamina), then must spend stamina or gems.

### Stamina Potion Types

| Type | Effect | Source | Rarity |
|------|--------|--------|--------|
| Small | +50 stamina | Daily login (Day 2, 4) | Common |
| Large | +100 stamina | Daily login (Day 6) | Uncommon |

**Stacking:** Potions add to current stamina (can exceed max temporarily in code, but capped at display).

---

## Gold Rewards

### Base Rewards

| Activity | Win Reward | Loss Reward | Notes |
|----------|-----------|-----------|-------|
| **PvP** | 150 gold | 50 gold | Economy v2 (reduced from 200/70) |
| **Training** | 30 gold | 10 gold | Economy v2 (reduced from 50/20) |

### PvP Gold Multipliers

Rewards scale with **character level** (Economy v3 — doubled from v2):

```
Leveled Reward = Base × (1 + (level - 1) × 0.04)
```

| Level | Multiplier | Example (150 base) |
|-------|-----------|-------------------|
| 1 | 1.00× | 150 |
| 10 | 1.36× | 204 |
| 25 | 1.96× | 294 |
| 50 | 2.96× | 444 |

**Why:** v2's +2%/level was slower than cost scaling (upgrades/repairs scale faster), making midgame feel like treading water. v3's +4%/level keeps earning power ahead of costs at L10–L30. See `ECONOMY_RULES.md` R3.

### Special Multipliers

| Bonus | Multiplier | Conditions | Stack? |
|-------|-----------|-----------|--------|
| **First Win of Day** | 2.0× | First PvP win daily | No |
| **Revenge Win** | 1.5× | Beat player who beat you | No |
| **Win Streak** | Variable | See below | Yes |
| **CHA Bonus** | Tiered (see below) | Hard cap +80% | Yes |
| **Loss Streak Recovery** | Variable | See below | Yes |

### Win Streak Bonuses

Gold reward multiplier based on consecutive wins:

| Streak | Multiplier | Threshold |
|--------|-----------|-----------|
| 0–2 | 0% | No bonus |
| 3 | +15% | 3-win streak |
| 4 | +15% | Streak continues |
| 5 | +30% | Significant milestone |
| 6–7 | +30% | Sustained streak |
| 8+ | +50% | Top bucket |

**Example (150 base gold, 3-win streak, CHA 30):**
- Base PvP win: 150
- Streak bonus: 150 × 1.15 = 172.5
- CHA bonus cap at 30 CHA: +75%
- Rough total before any premium multiplier: ~301 gold

### Loss Streak Recovery Bonuses

When a losing streak is broken by a win, bonus gold is awarded:

| Streak | Multiplier | Threshold |
|--------|-----------|-----------|
| 0–2 | 0% | No bonus |
| 3–4 | +20% | Breaking 3+ loss streak |
| 5–6 | +35% | Significant recovery |
| 7+ | +50% | Major comeback bonus |

### CHA Gold Bonus (Diminishing Returns)

Charisma gold bonus uses tiered diminishing returns with a hard cap:

```
CHA 0-30:  +2.5% per point (max +75%)
CHA 31-60: +1.0% per point
CHA 61+:   +0.5% per point, hard-capped at +80%
```

**Calculation:**
- CHA 25 → +62.5% gold (25 × 2.5%)
- CHA 30 → +75% gold (cap for tier 1)
- CHA 35 → +80% gold (cap reached)
- CHA 50 → still +80% gold
- CHA 100 → still +80% gold
- Hard cap: +80% regardless of CHA value

---

## XP Rewards

### Base XP Rewards

| Activity | Win XP | Loss XP | Notes |
|----------|---------|---------|-------|
| **PvP** | 150 XP | 50 XP | Ranked combat |
| **Training** | 60 XP | 20 XP | Practice mode |

**First Win Bonus:** 2× XP multiplier (same as gold)

### XP Formula

XP to reach level N (cumulative):

```
XP = 100N + 20N²
```

| Level | Total XP | From Prev | Hours (avg) |
|-------|----------|-----------|------------|
| 1 | 0 | — | — |
| 2 | 280 | 280 | 2.3 hrs |
| 5 | 1200 | 420 | 1.4 hrs |
| 10 | 3000 | 800 | 2.7 hrs |
| 25 | 14000 | 3200 | 10.7 hrs |
| 50 | 55000 | 8800 | 29.3 hrs |

**Avg XP/hour (PvP):** ~150 XP/win × 5 wins/hour = 750 XP/hour (varies by skill)

---

## Leveling System

### Level Progression

| Property | Value | Details |
|----------|-------|---------|
| Max Level | 50 | Hard cap |
| Stat Points/Level | 3 | Allocatable to STR/AGI/VIT/END/INT/WIS/LUK/CHA |
| Passive Points/Level | 1 | For passive tree |
| Total Stat Points | 147 | 3 × (levels 1-50) + starting 0 |
| Total Passive Points | 49 | 1 × (levels 2-50) |

### Level Cap Mechanics

At level 50:
- XP no longer increases level
- XP counter continues accumulating
- Must prestige to level up again
- Prestige resets level to 1, keeps XP

### Stat Effects

| Stat | Primary Effect | Secondary Effect |
|------|---|---|
| STR | Damage scaling | — |
| AGI | Attack speed, Crit % | — |
| VIT | Max HP scaling | — |
| END | Armor scaling | — |
| INT | Magic damage scaling | — |
| WIS | Magic resist scaling | — |
| **LUK** | **Drop rate (+0.3% per point)** | **Dodge (+0.1 per point)** |
| CHA | Gold rewards (tiered diminishing) | — |

**LUK Note:** Luck now contributes to dodge chance at 0.1 per point, providing a defensive stat synergy beyond loot drops.

---

## Prestige System

### Prestige Mechanics

| Property | Value | Details |
|----------|-------|---------|
| Requirement | Level 50 | Must reach max level |
| Level Reset | Yes | Back to 1 |
| Stat Reset | Yes | Stat allocations reset |
| Equipment | Retained | All items stay |
| Gold | Retained | Currency unchanged |
| Passive Tree | Retained | All unlocked nodes remain |

### Prestige Bonuses

All stats multiplied by prestige factor:

```
Stat Multiplier = 1 + (Prestige Level × 0.05)
```

| Prestige | Multiplier | Example (Base 100) |
|----------|-----------|-------------------|
| 0 | 1.00× | 100 |
| 1 | 1.05× | 105 |
| 5 | 1.25× | 125 |
| 10 | 1.50× | 150 |
| 20 | 2.00× | 200 |
| 50 | 3.50× | 350 |

**Infinite scaling:** No prestige cap.

---

## Equipment Upgrade System

### Upgrade Chances

Equipment can be upgraded from +0 to +10:

| Upgrade Level | Success % | Attempts to Success (avg) |
|---------------|-----------|--------------------------|
| +1 | 100% | 1 |
| +2 | 100% | 1 |
| +3 | 100% | 1 |
| +4 | 100% | 1 |
| +5 | 100% | 1 |
| +6 | 80% | 1.25 |
| +7 | 60% | 1.67 |
| +8 | 40% | 2.5 |
| +9 | 30% | 3.33 |
| +10 | 20% | 5 |

**High-end note:** +9/+10 are intentionally still expensive, but Economy v3 swaps some raw failure tax for downgrade risk so Protection Scrolls become a real decision instead of a dead SKU.

---

## Item Drop System

### Drop Chances by Difficulty

| Difficulty | Drop Chance | LUK Bonus | Cap |
|-----------|----------|----------|-----|
| PvP | 15% | 0.3% per LUK | Configurable |
| Training | 5% | 0.3% per LUK | Configurable |
| Dungeon Easy | 20% | 0.3% per LUK | Configurable |
| Dungeon Normal | 30% | 0.3% per LUK | Configurable |
| Dungeon Hard | 40% | 0.3% per LUK | Configurable |
| Boss | 75% | 0.3% per LUK | Configurable |

**LUK Calculation:**
```
Final Drop Chance = Base + (LUK × 0.003)
Capped at drop chance cap (live config)
```

**Example (20% base, LUK 50):**
- Chance = 20% + (50 × 0.3%) = 20% + 15% = 35%

### Rarity Distribution

Base distribution (no level bonus):

| Rarity | Chance |
|--------|--------|
| Common | 50% |
| Uncommon | 30% |
| Rare | 15% |
| Epic | 4% |
| Legendary | 1% |

**Level Bonus:** Higher level characters get better drops via live config tuning.

---

## Gem Costs

Premium currency sinks:

| Action | Cost | Notes |
|--------|------|-------|
| Stamina Refill | 50 gems | Instant full stamina (1st of day); diminishing curve 50 / 80 / 140 / 240 for 1st–4th refill — see R8.refill |
| Extra PvP Combat | 50 gems | +5 stamina immediately |
| Upgrade Protection | 40 gems | Prevents downgrade on failed +9/+10 upgrade |
| Battle Pass Premium | 700 gems | Unlocks premium track (100 levels) |
| Gold Mine Slot (buy) | 50 gems | Unlock 3rd mining slot |
| Gold Mine Boost | 15 gems | One-time boost that doubles the current slot payout |
| Passive Respec | 50 gems | Full passive tree reset |

### Gem Income

Players earn free gems from:
- Daily login (Day 7) = 25 gems/week
- Achievements = mixed reward catalog; gems come only from selected achievement milestones
- Battle pass free track = 50+ gems per season

---

## Gold Mine (Passive Income)

### Mining Mechanics

| Property | Value | Details |
|----------|-------|---------|
| Duration per Slot | 4 hours | Timer per active mine |
| Max Slots | 3 | Can mine simultaneously |
| Reward Range | 40–100 gold | Per completed slot (Economy v2, was 60-150) |
| Gem Drop Chance | 10% | Per collection |
| Gem Drop Amount | 1–3 | If gems drop |

**Example (3 slots, all mining):**
- 4 hours later → collect 3 slots → ~210 gold + (30% chance) gems

### Expedition chest (2026-10-16)

| Property | Value | Details |
|----------|-------|---------|
| Hauls per expedition | 5 | One per cart collected (single slot or Collect All alike; extra carts carry over) — `SHAFT_TOTAL_EXTRACTIONS` |
| Chest reward | 150 gold + 2 gems | `EXPEDITION_CHEST_GOLD` / `EXPEDITION_CHEST_GEMS` in `gold-mine-expedition.ts` — ≈ +30 gold / +0.4 gems per cart |
| Next expedition | starts automatically | No picker; shafts alternate the bonus-round backdrop |

The bonus round (coin rush) is **optional** since 2026-10-16: a ready cart is collected whether or not its bonus was played; an unplayed bonus is forfeited at collect.

### Runaway Cart (2026-12-24)

The ride that replaced the coin rush in the app; older versions still play the rush. One per cart, optional. Constants: `runaway-cart.ts`; the road itself: `CartTuning` in `CartRideEngine.swift`.

| Property | Value | Details |
|----------|-------|---------|
| Rides per day | 3 per account | `RIDES_PER_DAY`, live key `gold_mine.rides_per_day`; UTC day, all heroes together, a dropped ride costs nothing |
| Most gold per ride | 150 | `RIDE_MAX_GOLD`, the secret chest aside |
| Tipped cart keeps | 50 % | `RIDE_TIP_KEEP` |
| Depths | 3 × 20 s | gold ×1 / ×1.5 / ×2; a lift between them |
| Gem | up to 1 | last depth only |
| Secret wall | 35 % of rides | rolled once per cart |
| Secret chest | gold 30–60 78 %, small stamina potion 17 %, rare 4.2 %, epic 0.7 %, legendary 0.1 % | tiers the hero's level has no gear for fall to the one below; the app shows the odds |
| Guarantee | 20th chest without gear holds rare or better | counted from the paid rides themselves |

A bot of middling skill (400 rides per plan): haul up at the first lift ≈ 45 gold, at the second ≈ 95, to the bottom ≈ 103 with 42 % of carts tipped. Three rides a day come to ≈ 340 gold with the chests, 490 at the cap. With nine carts collected the mine is then 19–20 % of the simulator's active player (R13 allows 25 %); a ride on every one of those carts would be 26–30 %. Guard: `tests/economy/gold-mine-share.test.ts`.

### Boost Mechanics

| Cost | Effect |
|------|--------|
| 15 gems | Doubles the active slot's pending gold and gem reward once |
| Multiple boosts | No — one boost per active session |

---

## Finds Beyond the Wall (2026-12-28)

Shut until the `world_finds` feature flag opens it. Constants: `world-finds.ts`. Rules: ECONOMY_RULES R23.

| Property | Value | Details |
|----------|-------|---------|
| Finds a day | 8 (`FINDS_A_DAY`) of 26 places | per account, dealt from the account and the UTC day |
| A find | 0.05 arena wins of gold (`FIND_GOLD`) | 8 at level 1, 16 at level 30, 22 at level 50 |
| A walker's coin | 0.03 (`WALKER_GOLD`) | the snag, the beetle, the crows: once a day each |
| Gem | 1 a week per account | the week's first nest or block of ice, instead of gold |

## Deeds Beyond the Wall (2026-12-26)

The mini-game every spot of the open world has (`WORLD_DEEDS_PROTOTYPE.md`). Shut until the `world_deeds` feature flag opens it; debug builds of the app only. Constants: `world-deeds.ts`. Rules: ECONOMY_RULES R20. Guard: `tests/economy/world-deeds-share.test.ts`.

| Property | Value | Details |
|----------|-------|---------|
| Pays | gold and XP | nothing else: no gems, potions, scraps or gear |
| How often | once per place per UTC day, per account | all heroes together; after that a go is free and pays nothing |
| Stamina | 0, 5 or 10 a go | taken at the start of a go at a place that still pays, win or lose |
| Gold of a clean win | share × arena win at the hero's level | `GOLD_REWARDS.PVP_WIN_BASE` through `levelScaledReward`, rounded to 5 |
| XP of a clean win | share × arena win XP × 0.5 | `DEED_XP_PART`; a banked win never teaches under half of it |
| A banked win | 0.1–1 of the gold | `DEED_MIN_SHARE`; the app reports the share, the server bounds it |
| A go stays open | 30 minutes | `DEED_SESSION_TTL_SEC`; opening the place again closes the old go |
| Notches of difficulty | 10 (`DEED_NOTCHES`) | a win on the highest open one opens the next, once a UTC day at a place, for the account; none at the Lantern and the Lone Rock |
| Gold of a notch | +2% for each over the first (`DEED_NOTCH_GOLD`) | +18% on the tenth; XP does not grow |
| A win that opens a notch | at least half of the pay (`DEED_NOTCH_SHARE`) | a pot taken at the first guard opens nothing |
| Sold inside a deed | nothing | the prototype's hint for gold, retry for stamina or gems and ransom are off in the game |
| The Crossroads | a dice duel, not a game | `duel: true`; fought on the arena's board against another player's hero, the server sees who won (`deed-duel.ts`). Same price and pay as before (10 stamina, 0.4 / 0.4); no rating, HP or wear |

What a notch changes in each game is on the page: `Resources/Deeds/js/notches.js`, and the boards of the five puzzles in `js/notch-levels.js` (`scripts/deeds_levels.py`). At the Crossroads the notch picks the rival: from the weakest of those near the hero to the best (`rivalsOfNotch`).

Shares are in arena wins, on the first notch. The two last columns are a clean win at the level the place opens and at level 50, gold / XP.

| Place | id | Opens at | Stamina | Gold share | XP share | At its level | At level 50 |
|-------|----|----------|---------|------------|----------|--------------|-------------|
| Standing Stones | `stones` | 1 | 5 | 0.15 | 0.15 | 25 / 11 | 65 / 33 |
| The Giant's Sword | `sword` | 1 | free | 0.05 | 0.1 | 10 / 8 | 20 / 22 |
| Pine Trail | `pines` | 1 | 5 | 0.15 | 0.15 | 25 / 11 | 65 / 33 |
| The Hanged Lantern | `lantern` | 1 | free | 0 | 0.05 | 0 / 4 | 0 / 11 |
| Beast Bones | `bones` | 4 | 5 | 0.25 | 0.15 | 40 / 13 | 110 / 33 |
| The Wreck | `wreck` | 4 | free | 0.3 | 0.3 | 50 / 25 | 135 / 67 |
| The Lone Rock | `rock` | 4 | free | 0.05 | 0.05 | 10 / 4 | 20 / 11 |
| The Shallows | `shallows` | 4 | free | 0.1 | 0.1 | 15 / 8 | 45 / 22 |
| Root Burrow | `burrow` | 4 | 5 | 0.15 | 0.15 | 25 / 13 | 65 / 33 |
| The Lost Cart | `cart` | 6 | free | 0.15 | 0.1 | 25 / 9 | 65 / 22 |
| The Fallen Colossus | `colossus` | 10 | 5 | 0.2 | 0.15 | 40 / 15 | 90 / 33 |
| Glacier Edge | `ice` | 10 | 5 | 0.15 | 0.15 | 30 / 15 | 65 / 33 |
| The Drowned Yard | `graves` | 10 | 5 | 0.15 | 0.15 | 30 / 15 | 65 / 33 |
| The Crossroads | `cross` | 10 | 10 | 0.4 | 0.4 | 80 / 41 | 180 / 89 |
| The Old Mill | `mill` | 20 | 5 | 0.2 | 0.15 | 55 / 20 | 90 / 33 |
| The Bridge Camp | `camp` | 20 | 10 | 0.5 | 0.25 | 130 / 33 | 220 / 56 |
| Horned Skull | `skull` | 20 | 5 | 0.15 | 0.15 | 40 / 20 | 65 / 33 |
| Cracked Shore | `shore` | 20 | 5 | 0.25 | 0.2 | 65 / 26 | 110 / 44 |
| Glow Pool | `pool` | 30 | 10 | 0.1 | 0.2 | 30 / 32 | 45 / 44 |
| The Old Gallery | `gallery` | 35 | free | 0.35 | 0.35 | 125 / 62 | 155 / 78 |
| The Great Wheel | `wheel` | 42 | free | 0.1 | 0.1 | 40 / 20 | 45 / 22 |
| The Watchtower | `tower` | 45 | 5 | 0.15 | 0.15 | 60 / 31 | 65 / 33 |
| Buried Bell | `bell` | 45 | 5 | 0.15 | 0.15 | 60 / 31 | 65 / 33 |

A full clean round a day: 60 gold at level 1, 450 at 10, 890 at 20, **1,115 at 30** (80 stamina, 499 XP), 1,475 at 40, 1,850 at 50. For the simulator's active player that is 17% of the day's gold (R20 allows 25%).

---

## Inventory System

### Capacity Management

| Property | Value | Details |
|----------|-------|---------|
| Base Slots | 28 | Starting inventory |
| Max Slots | 58 | Derived hard cap = 28 + (3 × 10) |
| Expansion Amount | 10 slots per upgrade | +10 per purchase |
| Expansion Cost | 5000 gold per upgrade | Increases with levels |
| Max Expansions | 3 | 28 + (3 × 10) = 58 max |

**Actual Max:** 58 slots (derived from base + expansions; there is no separate higher ceiling)

### The bag as a grid (`BAG`, flag `bag_grid`, off)

For a hero the flag is opened for, the table above is replaced by cells (`docs/02_product_and_features/BAG_GRID.md`, ECONOMY_RULES R7.5).

| Property | Value | Details |
|----------|-------|---------|
| Columns | 6 | |
| Starting rows | 5 | 30 cells: about eight pieces of gear |
| Rows sold | 6 to 12 | A bag that came onto the grid bigger stays bigger |
| Price of rows 6 … 12 | 2,000 / 3,000 / 4,500 / 6,500 / 9,000 / 12,000 / 16,000 gold | 53,000 for all seven. Gold only |
| For an old "+10 slots" | 2 rows each | Given when the hero first comes onto the grid |
| Drops that may wait at the feet | 6 | Past that a drop is a shard |

---

## In-App Purchase (IAP) Products

### Gem Packs

| SKU | Gems | Gold | Premium | Monthly Card | Price |
|-----|------|------|---------|-------------|-------|
| gems_small | 100 | 0 | No | No | $0.99 |
| gems_medium | 550 | 0 | No | No | $4.99 |
| gems_large | 1200 | 0 | No | No | $9.99 |
| gems_huge | 2500 | 0 | No | No | $19.99 |
| gems_mega | 6500 | 0 | No | No | $49.99 |

### ~~Gold Packs (DISABLED v3)~~

Flat gold packs are **disabled for new purchases** in Economy v3. Rationale: gems are the premium currency; selling gold directly for USD shortcuts the soft-currency loop and erodes the gem→gold shop (R10.2, R15). Existing receipts are unaffected.

| SKU | Status |
|-----|--------|
| gold_500 | Disabled |
| gold_1200 | Disabled |
| gold_3500 | Disabled |
| gold_8000 | Disabled |
| gold_20000 | Disabled |

### Adventurer's Bundles (NEW v3)

Mixed-currency bundles that convert better than pure gem packs but include consumables/progression items instead of flat gold. See R10.3.

| SKU | Gems | Gold | Extras | Price |
|-----|------|------|--------|-------|
| adventurer_bundle_I | 600 | 3,000 | 1× Protection Scroll | $4.99 |
| adventurer_bundle_II | 1,400 | 10,000 | 3× Protection Scroll, 1× Legendary Shard | $9.99 |
| adventurer_bundle_III | 3,200 | 20,000 | 5× Protection Scroll, 5× Legendary Shards | $19.99 |

Bundle extras now route to the user's most-recently updated character.

### Special Products

| SKU | Gems | Gold | Premium | Monthly Card | Price | Status |
|-----|------|------|---------|-------------|-------|--------|
| starter_bundle | 200 | 3,000 | No | No | $2.99 | Active — once per account |
| monthly_gem_card | 150 | 0 | No | **Yes** | $4.99 | Active |
| premium_forever | 0 | 0 | **Yes** | No | $9.99 | **Disabled (new sales)** — grandfathered for existing owners |
| premium_pass_monthly | 0 | 0 | **30-day entitlement** | No | $4.99 | Backend/runtime-ready successor; storefront transition still partial |

**Monthly Gem Card (2026-10-15):** 150 instant gems + 50 gems/day for 30 days — up to 1,650 (≈331 gems/$, 3× the $4.99 gem pack). Daily gems are paid once per UTC day the player opens the game; missed days are not paid out. Buying again while a card is active adds 30 days (it used to reset the card). Was 50 + 10/day = 350 (≈70 gems/$ — below the 110 gems/$ of `gems_medium`).

**Starter Bundle:** once per account (ECONOMY_RULES.md R10.3) — `oneTime` in `IAP_PRODUCTS`; `GET /api/iap/offers` withdraws it after the first purchase.

---

## Daily Login Rewards (7-Day Cycle)

### Reward Schedule

| Day | Reward Type | Amount | Equivalent |
|-----|-----------|--------|-----------|
| 1 | Gold | 150 | Economy v2 (was 200) |
| 2 | Stamina Potion (Small) | 1 | +50 stamina |
| 3 | Gold | 300 | Economy v2 (was 500) |
| 4 | Stamina Potions (Small) | 2 | +100 stamina |
| 5 | Gold | 500 | Economy v2 (was 1000) |
| 6 | Stamina Potion (Large) | 1 | +100 stamina |
| 7 | Gems | 25 | Premium currency |

**Weekly Total:** 950 gold + 250 stamina + 25 gems

One tribute a day per **account** (2026-12-28, ECONOMY_RULES R6.7): its heroes share the ladder and the streak. A potion goes to the hero who opened the chest.

### Streak System

| Condition | Result |
|-----------|--------|
| Claim within 24 hrs | Day progresses (day 1 → day 2) |
| Miss 48+ hrs | Streak resets to day 1 |

---

## Battle Pass System

### XP Sources

| Activity | BP XP | Scaling | Notes |
|----------|-------|---------|-------|
| PvP Combat | 20 XP | None | Any match |
| Dungeon Floor | 30 XP | None | Per floor cleared |
| Story/Daily Quest | 50 XP | None | Completion reward |
| Achievement | 100 XP | None | One-time bonus |

### BP Level Formula

XP required per level:

```
BP XP for Level N = 100 + N × 50
```

| Level | XP Required | Cumulative |
|-------|-----------|-----------|
| 1 | 100 | 100 |
| 10 | 600 | 5,050 |
| 50 | 2600 | 82,500 |
| 100 | 5100 | 305,000 |
| 150 | 7600 | 615,000 |

### Battle Pass Tiers

| Track | Levels | Cost | Contents |
|-------|--------|------|----------|
| Free | 50 | Free | Cosmetics, consumables, 5 gems |
| Premium | +100 | 700 gems | Rare items, 100+ gems, cosmetics |
| Total | 150 | — | Full seasonal reward set |

---

## Skill System

### Skill Slots & Learning

| Property | Value | Details |
|----------|-------|---------|
| Max Equipped Slots | 4 | Can use up to 4 at once |
| Learn Cost | 200 gold | One-time per skill |
| Upgrade Cost | 500 + (500 × rank) gold | Progressive cost |

**Example upgrade costs:**
- Rank 1 → 2: 500 + 500 = 1000 gold
- Rank 2 → 3: 500 + 1000 = 1500 gold
- Rank 5 → 6: 500 + 2500 = 3000 gold

---

## Passive Tree

### Points & Costs

| Property | Value | Details |
|----------|-------|---------|
| Points/Level | 1 point | 1 per level up |
| Max Points | 50 | Hard cap |
| Respec Cost | 50 gems | Full tree reset |
| Prestige Interaction | Preserved | Unlocked nodes stay |

---

## Shell Game (Minigame)

| Property | Value | Details |
|----------|-------|---------|
| Bet Range | 50–1000 gold | Player configurable |
| Win Payout | 2× bet | Double or nothing |
| RTP | 50% | Fair probability |

**Example:** Bet 100 gold → 50% win (200 gold), 50% loss (0 gold)

---

## PvP Matchmaking Parameters

Matchmaking uses a **4-phase cascade** — each phase widens the search if too few candidates are found.

| Parameter | `/pvp/opponents` | `/pvp/find-match` |
|-----------|-------------------|-------------------|
| Max returned | 5 | 3 |
| Level range | ±10 | ±10 |
| Gear score tolerance | ±80% | ±80% |
| Rating range (Phase 1) | ±200 ELO | ±200 ELO |
| Display (iOS) | 2 at a time (carousel) | N/A |

**Phase 1 (tightest):** Level ±10 AND Gear score ±80% AND Rating ±200 ELO → `take: 15`
**Phase 2:** Level ±10 AND Gear score ±80% (drops rating filter) → merge without duplicates
**Phase 3:** Level ±10 only (drops gear filter) → merge without duplicates
**Phase 4 (final fallback):** ANY character (no level/gear/rating filter) → merge without duplicates

Sorting (`/pvp/opponents`): within ±10 levels those who can still move the rating today, then those whose rated fights are over (COMBAT.md, *Rated Fights a Day with One Rival*), then everybody else; inside each, closest `levelDiff` first, then `ratingDiff`, then `gearDiff`. Top N returned.

**Bots (`npc_…`)** stand in the list for a hero with fewer than 3 arena fights, and for anybody while fewer than 3 rivals are found. `/pvp/match/start` opens a fight with one only for those (a newcomer's first list stays good for five fights more).

**Why wide range:** Early-stage player pool is small. The 4-phase cascade ensures opponents are always shown, with closest matches ranked first. As player base grows, rating filtering in Phase 1 provides more balanced matchups while fallback phases guarantee selection.

**Rating in Matchmaking:** Phase 1 now uses `pvpRating` (±200 ELO) for balanced early matches. Phases 2–4 drop rating filters for broader fallback pools. This prevents smurf matchups while keeping the pool diverse when needed.

---

## Reference Table: Stamina Costs Summary

```
Training: 5 stamina
Free PvP: 0 stamina (×3 per day)
PvP: 10 stamina
Dungeon Easy: 15 stamina
Dungeon Normal: 20 stamina
Dungeon Hard: 25 stamina
Boss: 40 stamina
Max Stamina: 180 (regenerates 1 pt every 8 min)
```

---

## Reference Table: Gold Earning Rates

**PvP (Level 1, no bonuses):**
- Win: 150 gold
- Loss: 50 gold
- Avg per match: 100 gold

**PvP (Level 50, no bonuses):**
- Win: 150 × 2.96 = 444 gold
- Loss: 50 × 2.96 = 148 gold
- Avg per match: 296 gold

**Training (Level 1):**
- Win: 30 gold
- Loss: 10 gold
- Avg: 20 gold

**Gold Mine (passive):**
- ~70 gold per 4 hours = ~17.5 gold/hour (Economy v2)

---

## Monetization Summary

### Free-to-Play Paths

1. **Stamina Passive:** 8 minutes = 1 stamina (180 max)
2. **Gold Grinding:** 50–444 gold per PvP result before streak/CHA/premium bonuses
3. **Loot Farming:** 5–75% drop chance per difficulty
4. **Daily Rewards:** 950 gold + 250 stamina + 25 gems/week
5. **Gold Mine:** 40–100 gold per 4 hours (Economy v2)

### Pay-to-Accelerate Options

1. **Stamina Refills:** 50 gems (1st/day); diminishing 80/140/240 for 2nd–4th
2. **Extra PvP:** 50 gems = +5 stamina immediately
3. **Inventory Expansion:** 5000 gold = +10 slots (tradeable in time)
4. **Skill Upgrades:** 1000–3000 gold per rank
5. **Monthly Card:** $4.99 = up to 1,650 gems over 30 days (150 now + 50/day)

**Fair Play Guarantee:** No pay-to-win stat advantages; only acceleration/cosmetics.

---

## Guild Weekly Challenges

Server-wide cooperative goals. All players contribute to a shared target. None has run yet, and the claim is closed (410) until there is one that knows who took part.

| Challenge | Goal Type | Target | Gold Reward | Gem Reward |
|-----------|-----------|--------|-------------|------------|
| Warpath | pvp_wins | 500 | 2000 | 50 |
| Gold Rush | gold_earned | 100000 | 3000 | 30 |
| Dungeon Crawl | dungeons_cleared | 200 | 2500 | 40 |
| Arms Race | items_upgraded | 300 | 2000 | 60 |
| Boss Hunters | bosses_killed | 150 | 3000 | 50 |

Duration: 7 days per challenge. Progress incremented atomically via SQL LEAST() cap.

---

## Dungeon Rush Artifacts

Roguelike artifacts offered as 3 choices after miniboss kills. Max 2 per run (2 minibosses).

| Artifact | Effect | Details |
|----------|--------|---------|
| Bloodstone Amulet | Lifesteal | 8% damage dealt healed |
| Goldweave Cloak | Gold mult | 1.5x all gold rewards |
| Scholar's Tome | XP mult | 1.4x all XP rewards |
| Iron Heart | Damage reduction | 12% less damage (cap 30%) |
| Razorfang Pendant | Crit damage | +30% critical hit damage |
| Thornmail Sigil | Thorns | 15% damage reflected |
| Soul Siphon | Heal on kill | 15% HP after each kill |
| Giant's Belt | Stat boost | +200 Max HP |
| Shadow Blade | Stat boost | +25 STR |
| Wind Walker Boots | Stat boost | +25 AGI |

---

## Item Sets

5 equipment sets with 2/3/5-piece bonuses. Set pieces drop from boss-exclusive loot table.

| Set | Theme | 2pc | 3pc | 5pc |
|-----|-------|-----|-----|-----|
| Shadow Assassin | AGI/Crit | +15 AGI, +5 Crit | +10 STR, +3 Dodge | +25 AGI, +12 Crit, +15 STR |
| Iron Bastion | Armor/VIT | +20 Armor, +10 VIT | +150 MaxHP, +8 END | +40 Armor, +300 MaxHP, +20 VIT |
| Arcane Scholar | INT/WIS | +15 INT, +10 WIS | +15 MRes, +10 INT | +30 INT, +20 WIS, +25 MRes |
| Berserker's Wrath | STR/Crit | +20 STR, +5 AGI | +8 Crit, +10 STR | +35 STR, +15 Crit, +200 MaxHP |
| Fortune Seeker | LUK/CHA | +15 LUK, +5 CHA | +20 LUK, +10% gold | +40 LUK, +15 CHA, +5% drops |
| Wanderer's Charm | CHA/LUK (early) | +8 CHA, +8 LUK | +15 CHA, +15 LUK, +3% gold, +2% drops | — (3-piece set) |

---

## Level Milestone Rewards

One-time rewards per character, targeting midgame dead zones.

| Level | Gold | Gems | Title |
|-------|------|------|-------|
| 10 | 1000 | 20 | Adventurer |
| 15 | 1500 | 25 | Veteran |
| 20 | 2500 | 40 | Champion |
| 25 | 3000 | 50 | Warlord |
| 30 | 4000 | 60 | Overlord |
| 35 | 5000 | 75 | Grandmaster |
| 40 | 7500 | 100 | Mythic |
| 50 | 10000 | 150 | Ascended |

Auto-awarded on level-up via `checkAndAwardMilestones()` in progression.ts.
DB model: `MilestoneClaim` (character_id + milestone_level, unique constraint).
