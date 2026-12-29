# The boss curve for the gear heroes really wear — 2026-12-29

Art, 2026-12-29: "a hero beats a boss seven levels above him on auto play: levels, gear and tactics mean nothing". This is the first half of the answer, the boss at the hero's own level. The second half, a boss above him, is `LEVEL_GAP_2026-12-29.md`.

## What was wrong
The curve of 2026-12-27 (`BOSS_CURVE_TALENTS_2026-12-27.md`) was set on "a hero in the gear expected at his level": rares, and from level 35 a few epics. Nobody wears that.

`npm run sim:progression -- --kit` plays the game's own rewards, drops and shop day by day. A casual player (8 fights a day), a regular one (14) and a hardcore one (21) wear nearly the same on the day they reach a level, because the level is what opens the shop's shelves:

| Level | Rares | Epics | Legendaries | (of 11 slots) |
|---|---|---|---|---|
| 8 | 7 | 1–2 | 0 | the rest uncommon |
| 10 | 6–7 | 3–4 | 0 | |
| 12 | 5 | 5 | 0 | |
| 14 | 3–4 | 6–8 | 0 | |
| 16 | 1–2 | 9–10 | 0 | |
| 20 | 1 | 10 | 0 | |
| 26 | 0 | 11 | 0 | |
| 30 | 0 | 10 | 1 | |
| 40 | 0 | 8 | 3 | |
| 50 | 0 | 5–6 | 5–6 | |

In that gear **every boss of the game, the last ones included, fell in 98–100% of the fights on auto play**, in four or five rounds, for all four classes (the `real before` column below).

The root is in the stats: a level gives a hero 3 stat points, one epic piece gives about 23, and epics are sold from level 6. The best gear of level 10 and of level 20 is nearly the same (an epic of 6–10 has 23 stat points, one of 16–20 has 31), so between those levels a hero's strength barely depends on his level at all.

## The rule now
The yardstick of 2026-12-27 stays, with the gear put right: a hero of the boss's level, **in the gear a hero of that level wears** (`expectedKit` in `backend/tests/helpers/talent-sim.ts`), who spent half his skill points, on auto play (no Focus spent): about 90% on floor 1, 80% on floor 5, 65% on floor 10 up to L34 and 75% after it. World beasts: about 72%.

- **HP ×1.07–1.5**: by exactly as much as the hero in real gear hits harder than the hero in rares. The fight is as long as it was meant to be (5–7 rounds); no boss became a sponge.
- **Damage ×1.35–3.9**: the rest. A hero in epics has far more health and armor than one in rares, and only a harder blow reaches him.
- **A mage's Ward 0.2 → 0.3** (`dice.mage_ward`, monsters only, never PvP): against the harder blows he was the last of the four at every boss, by 10 to 30 points.
- Level, defense and speed of every boss stay. Training Camp is untouched.

## Before and now
Real dice engine, 10,000 fights a cell (all four classes and their three talent paths), seed 7; `npm run sim:bosses`. Win % of the hero, **auto / by hand**. `weak`: rares, half the points. `real`: the gear of the level, half the points. `best`: the best gear of the level (all legendary from 26), every point.

