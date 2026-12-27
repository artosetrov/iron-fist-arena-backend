# World Deeds (prototype in the app)

Status: prototype, debug builds only. Added 2026-12-26.

## What it is

Every spot on the world map has its own small game ("deed"): a puzzle, a throw of the arena dice, a steady hand.
They were designed and tuned as a web prototype ("Beyond the Wall"). This slice puts that prototype into the app
as it is, so it can be played on a phone from the real map, before each deed is rebuilt natively.

- Entry: the spot card and the beast card on the world map get a **Take it on** button (`OpenWorldView.deedButton`).
- Screen: `WorldDeedView` (`Views/Dungeon/OpenWorld/WorldDeeds.swift`), a `WKWebView` over the map.
- Content: `Hexbound/Resources/Deeds/` (folder reference): the prototype page, its art, sounds and fonts.
  The page is told which spot to open and in which language (`window.HX_EMBED = { spot, lang }`) and tells the
  app when it is over (`webkit.messageHandlers.deed`: `{type: "close"}`,
  `{type: "result", spot, win, mult, loot: [{img, n}]}`; `loot` is what the result card shows, by picture name).
- Spot ids are `WorldSpot.art`, except `chest` → `wreck` and `dice` → `cross`.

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

## After a win (2026-12-26)

When the page closes after a win, what its result card showed flies from the figure on the spot's card into the
hero's header on the map (`OpenWorldView.bringHome`): gold and gems to their counters, XP and things to the medallion.
It is a picture: nothing is credited, so the numbers in the header do not move (`CurrencyFlightCenter.gain(…,
counted: false)`, `carry`). When the server owns the reward, credit it first and fly it with plain `gain`.

## What it is not

- **Nothing is paid or spent.** The numbers on the result card belong to the prototype. Rewards, stamina and
  daily limits are the server's to decide (see root `CLAUDE.md`, Repo Truths) and are not wired.
- Not in Release: `WorldDeed.isAvailable` is false outside `DEBUG`, and `Release.xcconfig` leaves the folder
  out of the bundle (`EXCLUDED_SOURCE_FILE_NAMES = Deeds`).
- The app's music keeps playing; the page adds its own effects and air.
- The page's sound switch does not follow the app's settings yet.

## Next

1. Rebuild the deeds natively, one by one, starting with the dice games (the duel table already exists).
2. Server contract: cost, daily limit, reward per deed; the app only shows the result.
3. The app's sound settings.

The prototype's source of truth for rules and balance: project docs `OPEN_WORLD_*_2026-12-26` (claude.ai Project).
