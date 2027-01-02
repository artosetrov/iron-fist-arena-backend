# API Reference (Source of Truth)
*Derived from backend routes. Updated: 2026-04-19*

## Auth (`/api/auth/*`)

| Method | Path | Auth | Purpose |
|--------|------|------|---------|
| POST | /auth/login | No | Email/password login |
| POST | /auth/register | No | Create account |
| POST | /auth/google | No | Google OAuth |
| POST | /auth/apple | No | Apple OAuth |
| POST | /auth/guest | No | Guest account |
| POST | /auth/guest-login | No | Resume guest |
| POST | /auth/upgrade-guest | Yes | Convert guest to real |
| POST | /auth/upgrade-guest-oauth | Yes | Bind a guest to his Apple or Google account and move what is his there. 409 `ACCOUNT_HAS_HERO` with the hero's name; 409 when the account has taken in a guest today already. The first guest brings his whole purse, a later one leaves behind what both were paid once (`lib/game/account-transfer.ts`) |
| POST | /auth/link-account | Yes | Legacy local profile-link sync compatibility route. 400 for a guest who has bound nothing |
| POST | /auth/forgot-password | No | Password reset email (redirects to `/reset-password`) |
| POST | /auth/sync-user | Yes | Sync user data |
| GET  | /me | Yes | Current account snapshot + missing-local-row bootstrap recovery |

## Characters (`/api/characters/*`)

| Method | Path | Auth | Purpose |
|--------|------|------|---------|
| POST | /characters | Yes | Create character. 400 with five alive; 429 `HEROES_TODAY` after ten made in a UTC day (ECONOMY_RULES R6.7) |
| GET | /characters/[id] | Yes | Get character |
| PUT | /characters/[id] | Yes | Update character |
| POST | /characters/check-name | Yes | Check name availability |
| GET | /characters/creation-options | No | The stat tables creation applies (`baseStat`, `origins`, `classes`) and `preview`: origin → class or `none` → `{ maxHp, armor, magicResist, strike }` at level 1 before gear, counted by the game's own formulas (`creation-preview.ts`; `strike` is null with no class). The app shows them on the back of the Forge card and keeps no formula of its own |
| PUT | /characters/[id]/appearance | Yes | Update appearance |
| PUT | /characters/[id]/origin | Yes | Change origin |
| PUT | /characters/[id]/profile | Yes | Update profile |
| PUT | /characters/[id]/stance | Yes | Set combat stance |
| POST | /characters/[id]/allocate-stats | Yes | Allocate stat points |
| POST | /characters/[id]/respec-stats | Yes | Reset stats (costs gems) |
| GET | /characters/[id]/set-bonuses | Yes | Active set bonuses for equipped items |
| GET | /characters/[id]/stance | Yes | Get current combat stance |

## PvP (`/api/pvp/*`)

| Method | Path | Auth | Purpose |
|--------|------|------|---------|
| POST | /pvp/find-match | Yes | Search opponents |
| POST | /pvp/prepare | Yes | Old fights: battle ticket (see *Old fights*) |
| POST | /pvp/resolve | Yes | Old fights: finalize the ticket's battle |
| POST | /pvp/fight | Yes | Closed: 410 `GONE` |
| GET | /pvp/opponents | Yes | Five rivals for the arena, drawn from the 15 nearest by level; whoever can still move the rating today comes first (COMBAT.md, *Rated Fights a Day with One Rival*) |
| POST | /pvp/revenge/[id] | Yes | Old fights: revenge battle. The app opens a revenge with `/pvp/match/start { revenge_id }` |
| GET | /pvp/history | Yes | Arena match history; `include_bots=1` adds the starter bots (`npc_…`) |
| POST | /pvp/match/start | Yes | Interactive Combat v1 — create live match + return initial snapshot |
| POST | /pvp/strike | Yes | Interactive Combat v1 — resolve ONE round (player + opponent turn) |
| POST | /pvp/match/complete | Yes | Interactive Combat v1 — finalize match, award rewards, return summary |
| POST | /pvp/match/forfeit | Yes | Leave an arena duel: settled as a loss now (rating down, no rewards) |
| POST | /pvp/live/presence | Yes | Live duels: "I am in the game"; who calls me now, and what became of a challenge I wait on |
| POST | /pvp/live/join | Yes | Live duels: sit down at a table that keeps my chair |
| POST | /pvp/live/decline | Yes | Live duels: not now; the caller fights my shadow at once |
| POST | /pvp/live/solo | Yes | Live duels: the owner stops waiting; the shadow takes the chair |
| GET | /pvp/live/state?match_id= | Yes | Live duels: the table from my seat (shape of `/pvp/match/start`) |
| POST | /pvp/live/act | Yes | Live duels: the round's one die change, hidden until the clash |
| POST | /pvp/live/lock | Yes | Live duels: FIGHT; the round is fought when both have said it |
| GET | /pvp/live/round?match_id=&round= | Yes | Live duels: what became of a round |
| POST | /pvp/live/leave | Yes | Live duels: the far seat gets up; its shadow fights on |
| POST | /pvp/live/ready | Yes | Live duels: Ready, in the hall; the fight begins when both have said it |
| POST | /pvp/live/result | Yes | Live duels: how it ended, from my seat |

### Interactive Combat v1 (feature-flagged: `INTERACTIVE_COMBAT_V1=true`)

Interactive Combat splits a single PvP match into round-by-round exchanges. The server is authoritative for all HP state; the client only sends its own zone/active choices per round. If the feature flag is off, `/pvp/match/*` and `/pvp/strike` return 404, and only then: the app takes a 404 from `/pvp/match/start` or `/pvp/match/complete` for "no dice combat here" and uses the old fights till it is restarted. Whatever is missing (a hero, a run, a revenge entry) is a 409.

#### Old fights

The battles that the server fought in one request (`/pvp/prepare` + `/pvp/resolve`, `/pvp/revenge/[id]`, `/dungeons/fight`, `/dungeons/run/[id]/fight`, `accept` in `/social/challenges`) stand in for dice combat while its flag is off. While it is on they answer `410 OLD_FIGHT` (`lib/game/old-fights.ts`).

#### `POST /pvp/match/start`

- `rematch_of` (2026-12-28): the id of the match just lost by a hair to this same arena rival. Opens today's free rematch (`lib/game/free-rematch.ts`, ECONOMY_RULES R6.3); 409 `REMATCH_UNAVAILABLE` when there is none, never a charge. `/pvp/match/complete` says whether it is there in `result.free_rematch`.

Creates a new live match row (`pvp_matches` with `status = in_progress`) and returns the starting snapshot. Called after `/pvp/prepare` ticketing.

