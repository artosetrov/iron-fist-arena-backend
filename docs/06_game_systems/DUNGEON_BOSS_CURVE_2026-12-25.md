# Dungeon boss curve — 2026-12-25

> Superseded for HP and damage by `BOSS_CURVE_TALENTS_2026-12-27.md`: the numbers here are for a hero without talents.

## What was wrong
Measured on the dice engine after weapon traits and gear effects. The effects themselves moved boss fights by 11 points at most, in the Catacombs and the Forge. The curve was broken before them:

| A hero in rare gear beats | Before | Now |
|---|---|---|
| Lich King Verath, L20 | 40% | 54% |
| Molten Shaman, L24 | 50% | 74% |
| Pyrox, L30, end of the Forge | **6%** | 55% |
| Fungal Grotto, L30, first boss | **100%** | 90% |
| Shadow Realm, L50, last boss | 98% | 18% (73% in half epics) |

From L30 to the end of the game a hero in *uncommon* gear won 86-96%. The last rebalance (20261220) was set by a hero in starter gear, so gear made every later boss a formality.

## The rule now
A hero in the gear expected at his level wins about 90% on floor 1, 75-85% on floor 5, 55-75% on floor 10. Expected: rares up to L34, then epics in a growing part of the 12 slots: 17% at L35, 25% at L40, 34% at L45, 50% at L50.

## Now
Win %, 4 classes, 300 fights a cell, auto play, no talents, no Focus potion.

| Boss | Level | HP / damage | Uncommon | Rare | Expected | warrior / tank / mage / rogue | Epic |
|---|---|---|---|---|---|---|---|
| Desecrated Catacombs 1 | 10 | 350 / 35 | 66% | 97% | 97% | 97 / 99 / 94 / 98 | 100% |
| Desecrated Catacombs 5 | 14 | 554 / 45 | 26% | 82% | 82% | 86 / 87 / 71 / 84 | 100% |
| Desecrated Catacombs 10 | 20 | 1050 / 52 | 4% | 54% | 54% | 62 / 50 / 54 / 49 | 99% |
| Volcanic Forge 1 | 20 | 583 / 53 | 35% | 87% | 87% | 88 / 90 / 87 / 84 | 100% |
| Volcanic Forge 5 | 24 | 875 / 49 | 17% | 74% | 74% | 73 / 77 / 73 / 72 | 100% |
| Volcanic Forge 10 | 30 | 1250 / 51 | 7% | 55% | 55% | 58 / 52 / 58 / 51 | 100% |
| Fungal Grotto 1 | 30 | 995 / 50 | 51% | 90% | 90% | 91 / 93 / 88 / 90 | 100% |
| Fungal Grotto 5 | 32 | 1230 / 57 | 27% | 78% | 78% | 84 / 82 / 73 / 73 | 100% |
| Fungal Grotto 10 | 34 | 1345 / 60 | 19% | 68% | 68% | 69 / 72 / 64 / 66 | 100% |
| Scorched Mines 1 | 35 | 1200 / 56 | 42% | 85% | 93% | 97 / 97 / 79 / 97 | 100% |
| Scorched Mines 5 | 37 | 1480 / 64 | 20% | 68% | 85% | 93 / 94 / 60 / 91 | 100% |
| Scorched Mines 10 | 39 | 1645 / 69 | 11% | 55% | 76% | 85 / 87 / 47 / 85 | 100% |
| Frozen Abyss 1 | 40 | 1470 / 62 | 32% | 77% | 94% | 97 / 98 / 82 / 99 | 100% |
| Frozen Abyss 5 | 42 | 1795 / 75 | 11% | 53% | 83% | 90 / 91 / 59 / 93 | 100% |
| Frozen Abyss 10 | 44 | 2005 / 82 | 5% | 35% | 71% | 78 / 80 / 41 / 84 | 99% |
| Realm Of Light 1 | 45 | 1680 / 70 | 25% | 70% | 95% | 96 / 97 / 88 / 99 | 100% |
| Realm Of Light 5 | 47 | 2035 / 84 | 8% | 43% | 84% | 87 / 90 / 67 / 90 | 99% |
| Realm Of Light 10 | 49 | 2300 / 93 | 3% | 26% | 69% | 73 / 79 / 44 / 79 | 96% |
| Shadow Realm 1 | 50 | 1865 / 76 | 22% | 64% | 96% | 98 / 98 / 91 / 98 | 100% |
| Shadow Realm 5 | 50 | 2260 / 92 | 5% | 35% | 85% | 88 / 92 / 70 / 89 | 98% |
| Shadow Realm 10 | 50 | 2500 / 99 | 2% | 18% | 73% | 82 / 80 / 52 / 79 | 95% |

Fights last 3-5.5 rounds, none reach the 15-round limit.

## Changes
- `dungeon.ts`: a `dmg` factor per boss, 0.97-0.86 on Catacombs floors 7-10 and 0.88-0.60 in the Forge; HP of Magma Titan 1342 → 1200 and Pyrox 1750 → 1250, the same in `DungeonInfo.swift`. Training Camp keeps its damage and HP.
- `BOSS_MAGIC_RESIST_FACTOR` 0.3 now covers the three dungeons kept in code: they resisted magic almost like armor and a mage was the weakest there.
- Migration `20261225f_boss_curve`: HP and damage of the 80 database bosses x1.8-2.6, three closed dungeons included. Level, defense and speed stay. Factors and the values before: `backend/scripts/data/boss-curve-2026-12-25.json`; regenerate with `npx tsx scripts/generate-boss-curve-migration.ts`.

## Left as it is
- A mage was 20-40 points behind the others from L35 on: fixed by the Arcane Ward, `MAGE_WARD_2026-12-25.md`.
- Full epics still win 95-100% everywhere. The step from rare to epic is that large because the best rare armour is L20.
- Hard difficulty exists on the server, the app only starts normal.
- A run already open keeps the boss it was created with until its next floor.
