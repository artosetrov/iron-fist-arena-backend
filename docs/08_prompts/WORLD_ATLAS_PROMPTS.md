# The map of the whole world (2026-12-27)

Art for `WorldAtlasView`, over the hub and the open world. Canvas: https://claude.ai/artifact/Kxmg5QpVDzwdKXJTPzXhoU ("Hexbound: карта мира и плашка места"), approved by Art 2026-12-27 ("Делай").
Model `nano_banana_3` (Higgsfield), 9:16, 4K. Full prompts are stored with their jobs. Assets: `Assets.xcassets/OpenWorld/atlas-*`.

**What it is.** Art asked for the map "fouler, more horrible, atmospheric and true to the lore". It is drawn on the flayed skin of one of the First, and he still screams (his yes, the same day). The game never says so: the Book only hints (`the-map-nobody-drew`).

| Part | Job |
|---|---|
| The first map, on black | `201cb7d9-595d-4c65-ada1-4aa811847837` |
| The sea and the details | `a6e11c75-0ecc-4827-9333-045757c873b7`, `e43846d5-f3ca-4503-8f24-ee786ad250eb` |
| The sea past the edges | `52a2e107-5665-4d72-83f8-4354794a8064` |
| Height | `78705916-0e64-477b-84f1-97fc92d9602e` |
| Rot, first pass (reference for the next two) | `c13aa871-822f-4ea9-9c82-a79bc205f94c`, `50f827a4-4e27-4c0f-8b5b-5d09da1f0fb0` |
| Body horror: the crystals of the final map | `fae24458-477e-4686-a9fc-d2646395de8e` |
| Body horror, bloodier | `3dcde417-bc3c-41bf-9630-efd4a7e94f8d` |
| **The final map**: sea, lands, eye under the water | `f065b445-bd9e-4493-a6e7-8ac08ce9c401` |
| The final map: torn edges of the hide, the mouth | `36970579-fb7f-49ef-a8e5-2d1f8e3d4499` |

- One pass never went far enough: the model keeps a map tidy. Three edits, each on the last one, with the layout pinned ("every land keeps its place, outline and size").
- The parts were aligned to the first map (under a pixel) and blended; the great eye and four eyes in the hide were enlarged and cloned in.
- Data sets, packed by `scripts/world_atlas_assets.py`: `atlas-map` the painting; `atlas-ground` R closed lands, G height, B hide; `atlas-water` R open sea without what floats in it, G all water, B blood; `atlas-glow` R fire, G crystals. **A new painting needs all four, the eyes and the mouth in `WorldAtlas.metal`, and the numbers in `WorldAtlas`.**