| Boss | Level | HP / damage before → now | weak before | weak now | real before | real now | best before | best now | rounds before → now | health left (real, now) |
|---|---|---|---|---|---|---|---|---|---|---|
| desecrated catacombs 1 | 10 | 630 / 53 → 670 / 71 | 89% / 98% | 71% / 89% | 98% / 100% | 90% / 98% | 100% / 100% | 100% / 100% | 4.6 → 4.7 | 53% |
| desecrated catacombs 5 | 14 | 805 / 59 → 955 / 157 | 81% / 95% | 11% / 30% | 100% / 100% | 75% / 93% | 100% / 100% | 96% / 99% | 4.4 → 4.8 | 47% |
| desecrated catacombs 10 | 20 | 1335 / 61 → 1720 / 188 | 66% / 90% | 3% / 12% | 100% / 100% | 64% / 87% | 100% / 100% | 92% / 98% | 5.0 → 5.6 | 39% |
| volcanic forge 1 | 20 | 800 / 66 → 1030 / 199 | 91% / 98% | 17% / 37% | 100% / 100% | 90% / 97% | 100% / 100% | 98% / 100% | 3.4 → 3.9 | 57% |
| volcanic forge 5 | 24 | 1235 / 62 → 1850 / 223 | 81% / 95% | 2% / 11% | 100% / 100% | 81% / 95% | 100% / 100% | 98% / 100% | 3.9 → 5.2 | 47% |
| volcanic forge 10 | 30 | 1775 / 65 → 2620 / 249 | 66% / 90% | 1% / 5% | 100% / 100% | 64% / 88% | 100% / 100% | 100% / 100% | 4.9 → 6.1 | 38% |
| fungal grotto 1 | 30 | 1640 / 71 → 2420 / 244 | 91% / 98% | 5% / 20% | 100% / 100% | 91% / 98% | 100% / 100% | 100% / 100% | 3.6 → 4.7 | 57% |
| fungal grotto 5 | 32 | 1905 / 78 → 2865 / 293 | 80% / 95% | 2% / 11% | 100% / 100% | 80% / 94% | 100% / 100% | 100% / 100% | 4.0 → 5.2 | 48% |
| fungal grotto 10 | 34 | 2220 / 85 → 3315 / 327 | 68% / 90% | 1% / 6% | 100% / 100% | 65% / 88% | 100% / 100% | 100% / 100% | 4.5 → 5.7 | 42% |
| scorched mines 1 | 35 | 2270 / 87 → 3145 / 262 | 75% / 92% | 3% / 15% | 100% / 100% | 91% / 98% | 100% / 100% | 100% / 100% | 4.1 → 5.2 | 57% |
| scorched mines 5 | 37 | 2840 / 101 → 3745 / 285 | 49% / 78% | 2% / 9% | 100% / 100% | 80% / 95% | 100% / 100% | 100% / 100% | 4.8 → 5.8 | 47% |
| scorched mines 10 | 39 | 3125 / 108 → 4315 / 289 | 35% / 69% | 0% / 5% | 100% / 100% | 76% / 94% | 100% / 100% | 100% / 100% | 5.1 → 6.3 | 45% |
| frozen abyss 1 | 40 | 3015 / 102 → 4095 / 283 | 65% / 88% | 2% / 12% | 100% / 100% | 90% / 98% | 100% / 100% | 100% / 100% | 4.5 → 5.7 | 57% |
| frozen abyss 5 | 42 | 3445 / 119 → 4555 / 341 | 42% / 73% | 1% / 6% | 100% / 100% | 79% / 95% | 100% / 100% | 100% / 100% | 5.0 → 6.1 | 49% |
| frozen abyss 10 | 44 | 3750 / 127 → 5085 / 334 | 30% / 62% | 0% / 4% | 100% / 100% | 77% / 95% | 100% / 100% | 100% / 100% | 5.3 → 6.6 | 47% |
| clockwork citadel 1 | 42 | 3220 / 102 → 4255 / 316 | 66% / 89% | 2% / 11% | 100% / 100% | 90% / 98% | 100% / 100% | 100% / 100% | 4.6 → 5.6 | 57% |
| clockwork citadel 5 | 44 | 3660 / 119 → 4965 / 352 | 45% / 75% | 1% / 6% | 100% / 100% | 80% / 95% | 100% / 100% | 100% / 100% | 5.0 → 6.1 | 49% |
| clockwork citadel 10 | 46 | 3965 / 127 → 5240 / 358 | 33% / 65% | 0% / 4% | 100% / 100% | 76% / 95% | 100% / 100% | 100% / 100% | 5.4 → 6.5 | 46% |
| realm of light 1 | 45 | 3445 / 116 → 4630 / 343 | 59% / 84% | 2% / 10% | 100% / 100% | 89% / 98% | 100% / 100% | 100% / 100% | 4.5 → 5.6 | 56% |
| realm of light 5 | 47 | 4070 / 136 → 5365 / 345 | 32% / 64% | 1% / 5% | 100% / 100% | 82% / 96% | 100% / 100% | 100% / 100% | 5.3 → 6.4 | 49% |
| realm of light 10 | 49 | 4600 / 151 → 5980 / 383 | 19% / 49% | 0% / 3% | 100% / 100% | 78% / 95% | 100% / 100% | 100% / 100% | 5.8 → 6.9 | 48% |
| abyssal depths 1 | 46 | 3585 / 112 → 4735 / 353 | 65% / 87% | 2% / 10% | 100% / 100% | 90% / 98% | 100% / 100% | 100% / 100% | 4.6 → 5.6 | 57% |
| abyssal depths 5 | 48 | 4220 / 136 → 5570 / 415 | 36% / 67% | 0% / 4% | 100% / 100% | 81% / 96% | 100% / 100% | 100% / 100% | 5.1 → 6.2 | 52% |
| abyssal depths 10 | 50 | 4750 / 151 → 6290 / 398 | 22% / 53% | 0% / 2% | 100% / 100% | 77% / 95% | 100% / 100% | 100% / 100% | 5.8 → 7.0 | 49% |
| shadow realm 1 | 50 | 4475 / 141 → 5925 / 365 | 44% / 73% | 1% / 7% | 100% / 100% | 92% / 99% | 100% / 100% | 100% / 100% | 5.0 → 6.2 | 60% |
| shadow realm 5 | 50 | 4970 / 160 → 6580 / 391 | 21% / 51% | 0% / 3% | 100% / 100% | 80% / 96% | 100% / 100% | 100% / 100% | 5.8 → 7.0 | 50% |
| shadow realm 10 | 50 | 5075 / 162 → 6720 / 382 | 14% / 43% | 0% / 2% | 100% / 100% | 76% / 95% | 100% / 100% | 100% / 100% | 6.1 → 7.4 | 47% |
| infernal throne 1 | 50 | 4535 / 137 → 6005 / 367 | 45% / 75% | 1% / 7% | 100% / 100% | 91% / 99% | 100% / 100% | 100% / 100% | 5.0 → 6.2 | 60% |
| infernal throne 5 | 50 | 5050 / 151 → 6685 / 390 | 24% / 54% | 0% / 3% | 100% / 100% | 80% / 96% | 100% / 100% | 100% / 100% | 5.8 → 7.0 | 50% |
| infernal throne 10 | 50 | 5135 / 162 → 6800 / 399 | 14% / 43% | 0% / 2% | 100% / 100% | 72% / 93% | 100% / 100% | 100% / 100% | 6.2 → 7.4 | 46% |
| The Rootmother | 30 | 1890 / 72 → 2790 / 244 | 66% / 90% | 1% / 6% | 100% / 100% | 71% / 92% | 100% / 100% | 100% / 100% | 4.7 → 6.1 | 41% |
| The Pool Keeper | 32 | 1995 / 73 → 3000 / 257 | 66% / 90% | 1% / 6% | 100% / 100% | 74% / 93% | 100% / 100% | 100% / 100% | 4.7 → 6.2 | 43% |
| The Face in the Ice | 40 | 3115 / 101 → 4230 / 290 | 33% / 68% | 0% / 4% | 100% / 100% | 72% / 93% | 100% / 100% | 100% / 100% | 5.7 → 6.9 | 43% |
| The Rime Scavenger | 42 | 3500 / 110 → 4625 / 300 | 24% / 57% | 0% / 3% | 100% / 100% | 72% / 94% | 100% / 100% | 100% / 100% | 6.0 → 7.2 | 43% |
| The Snuffer | 50 | 5160 / 142 → 6830 / 347 | 10% / 39% | 0% / 2% | 100% / 100% | 73% / 94% | 100% / 100% | 100% / 100% | 6.9 → 8.3 | 44% |
| The Nameless Drowned | 50 | 5160 / 143 → 6830 / 336 | 9% / 37% | 0% / 2% | 100% / 100% | 74% / 94% | 100% / 100% | 100% / 100% | 7.0 → 8.4 | 45% |

