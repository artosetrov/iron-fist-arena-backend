# Warrior and rogue against late dungeon bosses — 2026-12-27

With half his skill points a warrior won 91–95% against the last boss of the four
late dungeons; a rogue won 56–65%, a mage 59–67%. Three numbers changed.

| What | Was | Now | Where it acts |
|---|---|---|---|
| Sanctified (Crusader), life steal per rank | 10 | 5 | everywhere |
| Retribution (Crusader), damage reduction per rank | 3 | 5 | everywhere |
| `dice.rogue_ward`, share of full health | none | 0.15 | monsters only |

The rogue's Ward is the mage's (`MAGE_WARD_2026-12-25.md`) at a smaller share:
dungeon bosses, world beasts and the rush; never the arena, friendly duels or the
Descent. The server owns it (`monsterWard` in `dice.ts`), the app already draws a
Ward for any class, and 0 in the admin turns it off.

## Last boss of a dungeon, half the points, auto play (win %, 600 fights a build)

| Dungeon | Level | Warrior | Guardian | Assassin | Warlock | Gap before | Gap now |
|---|---|---|---|---|---|---|---|
| Catacombs | 20 | 68 | 56 | 64 | 75 | 23 | 19 |
| Forge | 30 | 68 | 57 | 69 | 71 | 15 | 14 |
| Grotto | 34 | 75 | 68 | 66 | 58 | 26 | 17 |
| Mines | 39 | 81 | 82 | 75 | 64 | 26 | 18 |
| Abyss | 44 | 85 | 78 | 70 | 67 | 37 | 18 |
| Light | 49 | 86 | 84 | 75 | 67 | 31 | 19 |
| Shadow | 50 | 85 | 83 | 72 | 64 | 36 | 21 |

"Before" is the build of `BOSS_CURVE_TALENTS_2026-12-27.md`. With all the points
every class wins 90–100% there, as before: the bosses themselves did not change.

## Arena

Class averages with talents: warrior 50.7, guardian 50.1, assassin 50.0, warlock
50.5 (the test allows 45–55). Lighter healing alone put the warrior at 48.4;
Retribution gives that back.

## Left as is

- The warrior and the guardian still lead by 11–21 points late in the game.
- A ward of 0.20 made the rogue the best class on the early floors.

## Rollout

Migration `20261227d_warrior_sustain` (two rows), **before** the deploy: the deploy
opens the cache `passives:tree:v9`. Checks: `talent-balance.test.ts`,
`boss-curve-talents.test.ts`, `mage-ward.test.ts`.
