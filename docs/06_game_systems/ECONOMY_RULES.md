# Hexbound — Economy Rules (Constitution)

**Version:** 1.8 (2026-12-31) — R7.5: rows of the bag (flag `bag_grid`, off). 1.7 (2026-12-29) — R6.9: a boss pays by his level and his depth, R14.5: a drop fits the hero and what he beat. 1.6 (2026-12-28) — R6.2: the streak is shown, R6.5: a fight quest for newcomers, R6.8: the second day's gift. 1.5 (2026-12-28) — R8: rated fights a day with one rival, R10.5: test purchases. 1.4 (2026-12-28) — R8: paid challenge duels a day, R15.2: what a friend is worth. 1.3 (2026-12-28) — R6.7: a day's reward is the account's. 1.2 (2026-12-27) — R20: the ten notches of a deed. 1.1 (2026-12-26) added R20: the deeds beyond the wall. 1.0 was 2026-04-13.
**Status:** Active. Supersedes ad-hoc tuning notes scattered through `balance.ts` comments and W3.D* changelogs.
**Owner:** Game Director + CDO.
**Companion docs:** [`ECONOMY_AUDIT_2026-04-13.md`](./ECONOMY_AUDIT_2026-04-13.md) (diagnosis), [`BALANCE_CONSTANTS.md`](./BALANCE_CONSTANTS.md) (current numbers), [`PREMIUM_PASS_MIGRATION.md`](./PREMIUM_PASS_MIGRATION.md) (one-time → subscription plan).

> This document defines **why** the economy looks the way it does. Every constant in `backend/src/lib/game/balance.ts` should be traceable to a rule below. If you are about to add or change a number and there is no matching rule, **add the rule first**, then change the number. Stale rules are worse than missing rules — fix or delete them.

---

## R1 — The four pillars

The economy must serve, in order:

1. **Retention** — every session ends with a player feeling they got stronger or got something interesting.
2. **Progression pacing** — the player always sees a goal that is reachable but not trivial.
3. **Monetization** — premium spend buys time, convenience, and cosmetics; never combat power.
4. **Fairness** — F2P always has a path to everything that matters; whales pay for the speed of that path, not for exclusive power.

**Conflict resolution:** Retention > Progression > Monetization > Fairness, but Fairness has veto power over Monetization. A monetization choice that breaks Fairness is rejected even if it passes the Retention test.

---

## R2 — Two currencies, no exceptions

- **Gold** is the F2P grind currency. Earned only through play.
- **Gems** are the premium currency. Earned sparingly through play; primarily bought.
- **Shards** (`essence_shards`, `legendary_shards`) are crafting currencies. Non-tradable, non-purchasable — only earned. They are NOT a third currency in the macroeconomic sense.

**Forbidden:**
- No direct sale of gold for real money. (W4 — `gold_*` IAP SKUs are deprecated.)
- No "premium-only" stat boosts that don't have a F2P path (even a slow one).
- No tradable currency between players. Ever.

**Allowed:**
- Gold ↔ Gem conversion in-game (Gold Mine Boost, Gem Pack shop). One-way: gold buys gems, gems buy stamina/scrolls/skips. Conversion rates are intentionally unfavorable for grinders so that whales aren't undercut.

**Shipped (2026-12-18):** the Gem Pack shop is switched off (`GOLD_GEM_PACKS_ENABLED` in `gem-packs.ts`). One large pack a day was up to 3,000 gems a month against the R9.2 budget of 250–320. The catalog and the daily cap stay in code for a small, deliberate return; the Gold Mine boost is unchanged.

---

## R3 — Reward scaling matches cost scaling

Any reward that scales with character level uses:

```
reward = base × (1 + 0.04 × (level − 1))
```

| Level | Reward multiplier |
|---|---|
| 1 | 1.00× |
| 10 | 1.36× |
| 25 | 1.96× |
| 50 | 2.96× |

This is `LEVEL_REWARD_SCALE = 0.04` in `balance.ts:levelScaledReward()`. The previous +2%/level was insufficient against repair/upgrade cost growth. Any new reward path that does not use this scale is suspect — flag it in code review.

**Cost scaling sanity check (must hold):**
- Repair cost L50 / L1 ≤ **10×** of reward L50 / L1 ratio. (Currently ~3× repair vs ~3× reward — passes.)
- Upgrade cost +N+1 / +N ≤ **2×**. (Current 1.4× — passes.)

If a tuning change pushes either ratio past these caps, rebalance both sides together.

---

## R4 — The 60–80% sink ratio

Per-archetype daily sink ratio (gold spent / gold earned, 30-day mean) must stay in:

| Archetype | Lower bound | Upper bound |
|---|---|---|
| Casual (L5–L20, ≤ 3 PvP/day) | 50% | 70% |
| Active (L20–L40, 5–10 PvP/day) | 60% | 75% |
| Whale (L40+, 10+ PvP/day) | 65% | 80% |

- Below the lower bound → economy is too generous; players have no buying decisions.
- Above the upper bound → economy is suffocating; players churn from frustration.

**Measurement:** `backend/src/lib/game/economy-simulator.ts` is the source of truth. CI must run the simulator on every balance.ts change and fail the build if any archetype falls outside its band.

---

## R5 — The three deficit waves

The economy must produce three distinct moments of friction, each tied to a monetization offer:

### Wave 1 — Stamina wall (L7–L10, day 2–3)
- Player wants more PvP than free stamina + 3 daily free fights allow.
- Surface offer: **first stamina refill at 15 gems (50% discount, one-time)**, then standard 50/80/140/240 escalating curve.
- Win condition: at least 30% of new players use the discounted refill within their first 5 days.

### Wave 2 — Upgrade variance wall (L20–L25, day 10–14)
- Player attempts +7 / +8 upgrades and hits failure variance.
- Surface offer: **mid-game one-time bundle ($9.99)** containing 1,500 gems + 5,000 gold + 3 protection scrolls + 2 legendary shards. Valid for 48 hours after L25.
- Win condition: at least 12% conversion on the L25 trigger.

### Wave 3 — Legendary grind wall (L35–L40, day 25–40)
- Player wants their dream legendary set; RNG is too slow.
- Surface offer: **Warlord's Chest** ($29.99) and **legendary shard crafting**.
- Win condition: at least 6% of L35+ players purchase Warlord's Chest within 7 days of unlock.

**Each wave must be telegraphed in UI** (resource indicator changes color, a quest hint appears, an offer popup is queued).

---

## R6 — Reward shape rules

### R6.1 — First-of-day bonus everywhere
Every repeatable activity grants 2× reward on first daily clear:
- First PvP win: 2× gold + 2× XP.
- First dungeon clear (any difficulty): 2× gold + 2× XP + guaranteed uncommon+ drop.
- First training match: 2× XP (gold unaffected — training is not income).
- First quest of each type completed.

This is the daily login hook **inside** the gameplay loop, not a separate UI element.

### R6.2 — Streak caps
Win streak gold bonus caps at **+50%** (`WIN_STREAK_BONUSES`). No exceptions. Streaks are emotional, not economic — don't let farming them outpace fresh daily clears.

**Shown (2026-12-28).** The bonus starts with the third win in a row (+15%), grows at the fifth (+30%) and the eighth (+50%), and no screen ever said so. The victory card of an arena fight and the session summary now name the next one ("Win again: +15% gold"). The numbers did not change; `/game/init` sends them as `winStreakBonuses`.

### R6.3 — Loss recovery
Loss streak grants gold bonus on the next win, capped at **+50%** (`LOSS_STREAK_BONUSES`). Mirrors win streak cap intentionally — recovery is real but not exploitable.