By class, the last boss of each dungeon, real gear, now (auto / by hand):

| Boss | warrior | tank | rogue | mage | spread |
|---|---|---|---|---|---|
| desecrated catacombs 10 | 55% / 81% | 65% / 89% | 69% / 88% | 68% / 89% | 14 |
| volcanic forge 10 | 62% / 86% | 65% / 91% | 65% / 87% | 62% / 88% | 3 |
| fungal grotto 10 | 67% / 88% | 73% / 93% | 66% / 85% | 54% / 84% | 19 |
| scorched mines 10 | 77% / 94% | 82% / 97% | 74% / 93% | 70% / 92% | 12 |
| frozen abyss 10 | 82% / 96% | 83% / 97% | 71% / 91% | 73% / 95% | 12 |
| clockwork citadel 10 | 80% / 96% | 82% / 98% | 71% / 91% | 73% / 95% | 11 |
| realm of light 10 | 80% / 95% | 84% / 98% | 72% / 92% | 76% / 97% | 12 |
| abyssal depths 10 | 77% / 96% | 83% / 98% | 73% / 91% | 75% / 96% | 10 |
| shadow realm 10 | 77% / 96% | 83% / 98% | 71% / 90% | 72% / 96% | 12 |
| infernal throne 10 | 73% / 95% | 80% / 97% | 68% / 87% | 68% / 94% | 12 |

