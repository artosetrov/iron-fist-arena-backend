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

**The stats of the items** are set so that the bonuses do not come on top of a full budget (`STAT_SHARE`). Measured 2026-12-25 on the real pipeline: stat points 50/40/10, 12 slots of catalog gear, bot runes on both sides, no talents, 1,200 duels a cell. A hero in a full set against the same class in the best catalog gear of that level:

| | Warrior | Tank | Mage | Rogue |
|---|---|---|---|---|
| Rot, L30 | 59% | 63% | 61% | 61% |
| Frost, L40 | 63% | 66% | 69% | 66% |
| Eclipse, L50 | 62% | 67% | 69% | 66% |
| Skargath's Hide, L50 | 69% | 70% | 71% | 71% |

With no bonuses the same items win 43-53%: one stray piece is about as good as a catalog legendary or a little worse, the set is what wins. Before the tuning full Frost and Eclipse sets won 69-91%.

Class against class, both in their Eclipse sets (row's win %), next to the same heroes in catalog gear:

| | vs warrior | vs tank | vs mage | vs rogue |
|---|---|---|---|---|
| warrior | 51 (50) | 47 (52) | 59 (66) | 71 (71) |
| tank | 52 (46) | 49 (49) | 63 (56) | 68 (65) |
| mage | 42 (36) | 39 (48) | 52 (50) | 57 (52) |
| rogue | 28 (29) | 30 (34) | 46 (46) | 55 (52) |

The sets keep the class picture as it was. The rogue is behind without them too: that is a class problem in top catalog gear, not a set problem.

Beasts against heroes in rare gear of the tier's level: 48-92% wins; in epic gear and up 100%. The sets are aimed at the first group.

**Hunts:** `/pvp/match/start` with `opponent_type: world_beast`, `opponent_id` = the beast's id. No rating, no arena record. A beast has 1.7 of the health and damage of the last dungeon floor at its level. Watch the real win rate and move `WORLD_BEASTS`.

**Migration:** `20261225_brood_sets` inserts the catalog rows. Generated: `cd backend && npx tsx scripts/generate-brood-migration.ts`. Run it after the backend is live. Until then a won roll finds no row and gives nothing.
