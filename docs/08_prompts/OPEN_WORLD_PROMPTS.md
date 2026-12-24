# The open world (2026-12-23)

Art for `OpenWorldView`. Canvas: https://claude.ai/artifact/XcnggsgJnGHfsuBQGWfk4G. Approved by Art 2026-12-23.
Model `nano_banana_3` (Higgsfield), 3:4. Full prompts are stored with their jobs. Assets: `Assets.xcassets/OpenWorld`.

| Asset | Job |
|---|---|
| `open-world-map` (4K, 3504 × 4672, JPEG data set) | `44eb7bc7-e19a-42ea-9029-d84e77727aed` |
| its base, before the dragon's cave was painted in (2K) | `e5201f32-6318-4fec-9546-726128e527a5` |
| spare: another corner for the dragon, a whirl of magic (4K) | `89f14aeb-21d5-4919-8b87-8f773ce9eeb0` |
| spare: another land (2K) | `c809cd39-c827-46eb-a959-3c5a488024b7` |
| `icon-city` (magenta key) | `23e00ee0-1fcc-404b-bb97-cd46798330e7` |
| `open-world-mask`, `open-world-relief` | drawn in code from the painting |

- How it was made: a collage first (Art's sketch, with the game's own buildings standing where they belong), then one painting over the whole of it, then an edit of the corner. One picture, so there are no seams and one light.
- `open-world-mask`: R = water, G = lava, B = purple. Found by colour inside hand-drawn areas, then blurred.
- `open-world-relief`: R = height (hills for the parallax), G = where water falls. Hand-placed.
- They are data sets, not image sets: `WorldRenderer` reads the bytes itself, so there is no second decoded copy in `UIImage`'s cache.
- A new painting needs a new mask and relief, and new points in `WorldMap` and `WorldLife.fires`.

## The card and the markers (2026-12-24)

Canvas: https://claude.ai/artifact/YBjMSmmKojT9T3UFaRnYDc. Approved by Art 2026-12-24. Model `nano_banana_3`.
Cut with `python3 scripts/world_point_assets.py <masters>`; masters are the raw PNGs under the names below.

| Master | Asset | Job | Key |
|---|---|---|---|
| `dragon` | `world-dragon`, `world-dragon-face` (reference: the lair's awake dragon) | `d2c52513-f578-499b-9437-7dcf672c203d` | green |
| `cart` | `spot-cart` | `dc1e4384-068f-4a05-9d06-5e0a4fd2bb33` | green |
| `sword` | `spot-sword` | `575b3a4b-0f8c-4e47-9f4d-87733762c260` | green |
| `stones` | `spot-stones` | `09187fd4-c8b1-4439-855c-cce55010bf32` | magenta |
| `rock` | `spot-rock` | `eddf0e22-2705-4449-b011-25c74c426998` | magenta |
| `sheet-a` (4K, 3 × 3) | colossus, bones, mill / camp, tower, pines / skull, bell, wheel | `34e8004d-f72d-4be3-8300-64207f26b345` | magenta |
| `sheet-b` (4K, 3 × 3) | ice, graves, shallows / pool, lantern, dice / shore, gallery, burrow | `6c26b933-a2c4-4bcd-9ad8-88af306c5136` | magenta |

- Every thing has two sets: `spot-<art>` for the card, `spot-icon-<art>` for the marker. The wreck uses the Descent's chest.
- `spot-pin` is the kit's `fk-seal-frame` with a dark bed; `world-window-<dungeon>` are cut from `bg-pit-<dungeon>`; `open-world-blur` is the painting out of focus. All made by the script.