- **Body**: `{ opponent_id: string, ticket_id: string }`
- **Response**: `{ match_id, attacker_hp, defender_hp, max_rounds, actives: InteractiveActiveSlotSnapshot[], opponent_actives: InteractiveActiveSlotSnapshot[] }`
- **Revenge and challenges (2026-12-20)**: optional `revenge_id` or `challenge_id` (player opponents only; not both) open an arena revenge or accept a guild-hall challenge as a dice duel. Revenge: the entry must be the caller's, open and against `opponent_id`; it is spent in the start transaction, costs stamina and never a free fight. Challenge: the caller must be the challenged player and `opponent_id` the challenger; it is accepted here (free for the accepter), closed by `/pvp/match/complete` (or by a forfeit). Errors: the entry checks (`409 / 403 / 400`, an expired challenge `410`), `409 Revenge is no longer available` / `409 Challenge is no longer pending` when the entry went in a race. The response carries `match_kind: ranked | revenge | challenge` (null for non-player opponents). Rules: `backend/src/lib/game/pvp-match-kind.ts`.
- **A challenge pays** both sides for the first ten of each one's UTC day, sent and accepted together (`CHALLENGES_PAID_PER_DAY`); past that a side fights for the record.
- **A place's fight (2026-12-26)**: optional `deed_session_id`, a go opened by `/world/deeds/start` at a place that is a fight (see *Open World*). The go must be the caller's, open, not fought yet, and `opponent_id` the hero it named: `409 / 400`, `409 He did not wait` when it went in a race. No stamina, no free fight and no HP gate: the go has paid. `match_kind: deed`; `/pvp/match/complete` answers with `source: "deed"`, `rating_change: 0` and the place's pay as `gold_reward` / `xp_reward`. Rules: `backend/src/lib/game/deed-duel.ts`.
- **`attacker.hero_hall` / `defender.hero_hall`** (2026-12-24): the hall behind the fighter in the duel. Each one's worn hall, null = his class's room (bots and bosses too); it also picks his side of the duel screen and his dice nests (2026-12-27).
- **Halls won** (2026-12-27): `/pvp/match/complete` and `/dungeon-rush/v2/act` answer `halls_won: [{key, name}]` with the halls this fight opened (a cleared dungeon's own, the feats of `hero-halls.ts`). `GET /characters/:id/hall` lists every hall with `source.kind` `level | shop | iap | dungeon | feat`; `iap` carries `productId`, `dungeon` and `feat` carry `how`. PATCH with a hall that is neither owned nor sold for gold or gems: `403 HALL_NOT_OWNED`.
- **The chance** (2026-12-28): every hero of `/pvp/opponents` carries `odds: { win, attack, yourAttack }`, counted from both fighters whole (`arena-odds.ts`); `/characters/:id/profile?versus=<my hero>` adds the same, and `yours` / `his`: all eight attributes with gear, talents and prestige. Left out when a hero could not be read.
- **A monster above the hero** (2026-12-29): against a dungeon boss or a world beast whose level is above the hero's, his blows land weaker and the monster's harder by the same share: 5% for every level past the first, 50% at most; a monster of level 10 or less (the Training Camp) is fought as before (`lib/game/level-gap.ts`, `LEVEL_GAP`, live as `level_gap.*`). The dice state already carries it; the response adds `level_gap: { levels, hero_blow, boss_blow, even_level } | null`, the blows in percent (`{ levels: 7, hero_blow: -30, boss_blow: 30, even_level: 19 }`), null for every other fight; `even_level` is the hero level at which the gap costs nothing, sent because the numbers are live. `/dungeons/list` (`doors`) and `/world/beasts` say the same before the fight. The app shows it on a plate on the dungeon's card, before a living dungeon's boss and on the defeat card (`LevelGapPlate`).
- **Courage** (2026-12-29, shut behind the `courage` flag): a hero who opens a ranked duel or a revenge against a stronger one takes half of his lead off (`lib/game/courage.ts`, `COURAGE`, live as `courage.*`). The dice state already carries it. `/pvp/match/start` and every later `dice` view say `courage: { hero_blow, foe_blow } | null` in percent (`{ hero_blow: 28, foe_blow: -22 }`); `odds.courage` of `/pvp/opponents` and of a profile says it before the fight, and `odds.win` counts it; `/pvp/history` adds `courage: { hero_blow, foe_blow, mine } | null` for both fighters, `mine` = this hero was the one who called.
- **Bot or player** (2026-12-28): `isBot` comes with every hero of `/pvp/opponents`, `/leaderboard`, `/leaderboard/search` and `/characters/:id/profile`, and `defender.is_bot` with `/pvp/match/start` (null for monsters and the outline). True when the account's provider is `bot` or the rival is a generated `npc_` one (`lib/game/arena-bots.ts`). Beside it goes `isOnline` (`is_online` in `/pvp/match/start`): true when the living player asked the server for something of his hero's within 15 minutes (`ONLINE_MS`), null for bots and monsters. The hub, the arena's list and the start of any fight stamp `lastActiveAt` (`markActive`). The app draws `RivalEye`: drowned for a bot, open for a player who is here, shut for one who is away, none for null. `/pvp/history` sends `opponent.isBot`, `/pvp/match/complete` `enemy.is_bot`, the battle letter `opponentIsBot`. Nobody can write to such a hero, ask him to be an ally or challenge him: `/social/messages` (`send`, `send_quick`), `/social/friends` (`request`) and `/social/challenges` (`send`, before the stamina is taken) answer 403, and the app shows no buttons for it.
- **`attacker.worn` / `defender.worn`** (2026-12-29, `lib/game/worn-look.ts`): `{ weapon, head, chest, legs }`, each `{ name, rarity, image_key, image_url }` or null when nothing unbroken is worn there. With two weapons the better one; legs = leg armour, else boots. The whole field is null for bots without a hero and for monsters. `gender` (`male` / `female`, null for them too) picks the bare part drawn where nothing is worn. Pictures only.
- **Dice nests** (2026-12-28): `GET /characters/:id/nest` lists the nests on sale, the bosses' and those of the halls that are his (`rarity`, `lore`, `source.kind` `shop | boss | hall`). `PATCH { nest: key | null }` lays one down, buying it on the way if it is sold; null = his hall's. `/pvp/match/start` sends `dice_nest` for both fighters, `/pvp/match/complete` answers `nest_won` when one falls out of a dungeon boss. `/dungeons/list` sends `nests` (which boss leaves which, with the chance) for the boss's card, `/characters/:id/profile` sends `diceNestName`.
- **Focus potion** (dungeon boss fights): `dice.focus_potion: { price, used } | null`; `POST /api/pvp/dice/focus-potion` `{ match_id, round }` → `{ gold, dice }`, 409 `potion_unavailable | potion_used | focus_full | not_enough_gold`.
- **Dice combat fields**: `dice` (public match view, round 1 rolled; includes `preview` — each side's strike on the current faces — and `face_preview: { a: chip[6], d: chip[6], d2: chip[6] | null }` for the round's choice modal: the player's strike per attack face, the opponent's strike per player guard face, the enraged boss's second strike per player guard face (`preview.o2` is that strike on the current faces, `null` with one die); `null` once finished), `rune_info`, and `dice_table` — the defender's table key for the 3D dice (`tavern | warrior | rogue | mage | tank | arena | dungeon | dragon | frost | royal`, see `docs/06_game_systems/DICE_3D_THROW.md` §7).

#### `POST /pvp/strike`

Resolves ONE round: the player's attack against the opponent, then (if opponent survives) a counter-strike with server-picked zones derived from seeded RNG (Mulberry32). Both turns are persisted into `pvp_matches.interactive_choices`.

- **Body**: `{ match_id: string, attacker_zone: 'head'|'chest'|'legs', defender_zone: 'head'|'chest'|'legs', active_slot_index?: 0|1|2 }`
- **Response**:
  ```json
  {
    "match_id": "uuid",
    "strike_index": 3,
    "player_strike": { /* Turn */ },
    "opponent_strike": { /* Turn */ } | null,
    "attacker_hp": 140,
    "defender_hp": 0,
    "opp_zones": { "attack": "chest", "defend": "legs" },
    "consumable_type": null,
    "active_fired": null,
    "actives": [ /* InteractiveActiveSlotSnapshot[] */ ],
    "match_finished": true,
    "winner_id": "uuid"
  }
  ```
- **Errors**: `OUT_OF_CONSUMABLE`, `MATCH_STATE_CHANGED` (surfaced in `detail`).
- **Contract note**: `/pvp/strike` now returns `409 Player-vs-player opponent missing` if the row does not actually have a `player2Id`, instead of falling through a null-opponent path.
- **Rate limit**: IP-based via `rateLimit('pvp:strike:' + ip, ...)`.
- **Round cap**: `MAX_ROUNDS = 15` — match auto-finishes at round cap if neither player has fallen.

#### Live duels (`/pvp/live/*`)

A challenge or a friend's duel fought by both players. What it is and why: `docs/06_game_systems/LIVE_DUELS.md`. Rules: `lib/game/live-duel.ts`. Every answer is read from the caller's own seat: he is `attacker` and `dice.p`, whoever opened the duel.

- **Opening one**: `/pvp/match/start` with `live: true` beside `challenge_id` or `friend_code`. If the rival was seen in the last 15 s **and the `live_duel` feature flag is open for both players** a chair is kept and the answer carries `live`; otherwise the duel is the plain one and `live` is absent. Any other fight ignores `live`.
- **`live`** in every answer: `{ seat: "p" | "o", joined, shadow: null | "absent" | "declined" | "left", locked, rival_locked, round_ms, join_ms, over: null | "finished" | "walkout" | "expired" }`. `p` opened the duel, `o` was called to it. `shadow`: the server throws for the far seat.
- **`POST /pvp/live/presence`** `{ character_id, watch_challenge? }` → `{ calls, watch, every_ms }`. Marks the hero in the game (written at most once in 4 s). `calls[]`: `{ id, type: "table" | "challenge", kind: "friendly" | "challenge", match_id, challenge_id, from: { id, character_name, class, origin, level, avatar, pvp_rating }, ms_left }`. `table`: a duel keeps his chair, join it. `challenge`: sent in the last 45 s by somebody still in the game; accept it with `/pvp/match/start { challenge_id, live: true }`. `watch`: `{ status, match_id, rival_online }` for a challenge the caller sent, null for anybody else's. 90/min. While `live_duel` is shut for the caller: `{ calls: [], watch: null, every_ms: 60000 }`, nothing read or written; a challenge does not ring when the flag is shut for its sender.
- **`POST /pvp/live/join`** `{ match_id, hall?, says_ready? }` → the table (shape of `/pvp/match/start` plus `live`). With `worn` for both, as there. Far seat only. `409 LIVE_GONE`: the shadow has the chair.
- **`POST /pvp/live/decline`** `{ match_id }` → `{ declined: true }`. Far seat, before sitting down.
- **`POST /pvp/live/solo`** `{ match_id }` → the table. Owner only, while the chair is kept.
- **`GET /pvp/live/state?match_id=`** → the table. Without `worn`: it is asked every second while the owner waits, and he has it from `/pvp/match/start`. Also moves the clock: a chair kept too long goes to the shadow.
- **`POST /pvp/live/act`** `{ match_id, round, action }` → `{ face, dice, live }`. As `/pvp/dice/act`, but the change is the caller's alone until the clash. `409` with `dice`: refused, or the round has moved on. `error: "not_seated"`: the far seat has not joined yet (`/pvp/live/join` first; the same from `/pvp/live/lock`).
- **`POST /pvp/live/lock`** `{ match_id, round, action? }` → `{ resolved: false, round, live }` while the other one chooses, else `{ resolved: true, round, events, dice, match_finished, winner_id, resync, live }` (shape of `/pvp/dice/resolve`). The rival's change comes first among `events`, as `{ t: "act", side: "o" }`. `resync: true`: the table has gone further than this round, show `dice` and replay nothing. Repeating it for a fought round answers that round.
- **`GET /pvp/live/round?match_id=&round=`** → the same two answers. Moves the clock: a round out of time is fought for whoever asks.
- **`POST /pvp/live/leave`** `{ match_id }` → `{ left: true }`. Far seat only; the owner leaves with `/pvp/match/forfeit`.
- **`POST /pvp/live/ready`** `{ match_id }` → `{ ready: true, live }`. The hall: once the one called has sat down, both say it; when both have, `live.ready_ms` turns null and the first round's clock starts. Said twice, or once the fight is on: the same answer, nothing written. `409 LIVE_EARLY`: nobody has sat down yet. `409 LIVE_GONE` (with `live`): the caller's seat is his shadow's, or the duel is over. Whoever has not said it when the hall's 28 s are up is taken and his shadow fights in his place, the owner's too; if neither has, the table is lost as a walkout.
- **The hall is there only when both apps know it**: `hall: true` in `/pvp/match/start` (beside `live: true`) and in `/pvp/live/join`. Without it on either side the fight begins as the far seat sits down. `says_ready: true` in `/pvp/live/join`: the app gives its player the Ready button whichever way he came. Without it the sender of a **challenge** is counted as Ready when he sits down (the apps up to 1.0.7 (22) gave him no button there); the owner's word is still asked for.
- **`live`, in every answer, is read from the caller's seat**: `{ seat, joined, shadow, gone, locked, rival_locked, round_ms, join_ms, ready_ms, ready, rival_ready, over }`. `shadow`: why the **rival's** shadow fights (`absent`, `declined`, `left`, `unready`), null while he is there himself. `gone`: why the caller's **own** seat is his shadow's, null while it is his; with it set, `act`, `lock` and `ready` answer `LIVE_GONE`, and so does `/pvp/match/forfeit` for an owner. `ready_ms`: the hall's time left, null outside the hall; `round_ms` is null in it. `act` and `lock` in the hall answer `409` with `error: "not_ready"`.
- **`POST /pvp/live/result`** `{ match_id }` → `{ pending: true }` until the duel is settled and the caller's letter written, then the `CombatData` of `/pvp/match/complete` with the caller as `player`. Pays nothing: it reads.
- **Settling**: `/pvp/match/complete` as always. Called from the far seat it settles in the owner's name and answers `{ settled: true }`.
- **`/pvp/dice/act`, `/pvp/dice/resolve`, `/pvp/dice/focus-potion`** refuse a live duel: `409 LIVE_MATCH`.
- **`409 LIVE_BUSY`**: both fighters wrote at once four times over; ask again.
- **Also**: `POST /social/challenges` (send) answers `challenge.defenderOnline`; `GET /social/duel-link` answers `hero.online`. Both are false while `live_duel` is shut for either player.
- **The flag**: `live_duel` in `feature_flags`, opt-in (`lib/game/live-flag.ts`, `docs/06_game_systems/LIVE_DUELS.md` → *The flag*).

#### `POST /pvp/match/forfeit`
The player left an arena duel (pvp / bot): it is closed as a loss at once — same Elo as `/complete` (bot loss 10 %), losses and loss streak up, win streak reset, no gold or XP (`lib/game/pvp-forfeit.ts`, `forfeitMatchNow`).
- **Body**: `{ match_id }`
- **200**: `{ forfeited: true, rating_before, rating_after, rating_change }`
- **404** unknown match or not the caller's · **409** already settled, already won (call `/complete`), or not an arena duel · **429** rate limit (10/min)
- A duel abandoned without this call is still closed as a loss at the next `/pvp/match/start` once its window expires.
- Past the day's rated fights with this rival `rating_change` is 0: the loss is counted, the rating stays (`lib/game/rated-fights.ts`).
- A friendly duel and a place's fight (`match_kind: friendly | deed`) close with no rating change; a place's fight also ends its go as lost.

#### `POST /pvp/match/complete`

Finalizes an `in_progress` match. Reads `interactive_choices`, computes rewards, updates ratings (ELO), durability, quests, and returns the full summary + snapshot for the iOS `BattleSummaryView`.

- **Revenge** (`match_kind: revenge`): a win's base gold ×`REVENGE_MULTIPLIER`, revenge achievements, no new revenge entry. **Challenge** (`match_kind: challenge`, `source: challenge`): both sides paid as the old accept did (winner's gold ×1.2, no streak / first-win / event bonus, no loot, no battle-pass XP), the row stores the winner's gold and XP, the challenge closes, both get the battle mail, the challenger's quest counts their win. Ranked fights unchanged.

- **Body**: `{ match_id: string }`
- **Response** (selected fields):
  ```json
  {
    "winner_id": "uuid",
    "player_strike": { /* aggregated */ },
    "opp_strike": { /* aggregated */ } | null,
    "turns": [ /* Turn[] */ ],
    "total_turns": 7,
    "post_combat_hp": { "player": 140, "enemy": 0 },
    "rating_before": { "attacker": 1024, "defender": 998 },
    "rating_after":  { "attacker": 1041, "defender": 981 },
    "rewards": { /* gold, xp, items, etc. */ }
  }
  ```
- **Rated fights** (2026-12-28): `result.rating_rests` is true when the day's rated fights with this rival are over (3 a UTC day, `lib/game/rated-fights.ts`): `rating_change` is 0, the pay and the record are as ever.
- **Contract note**: iOS reads final HP from `post_combat_hp`, NOT from per-actor `currentHp` fields on the match snapshot (those remain `null` post-Phase 3 and are only populated during classic `/pvp/fight` flow).
- **Contract note**: `/pvp/match/complete` now returns `409 Player-vs-player opponent missing` if the match row has no `player2Id`; Interactive Combat v1 completion is now explicit about requiring a real PvP opponent.

## Combat/Training

| Method | Path | Auth | Purpose |
|--------|------|------|---------|
| POST | /combat/simulate | Yes | Training vs AI |
| GET | /combat/status | Yes | Stamina/training state |
| POST | /combat/buy-extra | Yes | Buy extra stamina |

## Dungeons

| Method | Path | Auth | Purpose |
|--------|------|------|---------|
| GET | /dungeons/list | Yes | Available dungeons. With `character_id` the trophies' `chance` in `loot_tables` is that hero's own (it grows with every lap without one). `doors` (2026-12-29): for every dungeon, the built-in three included, `{ dungeon_id, bosses: [{ floor, level, gold, xp, level_gap }] }`: what the boss pays before laps and bonuses (`lib/game/dungeon-pay.ts`) and, with `character_id`, what the hero's level weighs against him (`{ levels, hero_blow, boss_blow, even_level }`, null when he is not above the hero). `fingers`: which boss holds which bone of the hand (`finger`, `boss`, `dungeon_id`, `floor`, `beast_id`, `chance`), empty while `skargath_raid` is shut; `/pvp/match/complete` answers `bone_won: { finger, boss, bones[5] }` when one drops |
| GET | /dungeons | Yes | Dungeon metadata |
| POST | /dungeons/start | Yes | Start dungeon run (400 while a cleared dungeon sleeps; 403 `DUNGEON_LOCKED` until the dungeon before it is cleared; 404 for a name the game does not know). There is one difficulty. Each dungeon keeps a run of its own: one open elsewhere never stands in the way, and the one open here is handed back for nothing (no 409 since 2026-12-29) |
| GET | /dungeons/wake | Yes | What waking a cleared dungeon costs, what a fight of the new lap costs (`fight_stamina`), and its trophies with their chance now |
| POST | /dungeons/wake | Yes | Wake it: `pay` = free, gold or gems |
| POST | /dungeons/find | Yes | Pick up the small thing hidden at a place (1…10) of a dungeon that is open to the hero |
| POST | /dungeons/fight | Yes | Old fights: combat |
| POST | /dungeons/run/[id]/fight | Yes | Old fights: floor fight |
| POST | /dungeons/abandon | Yes | Abandon run |

## Open World

| Method | Path | Auth | Purpose |
|--------|------|------|---------|
| GET | /world/beasts | Yes | The beasts hiding at the map's points, for this hero; `finger`: the bone of the hand this one holds, or null; `gold`, `xp` and `level_gap` (2026-12-29) as on a dungeon boss's door |
| GET | /sets | Yes | The Brood sets of this hero's class: pieces, bonuses, who drops them |
| GET | /stash | Yes | The shared chest: items, `chestTier` (0 = none), `maxSlots`, `chests` with prices |
| POST | /stash/buy | Yes | `{ tier }`: buy the chest, or a bigger one for the difference |
| POST | /stash/deposit | Yes | Bag to chest; codes `NO_CHEST`, `STASH_FULL` |
| POST | /stash/withdraw | Yes | Chest to bag |
| GET | /world/deeds | Yes | What each spot's own mini-game costs and pays this hero today; a place closed by level shows the pay of the level it opens at. `{ open: false, deeds: [] }` while the `world_deeds` flag is shut. The ten notches of difficulty: `notch_open` (the highest open one, 0 where a place has none), `notch_today` (a win on it opens the next), `notch_gold` (a clean win on each of the ten) |
| POST | /world/deeds/start | Yes | Open a go: `{ character_id, deed_id, notch? }`. `notch` is any open one (409 when it is not, 400 for nonsense); without it the go is paid as the first and opens nothing. Answers `notch` and `climbs` (a win opens the next). Takes the place's stamina while it still pays today; a place that has paid opens for nothing. 400 `Not enough stamina`, 403 too low a level or `DEEDS_CLOSED`. At a place that is a fight the answer also names who waits: `rival: { id, character_name, class, origin, level, avatar, max_hp }`; 409 `Nobody waits there today` when there is nobody else in the game |
| POST | /world/deeds/finish | Yes | Settle a go: `{ character_id, session_id, win, share? }`. Pays gold and XP once per place per UTC day per account. `notch_opened`: the notch this win has opened, or null; `/pvp/match/complete` says the same in `result` for a place that is a fight. Repeatable: a settled go answers with the same payout. 409 when the go ran out (30 min); 409 `DEED_DUEL` for a place that is a fight (its fight settles it) |
| GET | /world/skargath | Yes | What the lair's lock shows this hero: `{ open, level, unlocked, bones[5], wins_left, owned, throne_open }`; `{ open: false }` alone while the `skargath_raid` flag is shut |
| POST | /world/skargath/hand | Yes | `{ character_id }`: the five bones become a hand good for six wins. 409 `NO_BONES`, `HAND_WHOLE` |
| POST | /world/skargath/start | Yes | `{ character_id }`: four sit down (the hero and three shades), the fight runs to his first throw. `{ raid_id, seat, step, throws, wins_left }`. Costs nothing. 409 `NO_HAND`, `BAG_FULL` |
| POST | /world/skargath/act | Yes | `{ character_id, raid_id, step, action }`: throw, reroll, set a face, strike. `{ step, throws, hp, circle, over, wins_left?, piece?, loot? }`. The step before the current one answers again with what it brought |
| GET | /world/finds | Yes | What lies about on the open world for this account today: `{ open, finds: [{ id, taken }] }`, `<kind>-<place>` for the day's eight finds, then `stump`, `beetle`, `crow` (walkers with a coin). `{ open: false, finds: [] }` while the `world_finds` flag is shut (ECONOMY_RULES R23) |
| POST | /world/finds/take | Yes | `{ character_id, find_id }`: pays it once per account per UTC day. Answers `{ find_id, find_gold, find_gems, rumour, gold, gems }`; 404 `NOT_HERE` (not dealt today), 409 `ALREADY_TAKEN`, 403 `FINDS_CLOSED` |

Deeds: `lib/game/world-deeds.ts`, ECONOMY_RULES R20. The app reports the result, so the day's sum is the guard, not the single answer.

**The raid on Skargath** (2026-12-27): `lib/game/skargath/`, ECONOMY_RULES R22. The server throws every die, plays the shades and Skargath, and sends only the throws (0 to 59) up to the player's next choice; the app draws the same fight from them. `skargath_raid` opens the lair; `skargath_test_bones`, aimed at a tester, makes the five bones always there.

**A place that is a fight** (2026-12-26, the Crossroads, `duel: true` in the table; Art: "every fight in the game is the arena's dice fight"): `lib/game/deed-duel.ts`. `/world/deeds/start` opens the go and names the hero who waits (somebody else's, near the level); the app then opens the dice duel against him with `/pvp/match/start { opponent_type: "pvp", opponent_id: rival.id, deed_session_id }`, and `/pvp/match/complete` settles the go with what the server saw: a win pays the place's gold and XP, once a day. One go is one fight. Nothing of the arena moves (no rating, record, streak, revenge, quests, loot), the fight costs no HP and has no HP gate, the one who waited is never told (no mail, not in his history or head-to-head, no paid defense used), and walking out loses the go and nothing more. While the `world_deeds` flag is shut such a place can still be fought, for nothing.

## Dungeon Rush

| Method | Path | Auth | Purpose |
|--------|------|------|---------|
| POST | /dungeon-rush/start | Yes | Closed: 410 `GONE`. A new run is the Descent's, below; the rest of this table settles runs begun before |
| POST | /dungeon-rush/fight | Yes | Rush combat |
| POST | /dungeon-rush/resolve | Yes | Finalize |
| POST | /dungeon-rush/abandon | Yes | Exit rush |
| POST | /dungeon-rush/shop-buy | Yes | Buy during run |
| GET | /dungeon-rush/status | Yes | Run state |

### Dungeon Rush v2 — The Descent (`lib/game/descent/*`)

Runs live in `dungeon_runs` with `difficulty = rush`, `dungeon_id = 'descent'`, `state.v = 2`. The v1 routes above ignore these rows. The server owns the map, every die roll and all rewards; the client renders `view` and sends one action at a time.

| Method | Path | Auth | Purpose |
|--------|------|------|---------|
| POST | /dungeon-rush/v2/start | Yes | Start a run (30 stamina) or resume the active one → `{ resumed, view }`. `door: true` from an app that shows the door with a face: 409 `DOOR_SHUT` until its quest is done, and the first run after it is free (`stamina_cost: 0`) |
| GET | /quests/face-door?character_id= | Yes | The quest that opens the Descent → `{ quest: { stage, shards[2], purses[2], free_descent, boss } }`; stages `locked`, `offered`, `taken`, `knot_slain`, `jaw_whole`, `open` (`lib/game/face-door.ts`) |
| POST | /quests/face-door | Yes | `{ character_id, action: take \| shard \| purse \| open, place? }` → `{ quest, paid?, gold? }`; 409 `NOT_YET` before its time. The Knot is fought by `/pvp/match/start` with `opponent_type: quest_boss`, `opponent_id: the_knot` |
| GET | /quests/story?character_id= | Yes | The quest book → `{ open, story: { done[], current: { id, act, level, open, have, need } \| null, acts[], heard[] } }`. Counts first what the hero has done since; `open: false` while the `story_quests` flag is shut (`lib/game/story-quests.ts`) |
| POST | /quests/story | Yes | `{ character_id, heard: velmor \| grotmund \| herald \| season \| names }` → as GET. A talk the server cannot see otherwise; pays nothing |
| GET | /dungeon-rush/v2/state?character_id= | Yes | Active run → `{ active, view }` |
| POST | /dungeon-rush/v2/act | Yes | One action `{ character_id, run_id, seq, action, node_id?, i?, k? }` → `{ view, ended, granted, character }` |

Actions: `begin_depth`, `torch{node_id}`, `move{node_id}`, `strike`, `brace`, `potion`, `flee`, `drink`, `take_loot`, `inspect`, `open_chest`, `leave`, `choose{i}`, `continue`, `fight_now`, `camp{k: rest|sharpen|stash}`, `buy{i}`, `take_relic{k}`, `descend`, `escape`, `abandon`.

- `seq` must equal `view.seq`; a mismatch returns **409** `{ code: 'STALE', view }` with the current state.
- Hidden information never leaves the server: dark passages carry no `type`, mimics and rune traps are not in the view, closed chests show no loot.
- XP is granted at each kill. Bag gold and items are granted on stash (campfire), escape, victory, or — on death/abandon — the surviving half. Items are real catalog drops (global rarity table + pity), chosen when they drop and persisted on claim; a full inventory turns them into shards.

## Inventory

| Method | Path | Auth | Purpose |
|--------|------|------|---------|
| GET | /inventory | Yes | List all items |
| POST | /inventory/equip | Yes | Equip item |
| POST | /inventory/unequip | Yes | Remove item |
| POST | /inventory/use | Yes | Use consumable |
| POST | /inventory/sell | Yes | Sell item |
| POST | /inventory/expand | Yes | Unlock slots (409 for a hero on the grid: he buys rows) |
| POST | /inventory/bag/move | Yes | The grid: put a thing on a cell (`id`, `kind` gear / stack, `x`, `y`); 409 `NO_FIT` |
| POST | /inventory/bag/sort | Yes | The grid: pack the bag anew, free |
| POST | /inventory/bag/row | Yes | The grid: one more row for gold (`BAG.ROW_PRICES_GOLD`) |
| POST | /inventory/bag/sell-junk | Yes | The grid: sell every plain common that stands in the bag |
| POST | /inventory/bag/leave | Yes | The grid: give up a thing at the hero's feet for a shard (`inventory_id`) |

**The bag as a grid** (flag `bag_grid`, off; `docs/02_product_and_features/BAG_GRID.md`). `GET /inventory?grid=1` says the app can draw one; where the flag is open for the user the answer gains `bag` (`cols`, `rows`, `maxRows`, `nextRowPrice`, `looseMax`, `loose[]` with `id`, `repack`, `junk`), every gear row gains `bagX`, `bagY` (null: worn or at the feet) and `bagW`, `bagH`, every stack `bagX`, `bagY`. The five routes answer 403 `BAG_CLOSED` while the flag is shut and 409 `BAG_OFF` for a hero off the grid; each answers with `bag`, `gear[]` and `stacks[]` (`id`, `x`, `y`), plus what it did (`gold`, `paid`; `sold`, `soldFor`; `shard`). A drop that found no cells carries `no_room: true` in its loot row.

## Shop

| Method | Path | Auth | Purpose |
|--------|------|------|---------|
| GET | /shop/items | Yes | Item catalog. The large stamina potion also carries `day_gold_price` (what it costs this hero now) and `next_gold_price` (each one after it today); its `gold_price` stays the day's first price for older apps |
| GET | /shop/offers | Yes | Active offers |
| POST | /shop/buy | Yes | Purchase an item that is for sale; potions go through `/shop/buy-consumable` |
| POST | /shop/buy-gems | Yes | Buy gems (IAP) |
| POST | /shop/buy-gold | Yes | Exchange gems for gold |
| POST | /shop/buy-consumable | Yes | Buy potion. `expected_cost` = the total the app showed; 409 `PRICE_CHANGED` and nothing taken if the server's is another. Without it the flat price is charged |
| POST | /shop/upgrade | Yes | Upgrade equipment one level. 409 when the item has another level by now, 404 when it is no longer his |
| POST | /shop/upgrade/move | Yes | `{character_id, from_inventory_id, to_inventory_id, expected_cost?}`: the two pieces swap upgrade levels for gold. 400 different slot / nothing to move / no gold, 409 when the price is not the one shown |
| POST | /pvp/dice/skip | Yes | `{match_id, expected_gems?}`: the rest of the fight thrown at once with AUTO, for `dice.rules.skip_gems` gems. 400 not sold here / no gems, 409 live duel, moved meanwhile or another price. Then `/pvp/match/complete` as always |
| POST | /shop/repair | Yes | Restore durability |

## Skills

| Method | Path | Auth | Purpose |
|--------|------|------|---------|
| GET | /skills | Yes | Skill catalog |
| GET | /skills/character | Yes | Learned skills |
| POST | /skills/learn | Yes | Unlock skill |
| POST | /skills/equip | Yes | Assign to loadout |
| POST | /skills/upgrade | Yes | Improve rank |

## Passives

| Method | Path | Auth | Purpose |
|--------|------|------|---------|
| GET | /passives/tree | Yes | Full passive tree |
| GET | /passives/character | Yes | Unlocked nodes + free weekly respec state (`free_respec_available`, `next_free_respec_at`, `respec_gem_cost`) |
| POST | /passives/unlock | Yes | Spend point |
| POST | /passives/respec | Yes | Reset tree |
| POST | /passives/connections | Admin | Manage connections |

## Battle Pass

| Method | Path | Auth | Purpose |
|--------|------|------|---------|
| GET | /battle-pass | Yes | Season info, `season_ends_at` (ISO; the app shows the days left, since the premium row is sold until then) |
| POST | /battle-pass/claim/[level] | Yes | Claim reward |
| POST | /battle-pass/buy-premium | Yes | Upgrade to premium |

## Gold Mine

| Method | Path | Auth | Purpose |
|--------|------|------|---------|
| POST | /minigames/gold-mine/start | Yes | Begin mining |
| GET | /minigames/gold-mine/status | Yes | Slot status |
| POST | /minigames/gold-mine/collect | Yes | Claim finished |
| POST | /minigames/gold-mine/collect-all | Yes | Collect all ready slots |
| POST | /minigames/gold-mine/buy-slot | Yes | Add slot |
| POST | /minigames/gold-mine/boost | Yes | Speed up |
| POST | /minigames/gold-mine/minigame-bonus | Yes | Finalize aggregate bonus minigame |
| POST | /minigames/gold-mine/ride/start | Yes | Open the Runaway Cart for a cart (once per cart, 3 per account a day; reopening keeps the tunnel; 409 when the day is used up) |
| POST | /minigames/gold-mine/ride/finish | Yes | Settle a ride: gold, gem, secret chest. Repeatable: a paid ride answers with the same payout |
| POST | /minigames/gold-mine/slot-minigame/start | Yes | Closed: 410 `GONE` (the falling coins gave way to the Runaway Cart) |
| POST | /minigames/gold-mine/slot-minigame/submit | Yes | Closed: 410 `GONE` |

## Shell Game

| Method | Path | Auth | Purpose |
|--------|------|------|---------|
| POST | /minigames/shell-game/start | Yes | Initialize |
| POST | /minigames/shell-game/play | Yes | Bet + guess |
| POST | /minigames/shell-game/guess | Yes | Finalize guess |

## Fortune Wheel

| Method | Path | Auth | Purpose |
|--------|------|------|---------|
| GET | /minigames/fortune-wheel/status | Yes | Spins left, odds, Fortuna's Treasury (`treasury`, `treasury_max_bet`) |
| POST | /minigames/fortune-wheel/spin | Yes | Spin; `win_amount` includes `jackpot_share` from the Treasury on x5 |

## Fortune's Table (jackpot wheel, 4–6 seats)

| Method | Path | Auth | Purpose |
|--------|------|------|---------|
| GET | /minigames/fortune-table/status | Yes | Tables (tiers), rake, rounds today/limit, open round, last 10 rounds. Settles rounds whose lobby ended |
| POST | /minigames/fortune-table/join | Yes | `{character_id, tier, stake}` — stake gold, open a round (or resume the open one). Errors: `BAD_STAKE`, `TIER_LOCKED`, `NOT_ENOUGH_GOLD`, `DAILY_LIMIT` (429) |
| POST | /minigames/fortune-table/topup | Yes | `{character_id, round_id, amount}` — add to your seat. Errors: `LOCKED`, `BELOW_MIN`, `OVER_MAX`, `NOT_OPEN`, `NOT_ENOUGH_GOLD` |
| GET | /minigames/fortune-table/state | Yes | `?character_id&round_id` — seats so far; after the lobby the first call draws + pays; `seed` revealed once settled |

## Tavern

| Method | Path | Auth | Purpose |
|--------|------|------|---------|
| GET | /tavern | Yes | Today's gifts: `{vial: {ready, next_at}, find: {ready, next_at}, glove: {ready}}`; the first two once per account per UTC day, the glove once per account (ECONOMY_RULES R22). With `?character_id=` also `bar: {held, killers, drinks: [{id, price, refusal}], next_at}`: Grotmund's counter for that hero; `refusal` is null or `drunk`, `no_mixing`, `too_early`, `tomorrow`, `nobody_killed_you` |
| POST | /tavern/drink | Yes | `{character_id, drink}`, drink = `beer_1`, `beer_2`, `beer_3`, `water`, `blood` (R22.1): works in the next fight with a dungeon boss or a beast. Answers `{gold, bar}`; 409 with `code` = a refusal above or `not_enough_gold`. In that fight `dice.drink` is `{id, blood_throws, head_rounds, scar}`, and `/pvp/dice/act` refuses the attack die with `blood_throws` |
| POST | /tavern/vial | Yes | `{character_id}` — Grotmund's vial: +1 `health_potion_small`. Answers `{gift, consumable_type, quantity, next_at}`; 409 `ALREADY_TAKEN` |
| POST | /tavern/find | Yes | `{character_id}` — the Thief's find: 150 gold (`tavern_find`) or one small health or stamina potion. Answers `{gift, gold?, consumable_type?, quantity?, next_at}`; 409 `ALREADY_TAKEN` |
| POST | /tavern/glove | Yes | `{character_id}` — the Thief gives the hero's glove back: Iron Gauntlets, once per account, from level 4. Answers `{glove: {name, rarity, image_key, is_shard}}`; 409 `ALREADY_TAKEN`, 403 `LEVEL_TOO_LOW` |

## Daily Systems

| Method | Path | Auth | Purpose |
|--------|------|------|---------|
| GET | /daily-login | Yes | The tribute as the account stands, whichever hero asks: `{currentDay, streak, totalClaims, lastClaimDate, canClaim, dayTwoGift}`; `dayTwoGift` is `{name, rarity, imageKey, isShard}` while the ring of R6.8 is still ahead, else null |
| POST | /daily-login/claim | Yes | Take today's tribute for the account (ECONOMY_RULES R6.7); a potion goes to the hero named. `gift` is what came on top today (R6.8) or null. 400 when it was taken less than 20 h ago |
| GET | /quests/daily | Yes | Quest list; the first call of a UTC day draws three quests the hero's level has opened, one of them about won fights below level 5 |
| POST | /quests/daily/bonus | Yes | Claim bonus |

## Mail

| Method | Path | Auth | Purpose |
|--------|------|------|---------|
| GET | /mail | Yes | Inbox |
| GET | /mail/unread-count | Yes | Unread count |
| POST | /mail/[id]/read | Yes | Mark read |
| POST | /mail/[id]/claim | Yes | Claim attachments |
| POST | /mail/[id]/delete | Yes | Delete message |

## Achievements

| Method | Path | Auth | Purpose |
|--------|------|------|---------|
| GET | /achievements | Yes | All + progress |
| POST | /achievements/claim | Yes | Claim reward by body payload (`{ character_id, achievement_key }`) |
| POST | /achievements/[key]/claim | Yes | Claim by key |

## Leaderboards & State

| Method | Path | Auth | Purpose |
|--------|------|------|---------|
| GET | /leaderboard | Yes | Top 100. With `character_id` also `mine`: that hero's place on each board (`rating`, `level`, `gold`), past the hundred too |
| GET | /leaderboard/search | No | Search characters by name (IP-rate-limited) |
| GET | /game/init | Yes | Full game state |
| GET | /me | Yes | Current user |

## User Management

| Method | Path | Auth | Purpose |
|--------|------|------|---------|
| POST | /user/email | Yes | Update email |
| POST | /user/password | Yes | Change password |
| GET | /stamina | Yes | Current stamina |
| GET | /stamina/refill | Yes | What today's next refill costs, the one after it, how many are left; `regular_cost` beside the account's first refill ever |
| POST | /stamina/refill | Yes | Restore stamina for gems; `expected_cost` = the price shown, else 409 `PRICE_CHANGED` |

## Cosmetics & Systems

| Method | Path | Auth | Purpose |
|--------|------|------|---------|
| GET | /appearances | Yes | Available skins |
| GET | /consumables | Yes | Consumable inventory |
| POST | /consumables/use | Yes | Use consumable |
| GET | /events/active | Yes | Active events |
| GET | /flags | Yes | Feature flags |
| GET | /design-tokens | Yes | UI theme tokens |

## Progression & Prestige

| Method | Path | Auth | Purpose |
|--------|------|------|---------|
| GET | /prestige | Yes | Prestige info |
| POST | /prestige | Yes | Execute prestige |

## In-App Purchases

| Method | Path | Auth | Purpose |
|--------|------|------|---------|
| GET | /iap/products | Yes | IAP catalog |
| GET | /iap/offers | Yes | Account state for special offers: `starterBundleAvailable` (one-time, false after the first purchase) and `gemCard` — Monthly Gem Card terms from `balance.ts` (`instantGems`, `dailyGems`, `days`) plus `active`, `daysRemaining`, `expiresAt` |
| POST | /iap/verify-receipt | Yes | Verify Apple receipt (canonical backend route). A purchase made in Apple's sandbox is credited to everybody while the switch `iap_sandbox_enabled` is open, and to our own accounts only while it is closed: 403 `RECEIPT_REJECTED` (`lib/iap-sandbox.ts`) |
| POST | /iap/verify | Yes | Verify Apple receipt (compatibility alias used by current iOS client) |
| POST | /iap/restore-purchases | Yes | Return verified purchase history (canonical restore surface) |
| POST | /iap/restore | Yes | Restore purchases (compatibility alias) |

## Push Notifications

| Method | Path | Auth | Purpose |
|--------|------|------|---------|
| POST | /push/register | Yes | Register device token |
| POST | /push/unregister | Yes | Unregister device token |

**Current repo note:** admin push campaigns can attach an optional `data.route`
string for iOS deep-link navigation, but the client intentionally supports only a
bounded route subset that does not require extra typed payloads: `inbox`,
`shop`, `guild-hall`, `arena`, `battle-pass`, `daily-quests`, `achievements`,
`leaderboard`, `tavern`, `stash`, `shell-game`, `fortune-wheel`, `gold-mine`,
`dungeon-rush`, `settings`, `hero`, `hub`.
The live delivery transport in this repo is APNS-backed iOS push. Android tokens
can still be stored, but they do not yet go through a shipped FCM sender.

## The site (`/api/site/*`)

What skargath.com asks from the browser. CORS opens `/auth/login` and this to the site's own address only (`SITE_PATHS` in `middleware.ts`).

| Method | Path | Auth | What |
|--------|------|------|------|
| GET | /site/heroes | Yes | The caller's heroes for skargath.com/hero: worn gear, totals, arena record; `account.staff` shows the way to the admin panel. Writes nothing |

## Social (`/api/social/*`)

| Method | Path | Auth | Purpose |
|--------|------|------|---------|
| GET | /social/friends | Yes | Friend list with status. The arena's bots are left out, old requests to them too (`guildHero`) |
| POST | /social/friends | Yes | Send/accept/decline/remove/block friend. `remove` also takes back one's own unanswered request. A block holds between the two players, whichever hero, and only the one who set it lifts it (`lib/game/blocks.ts`) |
| GET | /social/challenges | Yes | Incoming/outgoing/completed challenges |
| POST | /social/challenges | Yes | Send/accept/decline duel challenge. 403 between players one of whom has blocked the other; its `message` passes the filter of messages. The app accepts with `/pvp/match/start { challenge_id }` |
| GET | /social/duel-link?code= | No | Hero behind a friend's duel link; signed in, also the hero's id and `is_own` |
| GET | /social/messages | Yes | Conversation list, without letters once sent to the arena's bots |
| GET | /social/messages?with=:id | Yes | One conversation: the last 50 letters, oldest first, and `fights`, the last 20 finished fights between the two as the reader sees them (`outcome` won / lost / draw, `kind` ranked / revenge / challenge / friendly, `mine` = the reader opened it, `ratingChange`, `gold` = the reader's own pay or null, `playedAt`). The Crossroads' fights are not told. `lib/game/thread-fights.ts` |
| POST | /social/messages | Yes | Send direct message (403 when one of the two has blocked the other) |
| GET | /social/status | Yes | Social badge counts (pending, challenges, messages, revenges) |
| POST | /social/status | Yes | Get friendship status between two characters |

## Milestones

| Method | Path | Auth | Purpose |
|--------|------|------|---------|
| GET | /milestones | Yes | Milestone progress. With `from_level` also `just_paid` `{gold, gems}`: what the level-up past it paid in the last 10 minutes, or null |
| POST | /milestones | Yes | Claim milestone reward |

## Guild Challenge

| Method | Path | Auth | Purpose |
|--------|------|------|---------|
| GET | /guild-challenge | Yes | Weekly guild challenge progress |
| POST | /guild-challenge | Yes | Closed: 410 `GONE` (no community challenge is running) |

## Session Summary

| Method | Path | Auth | Purpose |
|--------|------|------|---------|
| GET | /session-summary | Yes | Recent 30-minute session snapshot (PvP, gold, XP, items, quests) |

## Assets

| Method | Path | Auth | Purpose |
|--------|------|------|---------|
| GET | /assets/manifest | No | Asset manifest (items, skins, bosses) with URLs; cached 60s |

## Admin Endpoints

All endpoints below require `admin` role. Admin operations are split between two codebases:
- **Backend API** (`/backend/src/app/api/admin/*`): Core admin operations, moderation, monitoring
- **Admin Panel API** (`/admin/src/app/api/*`): Admin dashboard CRUD operations (items, events, dungeons, etc.)

### Backend Admin API (Core Operations)

| Method | Path | Purpose |
|--------|------|---------|
| GET | /admin/users | Search/browse users |
| POST | /admin/ban | Ban user (expects `{user_id, reason}`) |
| POST | /admin/unban | Unban user (expects `{user_id}`) |
| GET | /admin/matches | Browse PvP matches |
| GET | /admin/achievements | View/search achievements |
| GET/POST/PUT/DELETE | /admin/skills | View/search/update skills |
| GET/POST/PUT/DELETE | /admin/passives | View/search/update passive nodes |
| GET/POST/DELETE | /admin/passives/connections | Manage passive connections |
| GET | /admin/characters | Character lookup |
| POST | /admin/design-tokens | Update UI tokens |
| POST | /admin/events | Create/send events |
| POST | /admin/seasons | Create/manage season |
| GET/PUT/POST/DELETE | /admin/config | Read/update/seed/delete shared config keys |
| POST | /admin/config/restore | Restore config snapshot payload |
| GET/POST | /admin/hub-layout | Manage hub building positions |
| GET/POST | /admin/dungeon-map-layout | Manage dungeon node positions |
| GET | /admin/iap-products | Review live IAP catalog flags |
| GET | /admin/referrals | Review referral reward claims |
| GET | /admin/matchmaking | Review rating-distribution health |
| GET | /admin/minigame-sessions | Review recent minigame sessions |
| POST | /admin/item-balance/config | Update balance config |
| GET | /admin/item-balance/power-scores | Calculate item power scores |
| GET | /admin/item-balance/profiles | Get balance profiles |
| POST | /admin/item-balance/suggest | Generate balance suggestions |
| POST | /admin/item-balance/apply-suggestions | Apply balance changes |
| POST | /admin/item-balance/validate | Validate balance changes |
| POST | /admin/item-balance/simulate/combat | Combat simulation |
| POST | /admin/item-balance/simulate/item-impact | Item impact analysis |
| POST | /admin/item-balance/simulate/matchups | Matchup simulation |
| GET | /admin/item-balance/simulation-history | Simulation history |

### Admin Panel API (Dashboard CRUD)

Admin dashboard operations are handled by the Admin Panel's own Next.js application (`/admin`). These are NOT backend API routes but are called by the admin dashboard frontend:

Current analytics note: the repo does not currently expose a dedicated backend analytics-dashboard route family. Aggregate review now lives in the admin app's own server-action/read-side flow, while `/api/admin/iap-products` remains as a narrow backend admin catalog route for the IAP Products page.

| Method | Path | Purpose |
|--------|------|---------|
| GET/POST/PUT/DELETE | /api/items | CRUD items |
| GET/POST/PATCH/DELETE | /api/events | CRUD events |
| POST/PUT/DELETE | /api/seasons | CRUD seasons |
| GET/POST | /api/dungeons | CRUD dungeons |
| GET/PUT/DELETE | /api/dungeons/[id] | Get/update/delete dungeon by ID |
| GET/POST | /api/dungeon-map-layout | Manage dungeon layout |
| GET/POST/PUT/DELETE | /api/admin/skills | Admin skill CRUD proxy |
| GET/POST/PUT/DELETE | /api/admin/passives | Admin passive CRUD proxy |
| GET/POST/DELETE | /api/admin/passives/connections | Passive connection CRUD proxy |
| GET | /api/admin/iap-products | IAP products catalog proxy |
| GET/POST/PUT | /api/admin/item-balance/config | Balance config proxy |
| GET/PUT | /api/admin/item-balance/profiles | Balance profiles proxy |
| POST | /api/admin/item-balance/suggest | Generate balance suggestions |
| POST | /api/admin/item-balance/apply-suggestions | Apply balance suggestions |
| POST | /api/admin/item-balance/validate | Validate balance config |
| POST | /api/admin/item-balance/simulate/combat | Run combat simulation |
| POST | /api/admin/item-balance/simulate/item-impact | Run item impact simulation |
| POST | /api/admin/item-balance/simulate/matchups | Run matchup simulation |
| POST | /api/upload | Upload assets (images) |
| PUT | /api/settings/role | Manage admin roles |
| POST | /api/auth/login | Admin login |
| POST | /api/auth/logout | Admin logout |

### Admin surface boundary

Not every live admin screen maps 1:1 to a dedicated backend route family in this file.

Several real admin capabilities today are implemented through a mix of:

- backend-owned `/api/admin/*` routes above
- admin app local API routes under `/admin/src/app/api/*`
- admin app server actions / direct Prisma-backed reads

That is why live screens such as mail broadcasting, feature flags, consumables, appearances, daily-login rewards, snapshots, and parts of config/liveops review do exist in the shipped admin dashboard even though they are not all represented here as standalone backend route families.

For screen-level truth, use:

- `docs/05_admin_panel/ADMIN_CAPABILITIES.md`
- `wiki/features/*`
