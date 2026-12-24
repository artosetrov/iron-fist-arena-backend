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
