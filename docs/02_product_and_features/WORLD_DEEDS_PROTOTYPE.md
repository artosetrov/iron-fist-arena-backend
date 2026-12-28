# World Deeds (prototype in the app)

Status: the games are the prototype, the reward is the server's. In every build since 1.0.6 (Art, 2026-12-27). Added 2026-12-26.

## What it is

Every spot on the world map has its own small game ("deed"): a puzzle, a throw of the arena dice, a steady hand.
They were designed and tuned as a web prototype ("Beyond the Wall"). This slice puts that prototype into the app
as it is, so it can be played on a phone from the real map, before each deed is rebuilt natively.

- Entry: the spot card and the beast card on the world map get a **Take it on** button (`OpenWorldView.deedButton`).
- Screen: `WorldDeedView` (`Views/Dungeon/OpenWorld/WorldDeeds.swift`), a `WKWebView` over the map.
- Content: `Hexbound/Resources/Deeds/` (folder reference): the prototype page, its art, sounds and fonts.
  The page is told which spot to open, in which language and what the server said about this go
  (`window.HX_EMBED = { spot, lang, server: { pays, cost, gold, xp } }`, or `server: { pays: false, closed: true }`
  while the server pays nobody), and tells the app how it went (`webkit.messageHandlers.deed`:
  `{type: "result", spot, win, mult}`, `{type: "close"}`). After a win at a go that pays, the app answers with
  `HX.reward({ gold, xp })`, or `HX.reward({ failed: true })` when no word came back from the server.
- While the page loads the app holds its own curtain over it (`DeedCurtain`, 2026-12-27): the place's room
  (`Deeds/a/bg-<id>.webp`, framed as the page frames it), its name and the forged seal. The page says
  `{type: "ready"}` once the painting and the lettering are in, and the curtain fades. No word in six seconds: a
  **Leave** button.
- Spot ids are `WorldSpot.art`, except `chest` → `wreck` and `dice` → `cross`. The server's table uses the same ids.

## The rules in the Book (2026-12-27)