What the table says:
- **At his level a boss is a fight again.** Before: 98–100% on auto. Now: 90 / 80 / 64–78% on auto, 87–99% by hand.
- **The hands are worth 15–25 points** at the end of a dungeon. Before they were worth nothing: there was nothing to add to 100%.
- **Rares are no longer enough.** A hero in rares won 66–91% in the Catacombs and the Forge; now 71% at the first boss of the Catacombs and 1–17% from its middle on. He has to buy gear, and it is within reach: an epic of his level costs 7 to 13 arena wins.
- **The best gear with every point** still wins 92–100% at the hero's level. That is its reward.

## Changes
- `backend/src/lib/game/dungeon.ts`: HP and `dmg` of the Catacombs and the Forge; the same HP in `DungeonInfo.swift`.
- Migration `20261229a_boss_curve_real_gear`: the 80 database bosses. Factors: `REAL_GEAR_FACTOR` in `backend/scripts/generate-boss-curve-real-gear-migration.ts` (floors 1, 5 and 10, a straight line between). Absolute values, idempotent; rollback is the values of `20261227c_boss_curve_talents`.
- `backend/src/lib/game/world-beasts.ts` and `WorldBeast.swift`: the six beasts.
- `balance.ts`: `DICE.MAGE_WARD` 0.3.
- `tests/helpers/talent-sim.ts`: `expectedKit`, `bossDuel` (a hero of any level and gear, auto or by hand). Guard: `backend/tests/lib/boss-curve-real-gear.test.ts`. Lab: `backend/tests/lab/boss-lab.test.ts`.
- `scripts/simulate-progression.ts`: eleven slots and the class's own weights, as the game counts them; `--kit` and `--types`.

## How the factors were found
For floors 1, 5 and 10 of every dungeon (`tests/tmp` was the workbench, not kept): HP times the ratio of the real hero's blow to the old yardstick's; then the damage factor by halving, until the mean of the four classes met the target. 1,200 fights a step.

## Left as it is, and what to know
- **The prod database changes only when the migration is applied.** Until then the Catacombs, the Forge and the beasts (code) are on the new curve and the eight later dungeons on the old one.
- **A hero dressed under his level meets a wall.** One real hero on prod at level 21 wears mostly uncommon and rare pieces: in the Forge he will lose nearly every fight until he buys gear. This is what "gear matters" means, and it is the game's first real reason to open the shop.
- The yardstick's gear is that of a player who shops sensibly and plays the arena only. A player who also clears dungeons has a little more, one who ignores the shop has less.
- A mage is still the lowest at the end of Fungal Grotto (54% against 66–73%).
- A full legendary kit at level 30–40 costs 400,000–500,000 gold; a hero gets there after level 50. With it nothing at his level is a fight (`best now`, 100%).
- The installed app shows the old HP on boss cards until its next build. The fight runs on the server's numbers.
- A run already open keeps the boss it was created with until its next floor.
- **Every boss still fights the same way**: a told attack and a second die under half his health. The twelve abilities written for bosses in `dungeon.ts` (`BOSS_ABILITIES`: Soul Drain, Lava Pool, Molten Core and others) are read by nothing: no fight uses them and the app does not show them. Giving each boss his own trick on the dice (runes on his faces, in the language the player already reads) is the next step and is not in this change.