A duel lost by a hair is fought again for free (`FREE_REMATCH`, 2026-12-28): the rival had under **10%** of his health left, the same rival, within 10 minutes, **once a UTC day** per hero. It takes neither stamina nor a free-fight slot; pay and rating are an ordinary fight's. Arena fights only (players and bots), and never after walking out.

### R6.4 — Rare-but-visible
Anything with < 5% drop rate must also have an alternate **deterministic acquisition path**:
- Legendary items: 1% RNG drop **OR** craft from 5 legendary shards.
- Specific set pieces: random loot **OR** boss-specific guaranteed drop on first weekly clear.

**Shipped (2026-12-24):** dungeon bosses drop their own items at the chance the app shows, 5–25% per kill; 5% is the floor, so none needs a second path. The table is `backend/src/lib/game/dungeon-loot.ts`: the server rolls it and `/api/dungeons/list` sends it to the app. It is a separate roll next to the random gear (`drop_chances.*`). The 28 trophy items are never sold in the shop and never in the random pool. The `dungeon_drops` table (admin, Dungeons → drops) is not read by the game.

**World beasts (2026-12-25):** six beasts hide at points of the open world and hold the Brood Sets, 81 items (`backend/src/lib/game/brood-sets.ts`, `world-beasts.ts`). Rot opens at level 30, Frost at 40, Eclipse at 50. One beast of a tier holds the five armour pieces (40%), the other the weapon (20%); a piece the hero lacks comes first. A hunt costs `STAMINA.DUNGEON_NORMAL`; only the first win of the UTC day over a beast pays (gold and XP of a dungeon's tenth floor, and the roll), so an armour set takes about 12–13 days of wins and a weapon about 5. Never sold in the shop, never in the random pool. Skargath's Hide and its four weapons are in the catalog but nothing drops them until his lair opens.

If a player cannot point to a deterministic ladder for any "rare" reward, the rare reward does not exist for them emotionally and they will churn.

The very first boss (Straw Dummy) always gives his trophy, Practice Wraps, until the hero has had it (`SURE_FIRST_TROPHY`, 2026-12-28): a first chest that is empty teaches that chests are empty.

### R6.5 — A daily quest only where the hero can do it
The three quests of a day are drawn from the quests whose building the hero has opened (`pickDailyQuests` in `lib/game/daily-quest-unlocks.ts`, levels from `BUILDING_UNLOCK_LEVELS`): the dungeon quest from level 4, the mine quest from level 6. Arena, Shop and Hero quests (PvP wins, gold spent, item upgrades, consumables) are open from level 1.

**Shipped (2026-12-19).** The draw used to ignore level. With six quest types on offer, four new heroes in five got a dungeon or a mine quest while the hub still showed that building locked, and the daily bonus (500 gold, 300 XP, 3 gems) needs all three quests of the day. In the 60 days before, players completed 12 of 102 daily quests: 6 of 21 PvP quests, 0 of 14 dungeon quests, 1 of 16 mine quests. Targets and rewards did not change; a level 1–3 hero's average quest pays about 163 gold instead of 167.

**A fight for the newcomer (2026-12-28).** Below level 5 (`FIGHT_QUEST_BELOW_LEVEL`) one of the three is always the PvP quest. It used to be missing one day in four, from the only thing a newcomer does. It takes a place in the draw; the other two are drawn as before, and targets and rewards did not change.

### R6.6 — A cleared dungeon can be walked again
A cleared dungeon sleeps. It wakes by itself on the next UTC day, or at once for **8 arena wins of gold at the hero's level or 40 gems**, once a UTC day per dungeon (`DUNGEON_LAPS`, live as `dungeon_laps.*`; `lib/game/dungeon-laps.ts`). On the first lap the entry (20) pays for all ten bosses; from the second lap on **every boss costs 10 stamina more** (`REPEAT_STAMINA`), like an arena fight. Entry alone made a lap pay 5–6× the arena per stamina; now it pays the same (`scripts/simulate-dungeon-loot.ts`, checked by `tests/lib/item-lore.test.ts`). The auto-combat routes refuse a repeated lap, since they take no stamina.

**The hero picks the boss (2026-12-26).** The first lap goes from boss to boss; on a repeated lap all of them are open, each once (`dungeon_progress.lap_mask`). `POST /dungeons/start { floor }` opens the run on the one he picked, or turns an open run to him for nothing. Every dungeon keeps its own open run (2026-12-29): one left unfinished shuts no other dungeon, and its entry stays paid until a loss or the last boss. A repeated lap need not be finished: the slain stand up on the next UTC day after the last win. Gold and gems still wake only a dungeon where everyone is slain. Hunting only the richest bosses pays no more per stamina than a whole lap, because the entry (20) is paid for one boss as for ten: at each dungeon's level the best one, three or five bosses pay 57–93% of a full lap's rate. The big chest stays with boss 10, whoever falls last.

What lies in a slain boss's room (`lib/game/dungeon-room.ts`):

| Thing | Holds | Every lap? |
|---|---|---|
| The boss's grave | Half of his gold, and the roll for his trophy | yes |
| Chest | Random gear at the old `drop_chances.*` average: none, one or two; without a piece of gear (empty, or only a shard), 1/5 of the boss's gold | yes |
| Sack | The other half of his gold | the hero's first time only |
| Crystal (bosses 3, 6, 10) | 1 gem | once per account |

Hidden on the way (`lib/game/dungeon-finds.ts`), one thing at each place, seen only by torchlight, taken with `POST /dungeons/find`:

| Thing | Holds | Again? |
|---|---|---|
| Coins (5), purse (2) | 0.1 and 0.3 arena wins of gold at the hero's level, 1.1 wins for all; half of it from the second lap on | every lap |
| Crystal (1) | 2 gems; for the account's other heroes a purse's gold | once per account |
| Note, journal (1 each) | A page of the party that died here | once per hero |

A repeated lap's finds are 7% of what waking the dungeon costs.

A lap without a trophy the hero has never had adds 5 points to its chance on the next lap. The sheet that wakes a dungeon shows the chance as it is now.

### R6.9 — A boss pays by his level and his depth
A dungeon boss pays a share of **an arena win at the boss's own level**, gold and XP alike: 0.4 for the first boss of a dungeon, 1.0 for the last, a straight line between (`DUNGEON_PAY`, live as `dungeon_pay.*`; `lib/game/dungeon-pay.ts`). A world beast pays like the last boss of a dungeon of its level. Laps (R6.6), Charisma and Premium go on top as before.

Until 2026-12-29 every boss of every dungeon paid `30 + 10 × floor` gold and `20 + 8 × floor` XP, whatever his level: the Lava Crawler of level 20 paid 40 gold where an arena win paid 264 and the repair after him cost about 190. The table lived in three routes, a simulator and the app.

| Dungeon, first lap (20 stamina) | Gold before | Gold now | XP before | XP now |
|---|---|---|---|---|
| Training Camp (L1–10) | 850 | 1,271 | 640 | 1,271 |
| Desecrated Catacombs (L10–20) | 850 | 1,655 | 640 | 1,655 |
| Volcanic Forge (L20–30) | 850 | 2,076 | 640 | 2,076 |
| Frozen Abyss (L40–44) | 850 | 2,785 | 640 | 2,785 |
| Shadow Realm (L50) | 850 | 3,108 | 640 | 3,108 |

- The first share is 0.4 and not more because of R6.6: a repeated lap, every fight won and every piece sold, pays 0.39–0.98 of what the arena does per stamina (`scripts/simulate-dungeon-loot.ts`, checked by `tests/lib/item-lore.test.ts`). At 0.5 the last dungeon passed the arena.
- A first lap is once per dungeon and hero: ten of them are about 25,000 XP of the 165,000 a hero needs for level 50.
- The app shows the server's numbers (`doors` of `/dungeons/list`, `gold` and `xp` of `/world/beasts`) and counts nothing itself.
- No boss pays less than he did (`tests/lib/dungeon-pay.test.ts`).

### R6.7 — A day's reward is the account's
Gold and gems live on the account, so whatever pays them once or a few times a UTC day is counted on the account and remembered by it, never by the hero who took it (`lib/game/account-day.ts`, 2026-12-28):

- the daily tribute: one a day whichever hero opens the chest, one ladder of seven days and one streak for all of them (it used to be one for each hero);
- the tavern's vial and find (R22), its clean water and blood (R22.1);
- a deed's pay and its notches (R20);
- the rides of the Runaway Cart (R13);
- what lies about beyond the wall, and its gem of the week (R23).

A new hero comes with a full bar of stamina, quests of his own and the Scavenger's first crate for nothing, so an account makes at most **10 heroes a UTC day** (`HEROES_A_DAY`), five at once as before.

Anything new that pays by the day takes a mark there; a row that belongs to a hero is not a memory.

### R6.8 — The second day has something to wear
Day two of the tribute paid one small stamina potion, the weakest reward of the week, on the day a newcomer decides whether to come back. The first time an account opens the second day's chest a **Silver Ring** (uncommon, level 3, 250 gold in the shop, 63 when sold) lies beside the potion (`day-two-gift.ts`, 2026-12-28). The app shows its outline the day before.

- Once per account (`ACCOUNT_ONCE.dayTwoGift`), and only while it has opened fewer than 7 chests: for an old hero the ring is scrap.
- The table of the seven days (`DAILY_LOGIN_REWARDS`, admin) is untouched; the ring comes on top. A full bag turns it into a shard, as with any drop.

---

## R7 — Cost shape rules

### R7.1 — Repair cost
```
repair_per_item = (BASE + level × PER_LEVEL) × rarity_multiplier
BASE = 120, PER_LEVEL = 20  (W3.D3, retained)
```

Repair is a **lumpy sink**, not a per-fight tax. Durability decays over many fights; a full-set repair cycle should land at 25–35% of gold earned during that cycle. If sink-ratio simulator shows repair contributing < 20% or > 45%, retune.

**Shipped (2026-12-18):** the game charges `missing durability × 5 gold × rarity multiplier` (1 / 1.2 / 1.5 / 1.5 / 2) with no level term: `REPAIR_GOLD_PER_POINT` and `REPAIR_RARITY_MULTIPLIERS` in `item-balance.ts`. The `BASE + level × PER_LEVEL` formula above is what `economy-simulator.ts` still bills; nothing in the game uses it. Epic and legendary multipliers came down from 2 / 3 after `npm run sim:progression` showed repairs at 48% of a full-stamina player's income (33% now).

### R7.2 — Upgrade cost (gold)
```
upgrade_cost(N) = round(150 × N^1.4)    (N is the target level, +1 through +10)
```

+1..+10 = 150, 396, 698, 1,045, 1,428, 1,843, 2,287, 2,757, 3,251, 3,768 — Σ 17,623
(`UPGRADE_COSTS`, `upgradeCost()`, same curve as the live route and the admin
seed). This rule used to say `150 × 1.4^N` (~10.5k total) while the route
charged the power law; the doc is now the code (2026-10-17).

Steep late cost is intentional — late upgrades are the primary gold sink.

### R7.2a — An upgrade is never worth selling
A sale gives back +10% of the price per upgrade level, but at most **half of the gold the upgrades cost** (`salePrice()`, `UPGRADE_RESALE_SHARE`). Without the limit an 8,000-gold item brought 1,156 gold of profit at +3.

### R7.3 — Upgrade success and failure
| Level | Success % | Failure mode |
|---|---|---|
| +1 to +5 | 100% | — |
| +6 | 80% | Item unchanged |
| +7 | 60% | Item unchanged |
| +8 | 40% | Item unchanged |
| +9 | 30% | Downgrade by 1 level |
| +10 | 20% | Downgrade by 1 level |

**Rule:** failure at +6/+7/+8 wastes gold but does not lose progress. Failure at +9/+10 downgrades by exactly 1 (NEVER destroys). Protection Scroll (40 gems, was 50) prevents the downgrade.

This is a clean monetization surface: scroll cost is small enough to feel buyable, but spending 40 gems × 5 attempts = 200 gems per +10 push is real money pressure.

### R7.3a — The upgrade outlives the item (2026-12-31)
`POST /shop/upgrade/move`: two pieces worn in the same place swap their upgrade levels for gold. Price = `item_balance.upgrade_move_share` (0.25) of what the levels that change hands cost at the anvil, luck not counted: a whole +5 moves for 929, a whole +10 for 4,406.

**Why:** gear changes every few hero levels, and an upgrade that died with the piece was an upgrade nobody bought. Four days of the wallet ledger (2026-12-27…31, own accounts): 1,694 gold of about 75,000 earned went into upgrades. A swap, never a copy: a sale pays for upgrade levels (`salePrice`).

**What the simulator says** (`npm run sim:upgrades`, PvP only, assumed habits): moving makes the levels to +5 a smaller sink (they are bought once), and makes the push to +8 / +10 worth starting, which is where the gold and the Protection Scrolls go.

### R7.4 — Consumable cost
Consumable prices live on a **multiple-of-PvP-win** scale, level-scaled:
- Stamina Potion Small ≈ **0.85× one PvP win** at the player's level.
- Stamina Potion Large ≈ **1.7× one PvP win**.
- HP Potion Small ≈ **1.3× one PvP win**.
- HP Potion Large ≈ **2.6× one PvP win**.

- Focus Potion ≈ **10× one PvP win** (`dice.focus_potion_wins`, 2026-12-24, Art: "super expensive"). Gold only, dungeon bosses only, once a fight: R17 keeps it out of PvP.

If a consumable falls outside ±20% of its target ratio after a balance change, retune.

**Shipped (2026-10-17):** prices are flat, from live-config `consumable.price.*`
with code defaults in `consumable-pricing.ts` — stamina 100 / 250 / **2,000**
(large was 500: a full bar is ~4,800 gold of fights at L40), HP 150 / 350 / 700.
`levelScaledConsumableCost` was never built; the ratio scale above stays the
target for when it is. Potions are capped at 2 a day (`STAMINA_POTION_DR`, live key `stamina_potion_dr.daily_cap`).

**Shipped (2026-12-28, Art):** the large stamina potion costs 2,000 for the first one a hero buys in a UTC day and **4,000** for each one after it the same day (`consumable.price.stamina_potion_large_again`). At level 11 potions had taken 6,400 of the 14,000 gold a hero had spent: two full bars a day for gold left no reason to look at the gem refill (50 for the first). The count is the wallet ledger's own reason, `shop_potion_large`. The app sends `expected_cost`, what its button showed; the server takes nothing and answers 409 `PRICE_CHANGED` if its price is another. An app that sends none is from before the rule: it shows the flat price and pays it.

### R7.5 — Rows of the bag (2026-12-31, flag `bag_grid`, off)
Where the bag is a grid (`docs/02_product_and_features/BAG_GRID.md`) a hero starts with 5 rows of 6 cells and buys rows 6 to 12 for **gold only**: 2,000 / 3,000 / 4,500 / 6,500 / 9,000 / 12,000 / 16,000 (`BAG.ROW_PRICES_GOLD`, 53,000 in all). It is a convenience (R17): room, never power.
- **Each row dearer than the last**, and the first within a week's free gold: by the simulation of 2026-12-31 an active player's free gold pays for row 6 by day 5 and for all seven by day 48; a casual one for row 6 by day 9.
- **Nothing won is lost to a full bag unasked.** A thing with no room waits at the hero's feet (six at most) until he buys a row, sells junk, sends it to the chest or leaves it; a shard is made of it only past the sixth or when he says so. This is kinder than R6.8's "a full bag turns it into a shard", which still holds for a hero off the grid.
- **A sink, not a wall**: while gear lies at his feet nothing new is bought, claimed or taken from the chest; fights, and their gold and XP, go on.
- A hero who had bought "+10 slots" (5,000 gold) is given 2 rows for each (worth 5,000 at the least), and everything he owns is given cells on the day he comes onto the grid.

---

## R8 — Stamina rules

- Max stamina cap: **180** (W4 — was 120). Reasoning: a player checking in twice a day must not lose overnight regen.
- Regen rate: **1 per 8 minutes** (unchanged). Full 0 → 180 = 24 hours.
- **The clock keeps its minutes (2026-12-28).** `last_stamina_update` is the moment the next point counts from, not the moment of the last write: `calculateCurrentStamina` hands it back as `since`, and every route that stores stamina stores it too (guard: `tests/lib/stamina.test.ts`). Before, each fight stored "now", the free ones as well, and burned up to 8 minutes: a hero with a fight every 5 minutes regenerated nothing while he played. Only a full bar starts the clock anew.
- Free PvP per day: **3** (unchanged). Plus the free rematch of a close loss, once a day (R6.3).
- Refill curve: **50 / 80 / 140 / 240 gems** (W4 — was 30/45/75/120). Hard cap 4 refills/day. First refill is no longer the habitual button — it's the deliberate one.
- First refill in the player's lifetime: **15 gems** (one-time per account, whichever hero; live key `gem_costs.stamina_refill_first_ever`, 0 = off). This is Wave 1's hook. Built 2026-12-31: the refill card names it and the usual price. It counts as the day's first refill, so the next one costs the second's price. "First" is read from the wallet ledger, which starts 2026-12-27. It stays at 15 when the dear prices (R8.2) are on.
- Offline stamina regen bonus (M7 backlog): when the player has been offline 4+ hours, regen rate doubles to 1 per 4 minutes. Compensates for sleep without rewarding active grinders.

### R8.2 — What speeds the game up is dear

**Art, 2026-12-31:** "everything that speeds up the game and the levelling must be insanely expensive." The prices, kept in `backend/scripts/dear-speedups-on.sql` and **not on yet**:

| What | Now | Dear |
|---|---|---|
| Stamina refill, 1st to 4th of the day | 50 / 80 / 140 / 240 gems | 200 / 400 / 800 / 1,600 |
| Waking a cleared dungeon (R6.6) | 40 gems | 150 |
| Stamina potion, small / medium / large | 100 / 250 / 2,000 gold (4,000 again) | 1,500 / 3,000 / 8,000 |
| Stamina potions drunk a day (`stamina_potion_dr.daily_cap`) | 2 | 1 |

Why the potions move with the gems: two large ones a day (6,000 gold) gave three bars a day, and a level 50 in about 11 days without a gem (arena only, 75% wins, `xpToNextLevel` against `levelScaledReward`). Four refills a day without potions take about 7 days: some 3,500 gems now, some 20,500 dear.

**On only when players have the app that asks first.** The app before it named the day's first price and the server took the second, third or fourth one's. Now `GET /stamina/refill` gives the price, the card shows it, and the POST carries `expected_cost`: another price takes nothing (409 `PRICE_CHANGED`). An app that sends none pays the day's first price every time, the one it shows.

### R8.1 — Health between fights

Stamina is the only session limiter. A dice fight starts at full HP, and a hero needs 30% of max HP to start one (`MIN_FIGHT_HP_FRACTION` in `lib/game/fight-hp.ts`). Arena duels do not ask for it (Art, 2026-12-28): the 30% is left for boss fights.

**Shipped (2026-12-18):** a fight never leaves the hero under that 30% (`restHpAfterFight`), and an attack does not change the defender's HP. Before, the HP saved after a fight was the real leftover: 0 after a loss, and under the gate after 4 of the 23 wins in the first store cohort (6 of 25 fights in all). The next fight then needed a potion (300–350 gold after a loss, about two PvP wins at that level) or 150 minutes of regen, and that is where sessions ended, with 121–180 of 180 stamina unspent.

Consequences to know:
- **New gear keeps the share of HP (2026-12-28, `hpAtNewMax`).** Armour raised max HP and left the number: 96 of 319 became 105 of 513, under the 30%, and buying a cuirass shut the boss. Now it is 155 of 513.
- HP potions no longer gate play. Outside a fight they refill the bar, and each one drunk counts toward the Alchemist quests (daily: 1–3 consumables for 150 gold and 80 XP; weekly: 10–20). Dice combat has no in-fight use for them yet (the classic `/pvp/strike` mode did).
- **They stay in the shop (decided 2026-12-19).** Taking them off the shelf is not a server-only change. The Hero screen sends a player under 50% HP to the shop for one, and the Alchemist quests would be left with stamina potions alone, which are capped at 2 a day. Sales are small: the client logged 14 consumable purchases between 2026-10-15 and 2026-12-17, all HP potions, 16 of them, about 4,150 gold at list price, all before the HP floor. The fix belongs to a client release: either a potion gets a job in a dice fight, or potions, the low-HP prompts and the Alchemist quests leave together.
- The forced potion spend was about 70 gold per fight for a new player (24% of fights × ~300 gold). The simulator carries its own HP-potion sink for the three archetypes (0.2 / 0.8 / 1.8 small potions a day, 38 / 152 / 342 gold), which the HP floor makes too high. Without it the 30-day sink ratio goes from 0.68 / 0.69 / 0.62 to 0.64 / 0.65 / 0.59 (casual / active / whale), above the floors of 0.48 / 0.45 / 0.50; the simulator is left as it is until sales after the floor can be measured.
- Losing on purpose to feed a defender used to cost the attacker a potion or a 150-minute wait per fight; now only the attacker's stamina limits it (21 fights a day, 51 gold and 51 XP each to the defender). So the defender share got its daily cap the same day: the first **5** completed defenses of a UTC day pay (`GOLD_REWARDS.DEFENDER_PAID_PER_DAY`, live key `gold_rewards.defender_paid_per_day`, `lib/game/defender-reward.ts`), later ones move rating and record only. At most 255 gold a day from being attacked, whatever the number of attackers. This closes the 2026-10-16 audit item.
- A challenge duel pays both sides, so it has a cap of its own (2026-12-28): each hero is paid for the first **10** of his UTC day, sent and accepted together, as many as he may send (`CHALLENGES_PAID_PER_DAY`, `lib/game/pvp-match-kind.ts`). Past it he fights for the record. Defenses and challenges belong to the day they were settled on.
- The rating has a limit of its own (2026-12-28): of the fights one person opens against another in a UTC day the first **3** move it (`ELO.RATED_PER_RIVAL_PER_DAY`, live key `elo.rated_per_rival_per_day`, `lib/game/rated-fights.ts`). The rest pay as ever, so it costs nobody gold. The whole rule: `COMBAT.md`, *Rated Fights a Day with One Rival*.
- Dungeon Rush v1 is unchanged: there HP is the run's own resource between rooms.

---

## R9 — Gem economy rules

### R9.1 — Gem valuation
A gem is worth approximately **1¢** of real money at blended pack rate. Sanity-check every gem-priced action against this:

| Action category | Gem range | Rationale |
|---|---|---|
| 10-minute QoL skip | ≤ 10 gems | Roughly = F2P daily gem income |
| Daily QoL action | 30–60 gems | Refill, single boost, scroll |
| Weekly event ticket | 300–800 gems | A real player decision |
| One-time unlock | 500–2,000 gems | BP premium, slot purchase, season pass |

Anything outside these bands needs explicit design justification in the rule note next to its constant.

### R9.2 — F2P gem floor
Target **F2P gem income: 250–320 gems / month** (excluding shop spend). Sources:
- Daily login (Day 7): 25 gems/week ≈ 107/month.
- Battle Pass free track: 50 gems / 8-week season ≈ 25/month.
- Achievements (amortized): ~30/month for new players, decaying.
- Gold Mine: 10% × 1–3 gems × 18 sessions/day total ≈ 50–150/month (most variable source).

If any single source contributes > 50% of F2P income, the economy is fragile to that source's tuning. Rebalance to spread income across 4+ sources.

### R9.3 — Gem sink discipline
- Stamina refill remains the primary sink (target 60–70% of whale gem spend).
- BP premium contributes 8–12%.
- Convenience/cosmetic contributes the rest.
- **No power-buying gems sinks.** Upgrade Protection Scrolls are the closest line — and are explicitly framed as "preserve progress", not "buy progress".

---

## R10 — IAP product ladder rules

### R10.1 — Required ladder (every tier must exist)

| Tier | Price | Purpose |
|---|---|---|
| Frictionless | $0.99 | First-purchase nudge — Starter Nudge or small gem pack |
| Habit-builder | $2.99–4.99 | Starter Bundle, Adventurer's Bundle I, Monthly Gem Card |
| Standard | $9.99 | Adventurer's Bundle II, Premium Pass (sub), BP skip |
| Big spender | $14.99–19.99 | BP Instant, Adventurer's Bundle III |
| Whale | $29.99–49.99 | Warlord's Chest, Mega Bundle |
| Apex whale | $99.99 | Sovereign Pack |

**Forbidden:** missing rungs in the ladder. If a tier between two adjacent tiers has > $10 gap, add a tier or accept the conversion floor at that gap.

### R10.2 — Pack scaling
Discount from smallest gem pack to largest must be **40–60%** of $/gem. Industry norm. Current state (23%) underprices whale conversion.

### R10.3 — One-time vs recurring
- **One-time SKUs** must have hard caps on long-term value (e.g., Starter Bundle once per account).
- **Subscriptions** have no value cap but provide continuous flow (Premium Pass, Monthly Gem Card).
- **Forbidden:** one-time SKUs with unbounded daily value. (W3.D5 `premium_forever` violated this; deprecated W4.)

### R10.4 — Bundle composition
Every $9.99+ bundle must include at least:
1. Premium currency (gems).
2. A consumable utility (scrolls, potions, BP levels).
3. A vanity/identity hook (cosmetic preview, unique title flag, or "shard of X").

Pure gem packs at $9.99+ are allowed but should be clearly priced AGAINST bundles to make the bundle feel like the better deal.

### R10.5 — Test purchases
App Review and TestFlight buy in Apple's sandbox: nobody is charged, and what they get is real currency in the one database there is. So a sandbox purchase is credited to everybody only while a build is under review; the rest of the time to our own accounts (switch `iap_sandbox_enabled`, `lib/iap-sandbox.ts`; when to turn it: `docs/10_operations/RELEASE_IOS.md`).

---

## R11 — Premium Pass (subscription) rules

(Effective once `PREMIUM_PASS_MIGRATION.md` is implemented; see that doc for migration sequence.)

**Shipped (2026-10-17 note):** `premium_pass_monthly` is $4.99 / 30 days with
300 gems per renewal, and `premium.ts` grants +25 gems/day, +10% gold, +20% XP
and 5 free PvP fights. The $9.99 / annual tiers, 2× quest gold and the
subscriber shop slot below are spec, not built.

- Price: $9.99/month or $79.99/year (~33% annual discount).
- Benefits:
  - **+10% gold multiplier** (applied LAST in reward stack — does not compound CHA).
  - **+20 gems / day** (claim via Daily Login UI).
  - **2× daily quest gold reward.**
  - **Exclusive daily shop slot** with a rotating subscriber-only deal (cosmetic / convenience).
  - **"Chosen" cosmetic title.**
- **Does NOT include:** combat stat boosts, exclusive items with stats, exclusive arena queue, exclusive matchmaking. Premium is a comfort product, not a power product.
- Existing `premium_forever` owners are **grandfathered indefinitely** at their current 25 gems/day + 10% gold benefit. Their entitlement does not lapse.

---

## R12 — Battle Pass rules

- Season length: **8 weeks**.
- Free track: **100 levels**, includes 50 gems total + cosmetics.
- Premium track: **+50 levels** (150 total), includes 100+ gems, rare items, BP-exclusive cosmetics.
- Premium price: **600 gems** (2026-12-28, Art; W4 had it at 700). The $4.99 Adventurer's Bundle holds 600 gems: at 700 the bundle bought for the pass left the player short of it.
- BP XP: 100 + N × 50 to reach level N.
- Skip offers: **+10 levels @ 300 gems**, **+25 levels @ 700 gems**, **Instant unlock (+50 levels + premium) @ $14.99**.
- Weekly Challenges contribute ~750 BP XP/week for active players (5 slots × 150 each).

**Rule:** premium track must include ≥ 1.5× the gem value of its purchase price. (600 gems in → 900+ gems' worth out across the season.) This is the recurring-purchase trust contract.

**Not met yet (counted 2026-12-28):** the live season's premium row has 30 rewards: 90 gems, 11,400 gold, 7,200 XP, 360 energy and 3 items.

**Shipped (2026-12-28):** the pass screen says how many premium rewards the levels already passed have put aside, and what they add up to.

---

## R13 — Gold Mine and passive systems

**Shipped (2026-10-17 note, `gold-mine.ts`):** 3 slots max, no premium 4th slot,
boost is **15 gems for ×2 haul** (not a skip), yield does not scale with level.
The bullets below are the spec this was written against; the gold mine is
mid-rewrite (GOLD_MINE_REDESIGN_2026-10-16), so retarget them there.

**Shipped (2026-12-24, `runaway-cart.ts`):** the bonus round became the Runaway Cart: up to 150 gold a ride (was up to 19.5 % of the cart), **3 rides per account a day**, a secret chest in 35 % of rides with 5 % gear and a guarantee at 20. The day's limit is what keeps the rule below; raise it only together with the test that checks it. Numbers: BALANCE_CONSTANTS, *Runaway Cart*.

- Base session: **4 hours**, **40–100 gold reward** (`Gold Mine Yield`).
- 10% chance of 1–3 gem drop per session.
- Slots: 1 base + 2 unlockable (50 gems each) = 3 max for F2P. Premium Pass unlocks a 4th at +50% yield.
- Boost cost: **10 gems** (W4 — was 3; restored to original W3.D4 value). Bulk skip available at 5 × 9 = 45 gems (10% bulk discount).
- Yield scales with character level: **+10% per 5 character levels**, capping at L40 (+80%).

**Rule:** Gold Mine income should never exceed 25% of an Active player's daily gold income. If it does, rebalance the slot count or yield, not the boost cost (boost cost is a monetization knob, not a yield control).

---

## R14 — Item economy rules

### R14.1 — Drop distribution (locked)
50% common, 30% uncommon, 15% rare, 4% epic, 1% legendary. Do not adjust without explicit Game Director approval — these ratios anchor every loot calculation.

### R14.2 — Stat roll floors per rarity
| Rarity | Roll floor (% of max) |
|---|---|
| Common | 40% |
| Uncommon | 55% |
| Rare | 65% |
| Epic | 75% |
| Legendary | 85% |

A higher rarity must always feel like an upgrade over a lower one. An unlucky epic must not roll below an average rare. Implementation: clamp roll to `floor × maxStatForLevel` after RNG.

### R14.5 — A drop fits the hero and what he beat
The random gear of a fight (`lib/game/loot.ts`, rules in `lib/game/loot-fit.ts`) is taken:

- **from the levels around him and the monster**: no more than 6 under the lower of the hero's level and the monster's, no more than 2 above it. A boss far under the hero drops that boss's gear, not the hero's;
- **against the slot it would take**, not against worn gear of its own kind (`lib/game/equip-slots.ts`: a necklace hangs where an amulet does, an accessory goes to the off-hand a relic takes, a ring has two fingers). A found piece must reach 0.9 of the worn one's power; an empty slot takes anything;
- **weighed for his class**: another class's attack stat (STR, AGI or INT) counts for a quarter;
- **with a pity lift to epic at most**: 5 empty drops in a row lift the next one's rarity by one step, 10 by two. A legendary comes only from the roll of R14.1.

What does not fit becomes a shard. A boss chest that holds no gear (empty, or only a shard) pays its gold part (R6.6).

Until 2026-12-29 a hero in a necklace "wore no amulet", and with twelve kinds of gear for eleven slots every hero had two such kinds: nearly every drop was a level 1–5 piece for one of them (a Copper Chain from the Lich King of level 20). In the gear of his level, of 20,000 drops (`npm run sim:loot`):

| Hero | A piece far under his level: before → now | A piece better than the worn one: before → now | Legendary: before → now | Shard: before → now |
|---|---|---|---|---|
| Level 14 | 93% → 0 | 4.0% → 8.0% | 1.7% → 1.6% | 0 → 86% |
| Level 20 | 93% → 0 | 4.5% → 11.3% | 2.1% → 1.8% | 0 → 82% |
| Level 30 | 98% → 0 | 2.6% → 2.7% | 2.4% → 2.7% | 0 → 97% |
| Level 50 | 99% → 0 | 2.4% → 2.5% | 3.4% → 3.5% | 0 → 97% |

A warrior; the other classes are within a point. A drop sold brings 109–159 gold on average at levels 14–20 (132–158 before) and 90–235 from 30 on (202–319 before): the junk that was sold is gone, and the chest's gold part and R6.9 pay more than that back.

**Open (Art's decision).** The catalog drops no rares at levels 11–15 and 21–50 and no epics from 26, so most rolls find nothing of the hero's level; and nothing in the game spends shards yet. Either the catalog gets those pieces or shards get a use.

### R14.3 — Sell prices
| Rarity | Sell price (gold) |
|---|---|
| Common | 10 |
| Uncommon | 25 |
| Rare | 60 |
| Epic | 150 |
| Legendary | 400 |

**Shipped (`item-balance.ts`, 2026-10-17 note):** the table is the per-level
base — sell = base × itemLevel (an L50 legendary sells for 20,000), shop buy =
sell × 4. The flat numbers above were the original spec.

**Shipped (2026-12-18):** shop and sell prices are stored per item in the `items` table (119 rows); neither table above is charged. Legendary gear sells in the shop at 12× its sell price (was 4×, migration `20261218_legendary_shop_price`): 22,500–96,000 gold. At 4× a full-stamina player owned all twelve legendary slots on day 30; at 12× it is day 55.

These are **trash-removal prices**, not economic value. Players who actually want to monetize a duplicate use the **shard system** (M2 backlog): auto-dismantle below player level → essence shards → reforge / reroll / transmog sinks.

### R14.4 — Set bonuses
A 5-piece set bonus must always feel **decision-worthy**, i.e. better than equipping the best individual pieces from across slots. If sets are dominated by mix-and-match in simulator, retune.

---

## R15 — Tutorial and starter rules

- Starting bundle: **500 gold + 3 small HP potions + starter weapon + 1 common chest armor (pre-equipped)**.
- First Victory Chest (after first PvP win): **200 gold + 1 uncommon item + 20 gems**.
- L10 milestone: gold + gems + a clear UI banner. Shown on the Level Up card since 2026-12-28, for every level that pays (`GET /milestones?from_level=` → `just_paid`); before, the 1,000 gold and 20 gems came without a word.
- Tutorial NPC quests pay out at ~3× normal daily quest rate to amplify abundance feel.

**Rule:** the first 30 minutes must contain at least one **"I got something rare"** moment (uncommon+ item, gem grant, or class-defining unlock).

**Shipped (2026-12-18):** the Hub quest chain as the server runs it (`TUTORIAL_QUESTS`, `LIVE_TUTORIAL_QUEST_IDS` in `lib/game/tutorial.ts`). Quest gold is paid once per account.

| Level | Quest | Counted when | Reward |
|---|---|---|---|
| 1 | Suit Up | a non-weapon item is equipped | 200 gold |
| 1 | Battle Hardened | an arena win, bot or player, ×3 | 300 gold + 1 medium HP potion |
| 3 | Into the Depths | a boss win | 200 gold |
| 5 | Gold Vein | a dig is started | 250 gold |
| 10 | Path of Glory | the battle pass is opened | 400 gold |

Until this date only the first two existed for players: nothing created the later rows, and the second one was not counted in dice combat. "Gold Vein" and "Path of Glory" were designed with an instant mine and a battle-pass level as rewards; the claim never could grant either, so they pay gold until it can. "Brotherhood" (join a guild, level 15) stays off: there is no guild to join. A quest is shown only if the server counts it and the claim can pay it.

**Gate of Trials (2026-12-27):** the three seals pay nothing of their own. The gate used to promise 150 gold, 25 XP and 3 gems that nothing granted (QA 2026-12-27). It now shows what the server pays for the same deed: Suit Up and Into the Depths, read from the quests themselves (`FTUEObjective.questId`), and no number for the first fight, which pays as any arena fight does.

### R15.1. The gift for binding a guest's hero, and the wall (Art, 2026-12-27)

- **Gift:** 1,500 gold + 50 gems, once per account (`ACCOUNT_ONCE.bindGift`), for a guest who binds to Apple, Google or an email. The app offers it from level 3, where the first uncommon gear can be worn: five pieces cost 1,330 in the catalog. 50 gems are one full stamina refill. It stays under the Starter Bundle in both currencies (test: `tests/lib/guest-bind.test.ts`).
- **Wall:** from level 5 a guest starts nothing new (arena, dungeons, Descent, mine, shell game, deeds) until the hero is bound, and there is no gift any more. What is under way is finished. The server refuses with 403 `GUEST_BIND_REQUIRED`; purchases, settings, support and deleting the account stay open.
- **Switch:** `guest_bind.wall_from_day` (YYYYMMDD, UTC) is 0, no wall. Set it only when the app that shows the wall is out. Guests from before that day keep the gift and the road for `guest_bind.grace_days` (7), whatever their level.
- **His purse:** the first guest brings all he has to the account. A later one leaves behind what both were paid once (the welcome gold, the starter quests, milestones, crystals), unless he has bought something; and an account takes in one guest a UTC day (`lib/game/account-transfer.ts`).
- All six numbers are in the admin panel under Rewards. Code: `lib/game/guest-bind.ts`, `BindHeroModal.swift`.

### R15.2. A friend who comes by a code

500 gold and 10 gems to the one who invited him when he reaches level 5, 250 gold to himself at the start (`REFERRAL_BONUS`). A friend is a person: he counts once, whatever heroes he makes, and an account is paid for **20** friends, whichever of its heroes brought them (2026-12-28; it used to be 20 for each hero).

---

## R16 — Live-tuning safety

Any change to `balance.ts` constants is a balance change. It must:

1. Pass **economy-simulator** sink-ratio test for all 3 archetypes.
2. Update **`docs/06_game_systems/BALANCE_CONSTANTS.md`** in the same commit.
3. If reward/cost direction changes, post a note in `docs/06_game_systems/CHANGELOG.md` with the W-week number and rationale.
4. Not be deployed mid-season (8-week cadence). Changes go live at season boundaries unless flagged as P0 fix.

**Forbidden:** silent rebalancing through admin-panel live config without updating these docs. Live config is for emergency mitigation only.

---

## R17 — Anti-pay-to-win line

Premium spend can only buy:
- **Time** (skips, refills, instant completion).
- **Convenience** (extra slots, auto-claim, queue priority for subscribers).
- **Cosmetics** (titles, skins, banners, mounts).
- **Determinism** (legendary shards, protection scrolls — F2P-obtainable, premium-accelerated).

Premium spend cannot buy:
- **Combat stats** (no exclusive premium items with stats).
- **Matchmaking advantage** (no priority opponent selection).
- **Information advantage** (no exclusive opponent telemetry).
- **PvP-affecting consumables** (no buffs that activate during PvP combat).

This is the line. If a proposal walks up to it, reject the proposal — even at revenue cost.

---

## R18 — Health metric tripwires

These metrics are checked weekly by the analytics-lens agent. Crossing any tripwire opens a balance review ticket.

| Metric | Tripwire |
|---|---|
| D1 retention | < 35% |
| D7 retention | < 18% |
| D30 retention | < 8% |
| Conversion (any spend by day 14) | < 4% |
| ARPDAU (paid users only) | < $0.45 |
| Sink ratio (any archetype) | outside R4 bands for 14 consecutive days |
| Upgrade abandonment rate at +8 | > 60% |
| F2P median gem bank (L20+) | > 800 (too generous) or < 50 (too tight) |
| Premium Pass churn rate | > 18%/month |
| Dungeon vs PvP session ratio | < 25% dungeon (content collapse) |

---

## R19 — Document hygiene

- This document is the constitution. `BALANCE_CONSTANTS.md` is the current numbers. `CHANGELOG.md` is the diff log.
- If a rule changes here, **bump the version number at the top** and add a note explaining the change.
- Code comments in `balance.ts` should reference rule numbers (`R3`, `R7.3`, etc.) rather than re-explaining the rationale.
- If a constant in `balance.ts` is not referenced by any rule here, either: (a) add the rule, (b) remove the constant, or (c) move it to live-config. Orphan constants are how economies drift.

---

## R20 — Deeds beyond the wall

**Shipped (2026-12-26, `world-deeds.ts`), shut behind the `world_deeds` flag.** Every spot of the open world has a mini-game of its own. The app plays it and reports how it went, so the server cannot tell a played win from a claimed one. The economy is therefore held by the day's sum, never by trust in a single result.

- A place pays **gold and XP only**, **once per UTC day per account** (all its heroes together). Once it has paid, playing it again that day is free and pays nothing.
- A go at a place that still pays costs its stamina (0, 5 or 10), win or lose. Nothing is sold inside a deed: no hint for gold, no retry for gems, no ransom, until each has a rule here.
- Pay is counted in arena wins at the hero's level (`levelScaledReward`, R3): a place's share × how well it went (the reported share is bounded to 0.1–1). XP is half of that share (`DEED_XP_PART`): fights stay the way to level.

**Rules** (guard: `tests/economy/world-deeds-share.test.ts`):

1. A full clean round, every place an Active player's hero can reach, stays **under 25% of that player's daily gold**, by both readings: of the day with the deeds, and of the day without them. Measured at level 30: 1,115 gold for 80 stamina, 17% and 21%.
2. The whole map is worth **no more than 4.25 arena wins of gold** a day (now 4.25: full).
3. A paid place never pays more than **half an arena win per stamina** (now at most 0.05 of a win per point, against 0.1 for a won fight).
4. The free places together pay **no more than 1.25 arena wins** (now 1.15).
5. A full round takes **no more than half the stamina bar** (now 90 of 180).
6. A full round a day never teaches more than **15% of the hero's current level** (now at most 13.9%, at level 20).

7. The sums above are counted on the first notch. **The ten notches** (2026-12-27, Art: "the mini-games must get harder, say ten levels") add **no more than a fifth of the gold** (`DEED_NOTCH_GOLD`: 2% a notch, +18% on the tenth) and no XP. The tenth notch at every place still stays under the quarter of rule 1 by both readings and above the sink floor of R4. Measured 2026-12-27 at level 30: 1,300 gold, 19% and 24%. That is as high as it goes: rule 1 leaves no room for more.

A notch is opened by a win on the highest open one that is worth at least half of the place's pay (`DEED_NOTCH_SHARE`), at most one a UTC day at a place, for the whole account; so nobody plays the tenth before the tenth day. Nothing opens a notch but playing: it is not sold.

**The one place that is a fight** (2026-12-26, the Crossroads, `deed-duel.ts`): there the server does see the result. Its go is opened and priced like any other, but it is spent on a dice duel against another player's hero, and only a duel the server saw won pays (`/world/deeds/finish` refuses it). Its pay, its once-a-day and its share in the sums above are unchanged. The fight moves nothing of the arena (no rating, no record, and it uses up no paid defense of the one who waited) and costs no HP or wear: the go's stamina is its whole price.

**Your Outline** (2026-12-28, `shadow`, `WorldDeed.walker`): the shade who walks by the Shadow Realm is fought the same way, from level 15, against the hero's own copy. He is free and pays 0.05 of an arena win of gold and 0.1 of XP, once a day, with no notches: that is all rules 2, 4 and 5 had left. He is no place, so the hall for winning at every place does not ask for him.

**Known and watched:** the deeds add gold and no gold sink. The Active player's simulated sink ratio (R4) goes from 0.69 to 0.56 with a full round every day, and to about 0.45 with the Gold Mine at its own cap as well: the very floor `sink-ratio.test.ts` holds for a day with neither. A Casual hero (level 15) who did the whole round every day would take 26% of his day from it; the rule is written for the Active player, as R13 is. Raise a share only together with a sink.

### R21. The shared chest is a gold sink

One per account, four sizes: 1 500 / 6 000 / 18 000 / 45 000 gold for 20 / 40 / 70 / 100 places (Art, 2026-12-27). A bigger one costs the difference, so buying step by step is never dearer. Never sold for gems. Things in the chest are never lost: a chest only grows. Accounts that kept things in the old free chest were given the smallest one that holds them (migration `20261227_bought_chest`).

### R22. The tavern's two daily gifts

Art, 2026-12-27: "Grotmund gives a healing elixir once a day." Two gifts, each once per **account** per UTC day, whichever hero asks (five heroes do not mean five gifts):

- **Grotmund's vial:** one Small Health Potion (`health_potion_small`, 150 gold in the shop) into the stock of the hero who asks.
- **The Thief's find**, one of three, equally likely: 150 gold to the account (wallet reason `tavern_find`), one Small Health Potion, or one Small Stamina Potion.

Worth about 150 + 117 gold a day at shop prices, of which 50 a day comes as gold on average: under 2% of an Active player's day. The account's mark of the day is the guard (R6.7); what was given, and to whom, is a `minigame_sessions` row with the id `tavern_<gift>:<user>:<day>`. Beyond the gifts the tavern sells only Grotmund's drinks (R22.1), and the bone lock in Mort's box pays nothing (it is a tale kept on the device).

**The glove** (Art, 2026-12-30: "let him give me my glove back, as if we caught him"): the Thief in the city, caught, gives the hero's glove back once per **account** (`ACCOUNT_ONCE.thiefGlove`), from level 4, when the tavern opens. It is a pair of Iron Gauntlets (uncommon, level 3, 250 gold in the shop); a full bag turns it into a shard. The talk then leads to the room above the tavern.

### R22.1. Grotmund's drinks

Art, 2026-12-30: the barkeep sells swill, clean water and the blood of the Remembering. A drink works in the hero's **next fight with a dungeon boss or a beast of the world**, one fight, and never in the Arena (R17). Gold only. Prices follow the hero's level (`levelScaledReward(PVP_WIN_BASE)` × wins, `tavern-drinks.ts`):

| Drink | Arena wins | What it does |
|---|---|---|
| Blue beer, first mug | 2 | he starts with 3 Focus |
| second mug | +3 | with 4 |
| third mug, Flooded | +5 | with 5; for the first 3 rounds his blood throws the attack die: always the head, and he cannot touch it. The foe's blows are 10 % harder for the whole fight |
| Clean water | 10, once a day per account | the foe does not smell him and misses the first round |
| Blood of the Remembering | 8, once a day per account | only against a foe that has already killed this hero: the place it wounds first takes half damage from then on |

- Mugs go in order, 1, 2, 3; nothing else mixes. The hero carries one drink, spent when the fight starts. Blood is not spent on a foe that never killed him.
- Three mugs cost the ten wins of the Focus potion (R7.4) and are worth about the same.
- **Measured** (12,000 fights a cell, 4 classes × 3 paths × 5 bosses, boss 3 levels above the hero, base 55 %): +3 / +7 / +12 points for the mugs, +13 water, +12 blood. At his own level, base 92 %: +1 to +5. `docs` of the run: project note `TAVERN_DRINKS_SIM_2026-12-30`.
- Wallet reason `tavern_drink`; marks `ACCOUNT_DAY.tavernWater`, `tavernBlood`; the drink held is the row `tavern_drink:<hero>` in `minigame_sessions`.

### R23. What lies about beyond the wall

Art, 2026-12-28 ("a coin drops, or some gem"), prototype approved the same day. **Shipped shut behind the `world_finds` flag** (`world-finds.ts`). Small finds on the open world, and three walkers with a coin on them. A treat for looking closer, not an income:

- **Eight finds a day** out of 26 places, dealt by the server from the account and the UTC day, no kind twice. Each pays **0.05 of an arena win** of gold at the hero's level; each of the three walkers 0.03. Once per **account** per UTC day, whichever hero.
- **The richest day stays within 3% of an Active player's gold** (level 30: about 160). It stands beside the deeds' round (R20) and needs no stamina.
- **One gem a week at most** per account (UTC, from Monday): the first nest or block of ice of the week holds it instead of gold; the next ones hold gold. About 4 a month against the R9.2 budget of 250–320.
- The listening mushrooms pay nothing: they tell a rumour.

Wallet reason `world_find`. What was taken is remembered by the account, a mark for every place and one for the gem of the week (R6.7). Guard: `tests/economy/world-finds-share.test.ts`.

### R25. The door with a face

Art, 2026-12-28: at level 4 a quest opens the Descent (`face-door.ts`). It pays little, once:

- **The Knot** (300 HP, level 4): 60 XP, once per hero, and the half of a jaw the quest needs. No gold, no loot roll, no stamina: a quest must not stall on an empty bar, and a lost fight pays nothing.
- **Two purses in its nest**, 0.3 of an arena win each, once per **account** (`account-once.ts`): a hero deleted and made again finds the nest empty. Wallet reason `dungeon_find`.
- **The first descent is free**: 30 stamina, once per hero.

### R24. The hand pays for Skargath, and five bosses hold the hand

Art, 2026-12-26: a piece of Skargath's Hide on every win, never the same one again; one hand serves several wins; **no daily limit**. The bones are the limit (`skargath/raid.ts`), shut behind the `skargath_raid` flag.

- Five bones make a hand (`HAND_WINS` 6: a whole set for one hero). A win burns one, a defeat burns nothing, a raid costs no stamina.
- A win gives one piece and nothing else: no gold, no XP. Shades take nothing. With all six pieces he gets one of them again (sells for 3,500 gold).
- Bones are never sold, for gold or gems, and take no room in the bag.
- **Where they come from** (Art, 2026-12-28: "scatter them over the world, among the bosses"; `skargath/fingers.ts`): Mycora the middle one, Magroth the ring, the Rime Scavenger the forefinger, the Nameless Drowned the little one, Malachar the thumb. While the Infernal Throne is shut (`dungeons.is_active`), Nyxul holds the thumb.
- **The first is sure:** the first paying win over the holder gives his finger, whenever he was beaten before. After that `FINGER_CHANCE` 25%, `FINGER_PITY` +10 for every paying win without it, and back to 25% once it has dropped.
- **One win a UTC day** over each holder pays, a woken dungeon included.
- Pace, at 67% of fights won and five fights a day: the next hand in about 7 days, about six wins, a whole legendary set of one hero. An estimate, not telemetry.

---

## Appendix — rule → constant map

Quick reference for code reviewers:

| Rule | Constants in balance.ts |
|---|---|
| R3 | `levelScaledReward()` (LEVEL_REWARD_SCALE) |
| R4 | (enforced by economy-simulator) |
| R6.2 | `WIN_STREAK_BONUSES` |
| R6.3 | `LOSS_STREAK_BONUSES`, `FREE_REMATCH` |
| R6.6 | `DUNGEON_LAPS` |
| R6.9 | `DUNGEON_PAY` (`dungeon-pay.ts`) |
| R6.7 | `ACCOUNT_DAY`, `ACCOUNT_USES` (`account-day.ts`), `HERO_SLOTS`, `HEROES_A_DAY` (`hero-slots.ts`) |
| R7.1 | `REPAIR_COSTS`, `repairCost()` |
| R7.2 | `UPGRADE_COSTS`, `upgradeCost()` |
| R7.3 | `UPGRADE_CHANCES`, `UPGRADE_FAILURE_MODE` (M-backlog) |
| R8 | `STAMINA`, `STAMINA_REFILL_DR`, `staminaRefillGemCost()`, `GEM_COSTS.STAMINA_REFILL`, `CHALLENGES_PAID_PER_DAY` (`pvp-match-kind.ts`), `ELO.RATED_PER_RIVAL_PER_DAY` |
| R10 | `IAP_PRODUCTS` |
| R11 | `premium.ts` (PREMIUM_GOLD_MULTIPLIER, PREMIUM_DAILY_GEMS) |
| R12 | `BATTLE_PASS`, `BP_WEEKLY`, `bpXpForLevel()` |
| R13 | `GEM_COSTS.GOLD_MINE_*` |
| R20 | `world-deeds.ts` (`WORLD_DEEDS`, `DEED_XP_PART`, `DEED_MIN_SHARE`) |
| R21 | `STASH_CHESTS`, `chestCost()` (`stash-chest.ts`) |
| R22 | `TAVERN_VIAL`, `TAVERN_FINDS`, `THIEF_GLOVE` (`tavern.ts`) |
| R22.1 | `DRINK_WINS`, `DRINK_EFFECTS` (`tavern-drinks.ts`) |
| R25 | `KNOT`, `purseGold()` (`face-door.ts`) |
| R24 | `HAND_WINS`, `RAID_LEVEL` (`skargath/raid.ts`), `FINGER_CHANCE`, `FINGER_PITY` (`skargath/fingers.ts`) |
| R14.1 | `RARITY_DISTRIBUTION` |
| R14.5 | `LOOT_LEVEL_BAND`, `GEAR_AWARE_ALPHA`, `OFF_CLASS_ATTACK` (`loot-fit.ts`), `ITEM_TYPE_TO_SLOTS` (`equip-slots.ts`) |
| R14.3 | item sell prices (in `loot.ts` / `item-balance.ts`) |
| R6.1, R15 | `tutorial.ts` (`REFERRAL_BONUS`), `daily-login.ts` |

---

*End of constitution.*

**Dice nests (2026-12-28).** A cosmetic sink without stats: 500–3,000 gold, 100–250 gems. A gold or gem hall's nest alone costs about a third of the hall, and buying the hall later still brings it. Seven are boss drops (10 % a win, +5 % for each win without it, once per account), never sold. None for real money on its own.
