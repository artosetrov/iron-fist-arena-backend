# Living mine: art

Higgsfield, 26.12.2026. Prototype: artifact "Hexbound — живая шахта".

| What | Model | Job |
|---|---|---|
| Cut through the mountain, first layout | nano_banana_2_1 | `cbd68788-bd59-4daf-8abd-edd125d7da54` |
| The same in the hub's palette | nano_banana_2_1 | `60bfe685-90f0-407a-84fd-6e9261abf8e1` |
| Surface as on the city map (hut, black rock, crane) | nano_banana_2_1 | `451a6557-9cd9-48b7-956a-fe0712ac4f48` |
| Filth and lore, the base in the game | nano_banana_2_1 | `e1b162b7-55b6-4793-9143-36ce560a7789` |
| Filth and lore, shaft + forge + bricked-up shift | nano_banana_2_1 | `7a6cb97b-afe7-4456-a767-33a7c8549573` |
| Orc miner, four poses, key FF00FF | nano_banana_2_1 | `59e94a38-9309-49d6-bcb2-dd0acbd0c858` |
| Boards, cage, bat x2, key FF00FF | nano_banana_2_1 | `ad4f7d7d-2ab4-4193-9d9b-be171efb0366` |

Carts, rail, chests and coin are the game's own (`GoldMine/`, `Descent/rush2-fx-coin`).

## How the painting is put together

1. The surface repaint drifts up to 33 units from the first layout: it is stretched back by a table of
   measured offsets, so every coordinate stays.
2. Graded to the city map's dirty brown; amethyst and water are kept.
3. That picture is the reference of the filth pass. Two results share its layout to a pixel: the shaft, the
   forge and the brickwork come from the second, the rest from the first.
4. `mine-mask`: lava, lamps, water, crystals and blue veins by colour inside their boxes.

## Prompt of the filth pass (short)

"Repaint image 1 ... MUCH grimmer, filthier and more repulsive. The LAYOUT IS LOCKED ... Same hand-drawn ink
line and hatching as image 2, muted dirty colours, heavier blacks. Rock like wet rotten meat, black mould ...
A luminous BLUE got into all water: thin veins run through the rock like blood vessels, thicker towards the
bottom ... No text, no letters, no frame, no blur, no living people in the caves." Reference 2 is the quarry
cut out of `city-map`.

Then: `python3 scripts/living_mine_assets.py <dir>`.
