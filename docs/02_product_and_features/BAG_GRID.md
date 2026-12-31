# The bag as a grid

*2026-12-31. Art: "I want things in the inventory to take a different number of slots, as in Diablo", and both the look and the pinch: "so that they buy slots and spend money". Prototype: the canvas "Сумка-сетка: вещи разного размера". Numbers: the simulation of the same day (project doc `INVENTORY_GRID_SIM_2026-12-31`).*

**Status: written, behind the server flag `bag_grid`, which is off.** Until the flag is opened for a player nothing in his game changes: his bag is the list of 28 slots it always was.

## What the player gets

- The bag is a board six cells wide. A thing takes as many cells as it is big.

  | Thing | Cells (wide x tall) |
  |---|---|
  | Ring, amulet, necklace, relic, a stack of potions or scrolls | 1 x 1 |
  | Belt | 2 x 1 |
  | Dagger, knife, fang, wand (`SHORT_WEAPON_CATALOG_IDS`) | 1 x 2 |
  | One-handed weapon | 1 x 3 |
  | Shield and other off-hand accessories, helmet, gloves, leggings, boots | 2 x 2 |
  | A pair of blades, a book, a bulwark (`WIDE_WEAPON_CATALOG_IDS`) | 2 x 2 |
  | Chest armour, two-handed weapon (`TWO_HANDED_CATALOG_IDS`) | 2 x 3 |

- He starts with 5 rows (30 cells) and buys rows 6 to 12 for gold: 2,000 / 3,000 / 4,500 / 6,500 / 9,000 / 12,000 / 16,000 (53,000 for all seven). Gold only.
- A held finger lifts a thing, the cells under it light green or red, it is dropped where the finger lets go. A tap opens its card, as before. **Sort** packs the bag tight, free.
- What he wears takes no cells.
- **A thing that found no room is not lost.** It lies "at his feet" (a strip over the bag) and the "No Room" window asks what to do with it:
  - the free cells only lie apart → **Repack and Take**, free;
  - else **Buy a Row**, and **Sell N Commons** when that alone frees enough (plain commons the shop sells, never upgraded, of no set, never a boss's trophy);
  - always **To the Chest**, or **Leave It for a Shard** (asked twice).
- While gear lies at his feet nothing new is bought, claimed or taken from the chest. Up to six drops may wait there; past that a drop is a shard, as a full bag always made it.

## Where the rules live

| What | Where |
|---|---|
| Sizes, fitting, packing, the price of a row | `backend/src/lib/game/bag-grid.ts` (no database) |
| Reading and writing the hero's bag, the routes' work | `backend/src/lib/game/bag.ts` |
| Numbers | `BAG` in `balance.ts` |
| Routes | `/api/inventory/bag/move`, `sort`, `row`, `sell-junk`, `leave` (`bag-http.ts` is their door) |
| Columns | `characters.bag_grid`, `bag_rows`; `equipment_inventory.bag_x`, `bag_y`; `consumable_inventory.bag_x`, `bag_y` (migration `20261231_bag_grid`) |
| The app | `Views/Inventory/BagGridView.swift`, `BagNoRoomWindow.swift`, `InventoryViewModel` (extension at the end), `Models/BagGrid.swift` |
| Frames of the bigger things | `Assets.xcassets/BagGrid`, cut from the one-cell slot frames by `scripts/bag_grid_assets.py` |

The app decides nothing about room: it draws what `GET /api/inventory` says and asks to move.

## Two kinds of hero

- **Off the grid** (`characters.bag_grid = false`): room is counted in things against `inventory_slots`, exactly as before. Every path that gives a hero a thing goes through `openBag`, which for him asks the one question it always asked.
- **On the grid**: room is cells. A thing with no cell is an `equipment_inventory` row with `bag_x` / `bag_y` null.

Only `GET /api/inventory` moves a hero: onto the grid when the flag is open for the user **and** the app sent `grid=1` (a build that can draw one); off it when the flag is shut. An older build on a second phone gets the list it always got and moves nobody. No flag is read inside a transaction: the paths that give things read `bag_grid` from the hero's own row.

## The first time on the grid

- Rows: 5, and 2 more for each old "+10 slots" he had bought (5,000 gold each).
- Everything he has is packed. If it needs more rows than that, he gets the rows it needs, for nothing: nothing of his is left out. Such a bag stays bigger than twelve rows and buys no more.
- The old "+10 slots" is not sold to a hero on the grid.

## Turning it on

1. Apply migration `20261231_bag_grid` to the database **before** the server and the admin are deployed (Prisma selects the new columns on every read of the three tables).
2. Deploy the server and the admin, ship a build of the app that has the grid.
3. Add the feature flag `bag_grid` (boolean, value true, active) with `targeting.userIds` = the testers. Everybody else stays off the grid.
4. To open it for everyone, drop the targeting. To shut it, set the flag inactive: each hero is taken off the grid on his next inventory read, his cells and rows kept for the day it opens again.

## Not done yet

- **The window right after a fight.** A drop that found no room carries `no_room: true`, but the result screens do not read it yet: the player meets the thing when he opens his bag.
- **Painted frames.** The frames of the bigger things are cut from the one-cell frames by a script. They can be painted properly later (the legendary's wings and laurel most of all).
- **Small pictures.** 127 item pictures are 128 px and are soft on a tile of 2 x 2 and more.
- **The chest** still counts things, not cells.
- **Russian.** The grid's words are in English only, like the rest of the hero's screen.
