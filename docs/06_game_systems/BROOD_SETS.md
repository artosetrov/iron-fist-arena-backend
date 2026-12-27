# Brood Sets and world beasts

> 2026-12-25. Code: `backend/src/lib/game/brood-sets.ts` (items, effects), `world-beasts.ts` (who drops them), `dice.ts` (the fight), `GET /api/world/beasts`. App: `WorldBeast.swift`, the beast card in `OpenWorldView.swift`.

12 class sets in three tiers + Skargath's Hide: 81 items. A set has five armour pieces and its own weapon.

| Worn | Rot (30) | Frost (40) | Eclipse (50) | Hide |
|---|---|---|---|---|
| 2 pieces: strikes | +3% | +4% | +5% | +8% |
| 4 pieces: damage taken | -3% | -4% | -5% | -8% |
| 5 armour pieces | the set's effect | | | |
| and its weapon | the effect doubles | | | |

The weapon counts for the 2 and 4 steps, never as the fifth armour piece. A broken item does not count. The set is read at match start and lives on the match (`DiceSide.set`).

**Where sets work:** arena, bots, dungeons, Rush, world beasts. Not in friendly duels (even sides) and not in the Descent (its numbers come from the run). Skargath's Hide too: whoever won a set may fight in it anywhere (Art, 2026-12-25).

Effect strengths are in `EFFECT_POWER`, tuned on 20,000 mirror duels each (equal stats, runes on the guard dice, the AI plays both sides). Win rate of the side with the effect, five pieces / with the weapon:

| Set | Five | Weapon | | Set | Five | Weapon |
|---|---|---|---|---|---|---|
| Seven Scars | 56% | 61% | | Stopped Hour | 54% | 57% |
| Living Palisade | 55% | 59% | | Silent Snow | 54% | 58% |
| Spore Whisper | 57% | 62% | | Black Sun | 56% | 60% |
| Rotshade | 56% | 60% | | Last Wall | 55% | 59% |
| Frozen Wrath | 54% | 59% | | Forgotten Name | 53% | 57% |
| Permafrost | 54% | 58% | | Nobody | 55% | 59% |

The Eclipse 2 + 4 steps alone give 61%, Rot's 57%.

**The stats of the items** are set so that the bonuses do not come on top of a full budget (`STAT_SHARE`). Measured 2026-12-25 on the real pipeline: stat points 50/40/10, 12 slots of catalog gear, 40 bot rune draws a side, no talents, 1,000 duels a cell. A hero in a full set against the same class in the best catalog gear of that level (with the gear and ceilings of `ROGUE_BALANCE_2026-12-25.md`; a two-handed weapon takes the relic slot; weapon traits and slot effects on, `GEAR_EFFECTS.md`):

| | Warrior | Tank | Mage | Rogue |
|---|---|---|---|---|
| Rot, L30 | 56% | 61% | 57% | 63% |
| Frost, L40 | 63% | 62% | 67% | 61% |
| Eclipse, L50 | 63% | 66% | 71% | 64% |

One stray piece is about as good as a catalog legendary or a little worse, the set is what wins. Before the tuning full Frost and Eclipse sets won 69-91%.

Class against class, both in their sets (row's win %):

| | vs warrior | vs tank | vs mage | vs rogue |
|---|---|---|---|---|
| warrior, L30 / 40 / 50 | – | 54 / 55 / 51 | 40 / 41 / 44 | 50 / 46 / 47 |
| tank | 46 / 45 / 49 | – | 37 / 47 / 48 | 43 / 44 / 46 |
| mage | 60 / 59 / 56 | 63 / 53 / 52 | – | 50 / 44 / 53 |
| rogue | 50 / 54 / 53 | 57 / 56 / 54 | 50 / 56 / 47 | – |


Beasts against heroes in rare gear of the tier's level: 48-92% wins; in epic gear and up 100%. The sets are aimed at the first group.

**In the app** (2026-12-27): `GET /api/sets?character_id=` (`set-book.ts`, `backend/tests/lib/set-book.test.ts`) gives the hero's class its three sets and the Hide: pieces (owned or not), bonuses, who drops them. Shown on the item card, on the set's page and shelves (`Views/Sets`), under the hero's bag. Six older sets in `item-sets.ts` (Shadow Assassin, Iron Bastion, Arcane Scholar, Berserker, Fortune Seeker, Wanderer's Charm) have no items in the catalog and are not shown.

**Hunts:** `/pvp/match/start` with `opponent_type: world_beast`, `opponent_id` = the beast's id. No rating, no arena record. A beast is about as hard as the last dungeon floor at its level (`BOSS_CURVE_TALENTS_2026-12-27.md`). Watch the real win rate and move `WORLD_BEASTS`.

**Migration:** `20261225_brood_sets` inserts the catalog rows. Generated: `cd backend && npx tsx scripts/generate-brood-migration.ts`. Run it after the backend is live. Until then a won roll finds no row and gives nothing.
