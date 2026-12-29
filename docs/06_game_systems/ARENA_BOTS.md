# Arena bots

150 made fighters stand in the arena, three a level from 1 to 50 (`users.auth_provider = 'bot'`). A player meets them all the time: living rivals of his level are few.

## The rule (2026-12-28)
A bot is a hero of his level by the rules a player has: things from the catalog he could wear, stat points (3 a level), talents (1 point a level) and the runes those talents grant. Health, armor and gear score are counted from that, never set by hand.

- **Slots as `/inventory/equip` has them:** one off hand (a relic or an accessory), one amulet or necklace, nothing beside a two-handed weapon. 11 things at most.
- **Three rivals a level:** an easy one, an even one and a hard one, in the order of their rating. Against a typical player they lose 75 / 63 / 51% from level 12 on, 81 / 75 / 69% at level 5, a slope between.
- **Newcomers:** 85% at levels 1-2, 80% at 3-4. The bots of levels 1-2 (and three of 3-4) are weaker than a fresh hero on purpose: he comes in two rags.
- **From level 5** most have spent 50-100% of their points; the few in very good gear have spent less.

The first three fights of an account are against other bots, made on the spot from the player's own stats (`npc-bots.ts`).

## How it is measured
`backend/tests/helpers/arena-bots.ts`, the server's dice engine. A typical player: every class, three talent paths, all points spent, gear of the rarity expected at the level (fits the two grown heroes of production: gear score 153 at L13, 278 at L21). Half the fights on the app's AUTO, half with Focus spent well. AUTO wins about 8 points less.

| Real hero of production | Easy | Even | Hard | Before |
|---|---|---|---|---|
| Bloodtooth, L13, AUTO / by hand | 88 / 91 | 71 / 76 | 64 / 70 | 100 |
| Degon, L21, AUTO / by hand | 40 / 62 | 35 / 54 | 32 / 46 | 100 |

Damage counts the worn gear (`COMBAT.md`, *Which attributes a hero fights with*). Without that rule the plan has to be written again.

## Files
| | |
|---|---|
| `scripts/arena_bots/plan.json` | the plan: gear, stats, talents, runes, the numbers from them, `win` |
| `scripts/arena_bots/sql.py` | `apply`, `rollback`, `check`, `digest`. One transaction, touches bots only, aborts unless the result is the plan |
| `scripts/arena_bots/backup.json` | the bots as they stood in production on 2026-12-28 at 21:36 ET |
| `backend/tests/lib/arena-bots-plan.test.ts` | the rules above as tests |

New plan after a balance change: `cd backend && ARENA_BOTS_WRITE=ratings.json npx vitest run tests/lib/arena-bots-plan.test.ts` (`ratings.json`: `{"<was>": rating}`), four minutes. Then `sql.py apply` in production, a step of its own.

## The chance on the card
`arena-odds.ts`: how many blows each side needs to finish the other. Sent with every rival (`GET /pvp/opponents`) and with a profile opened by a hero (`?versus=`). Within 4-10 points of the engine on average; the app's old formula was 10-45 off. Runes, traits and sets are not in it.
