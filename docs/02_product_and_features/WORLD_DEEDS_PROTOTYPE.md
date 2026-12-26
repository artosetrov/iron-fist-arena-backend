# World Deeds (prototype in the app)

Status: prototype, debug builds only. Added 2026-12-26.

## What it is

Every spot on the world map has its own small game ("deed"): a puzzle, a throw of the arena dice, a steady hand.
They were designed and tuned as a web prototype ("Beyond the Wall"). This slice puts that prototype into the app
as it is, so it can be played on a phone from the real map, before each deed is rebuilt natively.

- Entry: the spot card and the beast card on the world map get a **Take it on** button (`OpenWorldView.deedButton`).
- Screen: `WorldDeedView` (`Views/Dungeon/OpenWorld/WorldDeeds.swift`), a `WKWebView` over the map.
- Content: `Hexbound/Resources/Deeds/` (folder reference): the prototype page, its art, sounds and fonts.
  The page is told which spot to open (`window.HX_EMBED = { spot }`) and tells the app when it is over
  (`webkit.messageHandlers.deed`: `{type: "close"}`, `{type: "result", spot, win, mult}`).
- Spot ids are `WorldSpot.art`, except `chest` → `wreck` and `dice` → `cross`.

## What it is not

- **Nothing is paid or spent.** The numbers on the result card belong to the prototype. Rewards, stamina and
  daily limits are the server's to decide (see root `CLAUDE.md`, Repo Truths) and are not wired.
- Not in Release: `WorldDeed.isAvailable` is false outside `DEBUG`, and `Release.xcconfig` leaves the folder
  out of the bundle (`EXCLUDED_SOURCE_FILE_NAMES = Deeds`).
- Texts are Russian only. The app's music keeps playing; the page adds its own effects and air.
- The page's sound switch does not follow the app's settings yet.

## Next

1. Rebuild the deeds natively, one by one, starting with the dice games (the duel table already exists).
2. Server contract: cost, daily limit, reward per deed; the app only shows the result.
3. English texts; the app's sound settings.

The prototype's source of truth for rules and balance: project docs `OPEN_WORLD_*_2026-12-26` (claude.ai Project).
