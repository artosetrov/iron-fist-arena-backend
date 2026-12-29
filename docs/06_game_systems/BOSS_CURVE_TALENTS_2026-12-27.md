# Dungeon bosses and beasts for a hero with talents — 2026-12-27

> Later the same day: Sanctified, Retribution and a rogue's Ward, `WARRIOR_ROGUE_VS_BOSSES_2026-12-27.md`.

`DUNGEON_BOSS_CURVE_2026-12-25.md` set the curve on heroes without talents. A hero who had spent his points won 95–100% of the fights, final bosses included.

> Until 2026-12-28 the live fight left the worn gear's STR, AGI and INT out of the hero's damage, and these bosses were far harder in the game than in the tables: `COMBAT.md`, *Which attributes a hero fights with*.

## The rule now
The yardstick is a hero of the boss's level, in the gear expected there, who spent **half** his skill points, on auto play (no Focus spent): about 90% on floor 1, 80% on floor 5, 65% on floor 10 up to L34 and 75% after it (at 65% the rogue and the mage would fall under half). World beasts: 65–80%. All the points are an edge, 90–96% at the end of a dungeon; none at all is close to a wall there.

Training Camp is untouched.

## Now
Win %, 600 fights a cell and path, mean of the three talent paths. Classes: warrior / tank / rogue / mage.

| Boss | Level | HP / damage | No talents | Half the points | by class | All the points |
|---|---|---|---|---|---|---|
| Desecrated Catacombs 1 | 10 | 630 / 53 | 74% | 87% | 88 / 92 / 81 / 88 | 92% |
| Desecrated Catacombs 5 | 14 | 805 / 59 | 56% | 78% | 78 / 81 / 72 / 80 | 90% |
| Desecrated Catacombs 10 | 20 | 1335 / 61 | 29% | 64% | 71 / 56 / 52 / 75 | 90% |
| Volcanic Forge 1 | 20 | 800 / 66 | 72% | 89% | 90 / 90 / 83 / 94 | 97% |
| Volcanic Forge 5 | 24 | 1235 / 62 | 40% | 78% | 78 / 74 / 74 / 85 | 96% |
| Volcanic Forge 10 | 30 | 1775 / 65 | 19% | 64% | 72 / 57 / 58 / 71 | 95% |
| Fungal Grotto 1 | 30 | 1640 / 71 | 54% | 89% | 93 / 90 / 84 / 89 | 99% |
| Fungal Grotto 5 | 32 | 1905 / 78 | 30% | 78% | 86 / 81 / 71 / 73 | 97% |
| Fungal Grotto 10 | 34 | 2220 / 85 | 15% | 64% | 79 / 68 / 52 / 58 | 94% |
| Scorched Mines 1 | 35 | 2270 / 87 | 46% | 90% | 96 / 95 / 82 / 86 | 99% |
| Scorched Mines 5 | 37 | 2840 / 101 | 25% | 82% | 93 / 89 / 72 / 75 | 98% |
| Scorched Mines 10 | 39 | 3125 / 108 | 12% | 75% | 91 / 82 / 64 / 64 | 96% |
| Frozen Abyss 1 | 40 | 3015 / 102 | 29% | 89% | 97 / 96 / 81 / 82 | 98% |
| Frozen Abyss 5 | 42 | 3445 / 119 | 13% | 81% | 94 / 87 / 68 / 75 | 98% |
| Frozen Abyss 10 | 44 | 3750 / 127 | 6% | 74% | 94 / 78 / 57 / 67 | 95% |
| Realm of Light 1 | 45 | 3445 / 116 | 22% | 89% | 98 / 95 / 78 / 84 | 99% |
| Realm of Light 5 | 47 | 4070 / 136 | 9% | 83% | 96 / 89 / 70 / 77 | 98% |
| Realm of Light 10 | 49 | 4600 / 151 | 4% | 77% | 94 / 84 / 63 / 67 | 96% |
| Shadow Realm 1 | 50 | 4475 / 141 | 17% | 93% | 99 / 97 / 87 / 89 | 99% |
| Shadow Realm 5 | 50 | 4970 / 160 | 5% | 82% | 96 / 91 / 70 / 72 | 97% |
| Shadow Realm 10 | 50 | 5075 / 162 | 3% | 76% | 95 / 83 / 60 / 64 | 96% |

Method: `bossWins` in `backend/tests/helpers/talent-sim.ts`. Guard: `backend/tests/lib/boss-curve-talents.test.ts`.

## Changes
- `dungeon.ts`: HP and `dmg` of the Catacombs and the Forge, the same HP in `DungeonInfo.swift`.
- Migration `20261227c_boss_curve_talents`: the 80 database bosses, HP ×1.6–2.4 and damage ×1.4–1.9. Factors in `backend/scripts/generate-boss-curve-talents-migration.ts`. Level, defense and speed stay.
- `world-beasts.ts` and `WorldBeast.swift`: HP ×1.6–3.0, damage ×1.4–2.2.
- HP grew faster than damage, so a fight is longer, not more random.

## Left as it is
- A warrior is ahead at the end of the late dungeons (91–95% against 57–67% for the rogue and the mage with half the points): he heals from his strikes and a longer fight gives him more of it.
- Focus spent well, the Focus potion and full epics all make it easier than the table.
- The installed app shows the old HP of the Catacombs, the Forge and the beasts before a fight until its next update. The fight itself runs on the server's numbers.
- A run already open keeps the boss it was created with until its next floor.