Every deed has its rules on the page of its place in the Library: `Resources/Deeds/howto/howto.json` (goal, steps, how to
win, win, loss, in both languages, keyed by the Book's entry id) and the pictures beside it, taken from this page by
`scripts/howto_pictures.py`. See `LoreHowTo.swift` and *The Library* in `Hexbound/CLAUDE.md`.

## Language (2026-12-26)

The page speaks the game's language (`GameLanguage`, Settings). It was written in Russian; its English is made, not
kept by hand:

- `scripts/deeds_english.json`: every Russian string of `js/*.js` and its English. Names follow the game
  (`WorldMap.spots`, `world-beasts.ts`, the Book: the Remembering, the Harvest, the Reckoners, the quota).
- `python3 scripts/deeds_english.py` writes `js/en/*.js`; `--check` fails when they are stale or a string has no
  English. Run it after any change to the page's Russian files and commit `js/en` with it.
- `index.html` loads `js/en` when `HX_EMBED.lang` is `en` (in a browser: `?lang=en`) and puts the game's Latin
  display face (Pirata One) in place of the Cyrillic one.
- The bottom line of a game is cut into number plates by a pattern in `core.js` ("Moves: 3", "Found 1 of 6"). The
  script swaps the pattern for its English twin; an English hint must not read like a plate.

## The rules of a deed (2026-12-27)

Art, on the rules sheet with three lines and an icon each: every instruction has to be detailed, step by step, with
pictures, everything explained so that it can be seen.

- One step a page: a moving picture on top, what to do and why under it; the last page is win, loss and price. Pages
  turn with the buttons, the numbered studs or a swipe. It opens from the book in the corner; its last page has Show me
  (the shown round). A game with no shown round opens it by itself the first time (Skip / Begin).
- Words: `HX.RULES` in `js/rules.js`, `[what to do, the detail]`. Pictures: `HX.SHOW` in `js/show.js`, one small scene
  a step in the same order: a bone hand plays it on a board of the game's own pieces, over and over. **A step added to
  one needs its twin in the other.**
- The buttons and counters in the scenes are the desk's: rename one there and the scene and the step follow.
- A scene never shows the answer to a level that can be played, and every number in it is the game's
  (`g-*.js`): change a rule there and the step and its scene change with it.
- While the rules are open over a game that has begun, its clock stands (`ctx.pause`). Games must keep time with `ctx.after` / `ctx.every` / `ctx.frame`, never with a bare `setTimeout`.

## A win (2026-12-28)

Art: "after a mini-game the win is not celebrated as after the arena, nor what you got and what progress". `js/win.js`,
called by `ctx.win` for every game on the page:

- The emblem comes at once, without waiting for the server: swords cross, the place's thing, pennants, the word is stamped.
- Then the count, one after another: gold (coins fly in, the purse's total grows), XP (the hero's level bar, running over
  on a level up), the ten notches (a new one is hammered in), today's round (places that have paid, gold still out there).
- A tap anywhere brings it all to its end. Reduce Motion shows the end at once. Blows are felt: `{type: "haptic", kind}`.
- Every number is the server's. The app adds to `server`: `top`, `next` and `day: { open, done, left, here }`
  (`WorldDeedDay`, summed from the offers), and to `HX.reward`: `purse` and `hero: { level, had, need, to, have, toNeed }`.
  A part that is missing is left out.
- No trumpets: the fanfare is for achievements (`scripts/check_fanfare.py`).

## What a deed costs and pays (2026-12-26)

The server owns it: `backend/src/lib/game/world-deeds.ts`, `/api/world/deeds`, ECONOMY_RULES R20, numbers in
BALANCE_CONSTANTS (*Deeds Beyond the Wall*).

- **Gold and XP only**, once per place per UTC day per account. No gems, potions, scraps or gear.
- A go at a place that still pays costs its stamina (0, 5 or 10), win or lose. Once the place has paid, a go that
  day is free and pays nothing.
- A place opens at its level (the prototype's levels).
- **Nothing is sold inside the page in the game**: the hint for gold, the second try for stamina or gems and the
  ransom exist only in the standalone prototype (`SRV` in `core.js` switches them off).
- All of it is shut until the `world_deeds` feature flag is on for the account. While it is shut the app still opens
  the deed, for nothing, and both the card and the page say so.

The round trip:

1. `GET /api/world/deeds` when the map opens and after every deed: the card's button shows the stamina, the line
   under it what a clean win pays (`WorldDeedOffer`), or "Paid today", or the level the place opens at.
2. **Take it on** → `POST /api/world/deeds/start`: the server takes the stamina and opens a go (`WorldDeedGo`).
   Not enough stamina → the usual ribbon with Refill.
3. The page plays. Its result goes to `POST /api/world/deeds/finish` (`win`, `share` = the page's `mult`); the
   server bounds the share and pays. The call is safe to repeat and is asked twice before giving up.
4. The page's win card waits for the answer and shows what the server paid, nothing else (the prototype's own finds,
   such as fingers, scraps and notches, stay in the standalone prototype).
5. When the page closes, the pay flies from the figure on the spot's card into the hero's header
   (`OpenWorldView.bringHome`): the balance is written (`applyAuthoritativeRewardState`) in the same turn as the
   coins leave (`gain`), the XP goes to the medallion (`carry`). A level gained opens the usual level-up.

A game that shows gold while it is played shows the server's: the pot on the bridge is its share of the clean win
the app was told (`HX.SRV.gold`), in fives, and `deedPay` pays a banked win by the same sum, so the stage, the card
and the purse agree to the coin.

The app cannot be trusted with the result, and the server does not check it: the guard is the day's sum (R20).

## A round shown before the first go (2026-12-27)

Art, on the Standing Stones and the Pine Trail: "it is not clear how to play … show a first quick round, so the base of
the game is clear".

- The first time at a game a gauntlet plays it before the hero's eyes on a small board of its own, 7 to 15 seconds, with
  a line at the top saying what it does; then Play / Again. Skip is there from the start. Later: the book in the corner → Show me.
- `js/demo.js`. It is the game itself on a second `ctx` (`ctx.demo` = its level), so it cannot drift from the rules. It
  pays nothing, keeps nothing, sends nothing to the app, and its board never gives the day's answer away.
- A new game gets an entry in `HX.DEMO`; without one its rules sheet opens first, as before (the lantern, the rock).
- While the rules or the shown round lie over a game its clock stands (`ctx.pause` / `ctx.resume`).

Two games did not say why they would not end, and now do:

- **Pine Trail**: only a trail that ends on the last lantern wins, but the trail could run through it, fill 25 of 25 and
  get no win and no word (33 of the board's 44 full trails in order). The last lantern now lets nobody in until every
  other clearing is walked, looks different, and says so.
- **Standing Stones**: one tap stands a fighter, the next takes him off (the mark is gone). Ground where nobody may
  stand goes dark, a clash names its reason, and there is Restart.

## Another board every go (2026-12-27)

Art: "it is one and the same mini-game, the puzzles have one combination and not different ones". Five puzzles had one
board each, the bell asked the same three riddles, and the locks kept one code for good.

- **Decks**: Standing Stones, Pine Trail, Root Burrow, Lost Cart and Fallen Colossus have 40 boards each
  (`js/levels.js`, `HX.DECKS`), made and solved by `python3 scripts/deeds_levels.py`; `--check` solves them all again.
  Never write a board by hand. `HX.deal` hands out one a go and goes through the whole deck before a board comes back;
  what is left is kept on the device (`S.deck`). Restart keeps the board, a new go (also after a loss) brings another.
- **The bell**: three riddles out of twelve (`LIAR` in `data.js`), dealt the same way, the speakers in any order. So a
  `why` must not say who stands where, and exactly one of the three may be the liar under the rule.
- **Drowned Yard**: the paved half is moved along and turned over.
- **The pool and the wreck's chest** share one order. Every go at the pool shows a new one; repeated, it is what the
  chest is shut with and its first two strikes are set. Failed, the lock stays as it was. A chest that was opened is
  shut again with another order; one that was not keeps its order, so what was learnt is not lost.
- The rest (mill, Dry City, skull, wheel, ice, tower, shallows, poker, bridge) are left to chance, as before.

## The desk: one set of controls (2026-12-27)

Art: "can the controls be made by one logic, big and intuitive in all the games". Every game now stands at the same desk
at the bottom of the screen (`ctx.info`, `ctx.btn`, `ctx.zones`, `ctx.clear` in `core.js`; "the desk" in `main.css`):

1. **The numbers** on plates: what is counted, how much is left. No counter lives anywhere else (the candles, the skulls,
   the "Tries" ribbon and the bridge's pot moved here).
2. **The hint**: what to do now, one short sentence. A panel, not a plate: only what can be pressed looks like a button.
3. **The deeds**, 60 pt high (52 on a short screen), one word each, no captions under them:
   - main: ember, on the right, the widest. A held finger ("Hold") is a main button too;
   - help or stop: dark, on its left; take the loot and leave: gold, "Claim";
   - head / chest / legs: three equal iron plates with the sign and the word (`ctx.zones`).

A game played on the board has no third row; Restart (`opt.tool`) then stands left of the hint. Skip, the book and the way out
are always in the top right corner. The windows keep the same order: dark on the left, ember on the right.
A new game takes its buttons from `ctx.btn` / `ctx.zones` and never puts one into the scene.

How it stays straight (the same night, Art: "the text in the buttons is crooked … pixel-exact, on every iPhone"):

- **Letters are centred by their ink**, not by their line box: `--osw` and `--dsp` in `main.css` come from the fonts' own
  metrics. A plate has no wide borders and no negative margins; its art is drawn by `border-image-width`.
- Numbers are Oswald in both languages. Plates of one row are equal; the numbers' plates are always 148 × 62 (52 on a short phone).
- **The desk stands before the scene is measured** (`ctx.stand`), so a board takes exactly what is left. `fit(…, beside)` is
  given only the height of what else stands in the scene; no per-phone corrections.
- **Check after any change to the page**: `python3 scripts/check_deeds_layout.py` (needs playwright; not in CI). Nine iPhone
  sizes, both languages, every game: nothing spills or is cut, rows are even, ink is within 1 pt of the middle.

## The one place that is a fight (2026-12-26)

Art, on the Crossroads' own page with its own lanes: "there has to be a dice fight here, as in the arena;
everywhere in the game the fights are only that fight; except the last dragon and maybe the bosses for one or two
heroes, whose board will differ, but that is the next release."

So the Crossroads is no longer played on the page. Rules: `backend/src/lib/game/deed-duel.ts`.

1. **Fight** (the card's button at a place with `duel`) → `POST /api/world/deeds/start` as for any place: the
   stamina, whether the place still pays. The answer also names the hero who waits (`WorldDeedGo.rival`):
   somebody else's hero near the level, picked by the server.
2. The app pushes the arena's duel (`AppRoute.interactiveBattle`, `opponentType: .pvp`, `deedSessionId`):
   the curtain, the 3D table, the round's choice, the finale, all as in the arena. No stands: a place beyond
   the wall has no witnesses.
3. `/pvp/match/complete` settles the go with what the server saw and answers `source: "deed"`: the result card
   shows the place's gold and XP (a win, once a day), no rating, and Continue leads back to the map.

What it does not touch: rating, record, streaks, revenge, quests, the battle pass, loot, HP, wear. The one who
waited is never told. Leaving the fight loses the go and nothing more. While the flag keeps the deeds shut the
fight is fought for nothing. On a server older than this the go has no `rival` and the page plays it, as before.

A new place that is a fight needs `duel: true` in `WORLD_DEEDS` and its id in `WorldDeed.duels`; nothing else.
The page's own fight (`cross` in `Resources/Deeds`) stays in the bundle for the standalone prototype.

## Ten notches of difficulty (2026-12-27)

Art: "the mini-games must get harder, say ten levels". Every place but the Lantern and the Lone Rock has ten notches.

- **Climbing**: a win on the highest open notch opens the next, at most one a UTC day at a place, for the whole account, also when the place has already paid today. Any open notch may be picked on the place's card (`WorldNotchRow`). Nothing is ever taken away; after three losses in a row the page suggests a lower one. In the games where one takes a share and leaves (the Bridge, the Shore, the Sword, a draw at the Bones) the win must be worth half of the pay.
- **What a notch changes**: `js/notches.js`, one row a game, with the notch's own brief in its own numbers. The third notch is the game as it was before; a go without a notch (an older server, the shown round) plays that too. On the tenth something new comes in: pits among the Stones, fallen trunks on the Trail, crates in the Cart, rusty rivets, a jammed cell in the Mill, a number that lies at the Skull, green eyes in the cave, thin cracks on the Shore, a mark that moves at the Sword.
- **Boards**: the five puzzles have 16 boards a notch in `js/notch-levels.js`, made and solved by `scripts/deeds_levels.py` (about ten minutes). The odds of the rest were played through by a bot, not by people: the numbers are starting ones.
- **Where it is kept**: in the row of the win that opened it (`minigame_sessions.result.opened`), no table and no migration. Do not purge won goes of `world_deed`.
- **Pay**: +2% of gold a notch, ECONOMY_RULES R20.
- **The rules** (`js/rules.js`) name no number that a notch changes; the brief and the plates under the board do. The Book's pages show the third notch and say so.

## What it is not

- Not a wager: a go costs stamina at most. What the page calls the stake (the Bridge Camp) is a share of the pay
  that is still to come, never the hero's own gold. `review_information/notes.txt` says so to App Review: keep it true.
- The page promises nothing the game does not keep: in the app the lantern says nothing of an extra cache in the
  dungeons and the sword nothing of the Church's barrel (both are the standalone prototype's). What the pool shows
  of the wreck's lock does work: the page remembers it.
- The app's music keeps playing; the page adds its own effects and air.
- The page has no sound switch in the app: `HX_EMBED.silent` says whether the game's effects are off (`WorldDeedView`).

## Next

1. Rebuild the deeds natively, one by one, starting with the dice games. The Crossroads' duel is done (above).
2. A gold sink to go with the gold the deeds add (the hint for gold is the prototype's answer), then the other
   paid buttons, each with its own rule in ECONOMY_RULES.

The prototype's source of truth for rules and balance: project docs `OPEN_WORLD_*_2026-12-26` (claude.ai Project).
