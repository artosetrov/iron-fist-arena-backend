# Live duels

2026-12-29. Art, after sending a duel link to another player: "the fight is not in real time. I would like it in real time when the player is online; the call to fight comes up as a widget on the main screen, under the hero's widget where the other widgets are; there has to be a screen where you wait for the rival."

Until now both duels between players, a challenge and a friend's duel by link, were fought against the server's hand: whoever opened the duel threw for himself, the server threw for the other one, and the other one read a letter afterwards. A live duel is the same duel with both players at the table.

Not tried on two phones yet. See *What is not checked*.

**Shut until the `live_duel` flag opens it** (Art, 2026-12-29: shut while the version with the wall and Ready from both is not built). See *The flag*.

## What the player sees

1. **Calling somebody out.** A challenge (profile, conversation, Guild Hall) or a friend's link, as before. If the one called is in the game right now:
   - a challenge: the sender is taken to the hall (below), "Calling Daria", with a fuse of 45 seconds and one button, Stop Waiting (the challenge stays in the mail for 24 hours, as always);
   - a friend's link: the duel opens at once and waits in the hall, "Waiting for Daria", 30 seconds, with one button, Fight the Shadow Now.
2. **The call.** On the hub of the one called, under the hero's widget and before every other banner: who calls, what is at stake, a fuse burning down with the LIVE tag beside it (not beside the words: there it cut them), Fight and Not Now (`LiveCallBanner`). On any other screen it comes down on the ribbon with a Fight button. War drums and a heavy tap when it comes.
3. **Sitting down.** Fight opens the duel. On the curtain of the one who waited the rival's card flies in beside his own, a gong, and the curtain parts for both.
   - **The hall** (Art, 2026-12-29: "both have to press Ready, only then the fight begins"; whoever does not in time, "his shadow takes his place"). On the screen it is the cellar where He Who Remembers breaks the wall (*The hall on the screen*, below). Once the one called has sat down both stand in the hall and each says Ready. The fight begins when both have. Whoever has kept silent when the hall's time is up is taken, and his shadow stands on his stone: the other one fights it at once, whichever of the two owns the table. An app that has no hall is not made to stand in one: with such an app on either side the fight begins as he sits down, as above.
4. **The round.** Both throw their own dice. Each may make the round's one change, and it stays hidden from the rival until the clash. A tag by the rival's Focus says who waits for whom: READY when he has said FIGHT first, CHOOSING when you have (`rivalSign` in `DiceBattleView`). The ribbon by the round's number says the same, RIVAL READY / RIVAL CHOOSES, only where it fits beside ROUND: on a phone it does not, which is why the tag is there (the pictures of 2026-12-29). The turn's fifteen seconds run as in any duel against a player.
5. **The end.** The same finale and the same result screen for both, each from his own side.

Nobody is ever left waiting for somebody who is gone:

| What happens | What the duel does |
|---|---|
| The one called is not in the game | No chair is kept. The duel is fought against his shadow at once, as before. |
| He does not sit down in 30 s, or says Not Now | His shadow takes the chair. The owner fights on, live rules, no waiting. |
| In the hall, the one called does not say Ready in time | His shadow takes his stone. The owner fights it at once. |
| In the hall, the owner of the table does not say Ready in time | **His** shadow takes his stone: the server throws for him, and the one called fights it at once. The owner finds the result at `/pvp/live/result`; the table is no longer his to leave. |
| In the hall, nobody says Ready | Nobody is there. The table is lost as one its owner walked out of. |
| Fighting the owner's shadow, the one called lets two rounds run out or gets up | Nobody is left: the table is lost the same way. |
| A fighter lets a round's time run out | The round is fought with what stood. The next one is short (20 s). |
| The far seat lets two rounds run out in a row, or gets up | His shadow fights on. He reads the result in the mail. |
| The owner of the table lets two rounds run out, or leaves | The duel is his loss, as for anyone who leaves a duel. The other one sees a win. |

"Shadow" is the server's hand, the same one that has always fought for an absent player.

## What does not change

The match is the one `/pvp/match/start` opens. Its kind, its stakes and its pay are untouched:

- a challenge still moves the rating and pays both, the sender still pays the stamina;
- a friend's duel is still even sides with nothing at stake;
- the combat rules are `dice.ts`, the same file. A live round fought with the same dice and the same choices gives the same result as a round fought alone (`tests/lib/live-duel.test.ts`, "the engine fought alone").

"Live" only says who throws for the far seat.

## How it works

No socket and no new table: the apps ask, and the duel's own row is the call.

**Who is in the game.** While the hero is free (no duel on the screen) the app calls `POST /pvp/live/presence` every 5 seconds (`every_ms` in the answer sets it). It marks `characters.last_active_at`; a hero seen in the last 15 seconds is "in the game". The answer names the calls that ring for him.

