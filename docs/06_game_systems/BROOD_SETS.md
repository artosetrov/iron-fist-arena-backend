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

**Where sets work:** arena, bots, dungeons, Rush, world beasts. Not in friendly duels (even sides) and not in the Descent (its numbers come from the run). Skargath's Hide works only against dungeon bosses and world beasts.

Effect strengths are in `EFFECT_POWER`, tuned on 20,000 mirror duels each (equal stats, runes on the guard dice, the AI plays both sides). Win rate of the side with the effect, five pieces / with the weapon:

| Set | Five | Weapon | | Set | Five | Weapon |
|---|---|---|---|---|---|---|
| Seven Scars | 56% | 61% | | Stopped Hour | 54% | 57% |
| Living Palisade | 55% | 59% | | Silent Snow | 54% | 58% |
| Spore Whisper | 57% | 62% | | Black Sun | 56% | 60% |
| Rotshade | 56% | 60% | | Last Wall | 55% | 59% |
| Frozen Wrath | 54% | 59% | | Forgotten Name | 53% | 57% |
| Permafrost | 54% | 58% | | Nobody | 55% | 59% |

The Eclipse 2 + 4 steps alone give 61%, Rot's 57%. These are equal-stat numbers: the stats of the items come on top.

**Hunts:** `/pvp/match/start` with `opponent_type: world_beast`, `opponent_id` = the beast's id. No rating, no arena record. A beast has 1.7 of the health and damage of the last dungeon floor at its level: a naked hero of that level wins roughly one hunt in five or fewer, a geared one still wins most. Watch the real win rate and move `WORLD_BEASTS`.

**Migration:** `20261225_brood_sets` inserts the catalog rows. Generated: `cd backend && npx tsx scripts/generate-brood-migration.ts`. Run it after the backend is live. Until then a won roll finds no row and gives nothing.