**The chair.** `/pvp/match/start` with `live: true` (the app sends it for every challenge and every friend's duel) keeps a chair when the rival is in the game: the duel's dice state gets `live` (`LiveDuel` in `live-duel.ts`). It is the state the routes read, the state the presence call finds, and the state `/pvp/dice/*` refuses with `LIVE_MATCH`.

**The seats.** Whoever opened the duel is `p`, the owner. The one called is `o`, the far seat. Every answer is read from the caller's own seat: he is always "the player" in it (`publicView(state, seat)`), so the app's duel screen draws both seats with the same code.

**A round.** `act` stores a change for the caller alone; a reroll is thrown at once with the seat's own seed, so it cannot be asked for twice. `lock` is FIGHT. When both have locked, or the round's deadline has passed, the round is fought once and written once, in the record `/pvp/match/complete` has always read. Deadlines are checked by whoever asks next (`runClock`); nothing runs on a timer.

**The hall.** `/pvp/match/start` takes `hall: true` from an app that can say Ready, and `/pvp/live/join` takes the same. When both said it, sitting down starts the hall's clock (`readyBy`) instead of the first round's, and nothing is thrown until `POST /pvp/live/ready` has come from both seats or the time is up (`readyLive`, `runClock`). **Whoever called is not left mute** (2027-01-01, the first two live duels ever played, Art and Daria: both stood in the hall and no fight began, twice). The apps up to 1.0.7 (22) kept "my call was taken up" for good, and the hall showed no button while it was so: the sender of a challenge, who waits for the answer in the hall, walked in with no Ready button and was taken for keeping silent, every time. The app now drops that state when he sits down (`callAnswered` in `DiceBattleViewModel` is true only while the wait for the answer is up) and says so when it joins: `says_ready: true`. For a join without it the server counts a **challenge's sender** as Ready on sitting down (`cameReady` in `joinLive`, decided in the join route): he called the fight, the owner still has to say it, and the owner is still taken if he keeps silent. A friend's duel is not touched, whoever follows a link always had the button. Drop the rule once no build older than 23 is in anybody's hands. The far seat's shadow is the old one (`shadow: "unready"`). The owner's is new (`ownerShadow`): his FIGHT is always said, his change is picked by the same `aiDecide` and thrown with his seat's seed inside `clash`, and `/pvp/match/forfeit` refuses him (`LIVE_GONE`). Every answer's `live` is read from the caller's seat: `shadow` is why the **rival's** shadow fights, `gone` is why the caller's **own** seat is his shadow's.

**The end.** Either fighter's app may settle: `/pvp/match/complete` from the far seat settles in the owner's name, for the same pay, and each reads his own side at `/pvp/live/result`.

## The flag

Live duels are opt-in: `live_duel` in `feature_flags`, read with `isFeatureOpen` (`lib/game/live-flag.ts`). No row, an inactive row or a row aimed at other players means shut. A live duel takes two, so the door is open only when the flag is open for **both** players.

While it is shut for a player the game is the one it was before live duels:

- `/pvp/match/start` keeps no chair, whatever the app sends: the duel is fought against the rival's shadow at once.
- `POST /social/challenges` (send) answers `defenderOnline: false` and `GET /social/duel-link` answers `online: false`, so the app does not wait for an answer.
- `POST /pvp/live/presence` reads and writes nothing, answers no calls and tells the app to ask once a minute (`PRESENCE_SHUT_EVERY_MS`) instead of every 5 seconds.
- A challenge rings for the one called only when the flag is open for its sender too.

The app has no switch of its own: it does what the server's answers say. A duel that already keeps a chair when the flag is shut is played to its end by the usual rules (the other `/pvp/live/*` routes do not ask the flag).

**Opening it.** The admin panel has no page for flags of this kind today (its *Live* page lists the kill switches only, and those read the other way: a missing switch is open). The row is made by hand in the production database, which needs Art's word:

```sql
insert into feature_flags (id, key, title, description, flag_type, value, targeting, is_active, environment)
values (gen_random_uuid(), 'live_duel', 'Live duels',
        'Duels between two players who are both in the game are fought live',
        'boolean', 'true'::jsonb,
        '{"userIds": ["<user id>", "<user id>"]}'::jsonb,   -- users.id, not a hero's id; null opens it for everybody
        true, 'all');
```

The server remembers the flags for 5 minutes, and an app told to ask once a minute takes up to a minute more to pick the beat up again. Shutting it again: `update feature_flags set is_active = false where key = 'live_duel'`.

### The numbers (`live-duel.ts`, `live-presence.ts`)

| | |
|---|---|
| In the game after a presence call | 15 s |
| The app's presence call | every 5 s |
| The same call while live duels are shut for the player | every 60 s |
| A challenge rings | 45 s |
| A chair is kept | 30 s |
| The hall: time for both to say Ready (the app shows 20 s once the wall is down) | 28 s |
| First round | 50 s |
| A round | 45 s |
| The round after one somebody missed | 20 s |
| Rounds in a row before a fighter is gone | 2 |
| A live duel's whole time | 20 min |

### Routes

| | |
|---|---|
| `POST /pvp/live/presence` | "I am here". Who calls me, and what became of a challenge I wait on |
| `POST /pvp/live/join` | The far seat sits down |
| `POST /pvp/live/decline` | The far seat says not now: the shadow sits |
| `POST /pvp/live/solo` | The owner stops waiting: the shadow sits |
| `POST /pvp/live/ready` | Ready, in the hall: the fight begins when both have said it |
| `GET /pvp/live/state` | The table from my seat (shape of `/pvp/match/start`) |
| `POST /pvp/live/act` | The round's one change, hidden until the clash |
| `POST /pvp/live/lock` | FIGHT |
| `GET /pvp/live/round` | What became of a round |
| `POST /pvp/live/leave` | The far seat gets up: the shadow fights on |
| `POST /pvp/live/result` | How it ended, from my seat |

Shapes: `docs/03_backend_and_api/API_REFERENCE.md`, *Live duels*.

## Files

**Server**

| | |
|---|---|
| `lib/game/live-duel.ts` | The rules: chairs, hidden changes, FIGHT, the clock, the shadow. Touches nothing but the state it is given |
| `lib/game/live-presence.ts` | Who is in the game, whose call rings |
| `lib/game/live-flag.ts` | The `live_duel` flag: open for one, open for both |
| `lib/game/live-table.ts` | One request against a live duel: load, clock, move, write once, answer |
| `lib/game/dice-record.ts` | The round's record, one builder for both kinds of duel |
| `app/api/pvp/live/*` | The eleven routes |
| `lib/game/dice.ts` | `publicView` / `previewFaces` take a seat; `resolveRound` can be told the far seat's change has landed |
| `app/api/pvp/match/start` | `live: true` |
| `app/api/pvp/match/complete` | The far seat may settle |

**App**

| | |
|---|---|
| `Models/LiveDuelModels.swift` | The contract |
| `Services/LiveDuelCenter.swift` | Presence, the calls that ring, Fight and Not Now; the root's clock |
| `Views/Hub/LiveCallBanner.swift` | The call on the hub |
| `Views/Combat/Dice/LiveDuelHall.swift` | The hall: the wait, the wall, Ready, the count. Scenes and words only |
| `Views/Combat/Dice/LiveHallStage.swift` | The hall's painting: wall, titan, torches, pieces, and the canvas of what flies |
| `Views/Combat/Dice/LiveDuelWait.swift` | The fuse (`LiveFuse`) |
| `Views/Combat/Dice/DiceBattleViewModel.swift` | The duel itself: *Live duel* sections. Three calls differ from a duel fought alone |
| `Views/Combat/Dice/DuelStage.swift` | The curtain holds (`holds`) |

A screen comes to a live duel in one of three ways: it opens the duel itself (`challengeId` / `friendCode`, the server says whether a chair is kept), it sits down at a table (`LiveDuelEntry.join`), or it waits for an answer to a challenge it sent (`LiveDuelEntry.call`).

## The hall on the screen

`LiveDuelHall` (2026-12-29, Art: "the waiting hall before the fight, with He Who Remembers"; prototype: the artifact "Skargath: ожидание живого соперника"). It lies over the duel's shut curtain in place of the wait panel that stood there (`DiceBattleViewModel.showsHall`), and the curtain is still what parts when it goes.

| | What is on the screen |
|---|---|
| Somebody is awaited | A cellar. My piece on its stone, his **shadow** on the other (his own piece, darkened), the cracked wall, a fuse and one button. Now and then the wall is struck from the other side: dust, a small shake, the knock heard three times and then only seen. |
| He comes (7.6 s, a tap or Skip ends it) | Two blows, the wall bursts and its stones fly at the glass, the eyes of He Who Remembers open in three groups, four fingers take the edge of the hole, he leans in and roars, chokes, and spits the rival onto his stone in blue blood, which runs off him. |
| Ready | One gold button. Saying it lights your torch, turns your name gold and hangs READY over your head; the rival's does the same when the table says he has. He Who Remembers looks at whoever has not said it. The fuse is what is left of the server's 28 seconds. |
| The rival kept silent, or ran | He is pulled off his stone into the mouth, and his shadow comes to stand there. Then the count. |
| I kept silent | The hall closes with "You Were Too Slow": my shadow fights, the result comes by mail. |
| Both ready | 3, 2, 1 (the turn's painted digits), the hall goes, his card flies onto the curtain and it parts. |

The one who was called walks into a hall whose wall is already down: he sees Ready at once.

- **Who decides what.** `DiceBattleViewModel` holds the stage (`HallStage`: breaking, gathered, taken, counting), who is ready and the clock, all from `live` in the server's answers; it asks `/pvp/live/state` every 0.7 s while the two stand there and sends `/pvp/live/ready`. `LiveDuelHall` plays the scenes and owns no rule. `LiveHallStage` is the painting: layers of plain pictures under SwiftUI's own animation, and one `Canvas` for what flies, which runs only while something does.
- **An app that has no hall.** The start and the sitting down both say `hall: true`. If either side's app does not, the server begins the fight as he sits down and this screen only waits, as the panel did.
- **The stage** is drawn for 402 x 874 points and scaled whole to the screen's height; the wall is painted wider than that, so the smallest phone shows more wall and no bars. Words and buttons are laid over it in real points.
- **No way out while the two stand there**, on purpose for now: it lasts 28 seconds at most, and leaving it is keeping silent. Before he comes, Stop Waiting / Fight the Shadow Now are the ways out, as they were.
- Reduce Motion: no wall scene (the hall opens on Ready), no shake, nothing flies; a silent rival's piece fades into his shadow.
- **Art**: `Assets.xcassets/LiveHall`, cut by `python3 scripts/live_hall/build_assets.py <the prototype's a/ folder>` (the titan's face in layers of one box, the wall's stones in one sheet with a map). Sounds `wall_knock`, `wall_smash`, `wall_roar`, `wall_spit`: `python3 scripts/live_hall/level_audio.py`. Sources and job ids: `docs/08_prompts/LIVE_HALL_ASSETS.md`.
- **Lore, not settled**: the Book says He Who Remembers is alive and far away, the last fight of the whole world. That he comes to watch the living fight is this screen's own idea (the prototype's), not the Book's.

## Pictures without a server

`DUEL_PREVIEW=live` (`DuelPreviewView`, `.github/workflows/duel-pictures.yml`): the call on the hub in its three kinds, the hall while somebody is awaited (both ways), He Who Remembers at the hole (the scene of the wall held at its roar), Ready from nobody, from me, from both, the silent rival taken, the count, then the rival's card on the curtain and his READY and CHOOSING tags.

## The soak

`tests/lab/live-soak.test.ts` fights duels with two random hands that change dice, say FIGHT, keep silent, come late, refuse and walk away, on fighters with random numbers and runes. After every move it checks that no duel hangs (each ends fought or as the owner's walkout), that a change is never seen from the other seat before the clash, that the two readers tell the same round, and that HP, Focus and the round's number stay in bounds. 400 duels on every test run; `npm run sim:live` fights 20 000 (2026-12-29: 81 550 rounds, 35 422 hidden changes, nothing found).

Its first run found that the far seat could change a die and say FIGHT before he had sat down. The rules now refuse it (`not_seated`, `tests/lib/live-duel-seat.test.ts`): a chair still kept is nobody's hand.

With the hall (2026-12-29) the two hands also say Ready or keep silent, now and then from an app that knows no hall, and a seat its shadow has taken is checked to be nobody's hand. 20 000 duels: 78 979 rounds, 12 574 halls, 1 229 far seats and 1 340 owners taken for their silence, 1 365 tables lost, none hanging.

## What is not checked

- **Two phones.** Nothing here was played by two people. The server's rules are covered by tests (`tests/lib/live-duel.test.ts`, `tests/api/pvp-live.test.ts`, `match-start-live.test.ts`, the far seat in `match-settle-limits.test.ts`; the flag in `tests/lib/live-flag.test.ts`, `tests/api/duel-link-online.test.ts`, `tests/api/challenge-send-online.test.ts`). The app's side has no tests of its own: it was never run against the server.
- **The hall has been seen standing still, not moving.** It builds (Debug, simulator; run 52652419608 of `duel-pictures.yml`, 2026-12-29) and its still states were looked at on a Pro and on the smallest phone: the wait, He Who Remembers at the hole, Ready from nobody, from one, from both, the silent rival's shadow, the count. What moves has only been read, not watched: the stones, the eyes opening, the fingers, the flight out of the mouth and back, the blood running off. Its sounds were not listened to.
- **Feel of the clocks.** 45 seconds a round is a guess that leaves room for the last round's blows, the throw and the fifteen seconds to choose. If rounds get cut short on a slow phone, raise `ROUND_MS`.
- **Load.** Every player in the game asks once in 5 seconds: one row read, three small queries. At today's numbers that is nothing; with thousands online it is the first thing to look at (`every_ms` slows every app down without a release).

## Left for later

- A call that reaches a player whose app is shut: a push. Today only somebody with the game open is called.
- Emotes at the table (the prototype's "throw a tomato").
- Telling the one called at once when a challenge's sender stops waiting. Today his call rings on until its fuse burns out.
- Arena fights stay as they are: against the rival's shadow.
