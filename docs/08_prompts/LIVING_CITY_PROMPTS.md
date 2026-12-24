# The living city (2026-12-23)

Art for `LivingCityView`, the hub. Canvas: https://claude.ai/artifact/YBfvLvTQ6FBUrZXJ89pngF. Approved by Art 2026-12-23.
Model `nano_banana_3` (Higgsfield). Full prompts are stored with their jobs. Assets: `Assets.xcassets/LivingCity`.

| Asset | Job |
|---|---|
| `city-map` (21:9, 4K; stored 4096 × 1756) | `e75c8304-a0d7-4ea5-acbb-6e832d1f43aa` |
| `city-horizon` (mountains and the dead god) | `2e707110-af8d-40a9-bd00-0f317ddac438` |
| `city-atlas`: the people | `577e305f-2b6d-4b39-981d-0384f57b588f` |
| `city-atlas`: the moon and the clouds | `b09cf91d-8d93-41a2-b027-0f1c836668bc` |
| `city-mask`, `city-relief` | drawn in code from the painting |

- How it was made: a collage first (upload `836057b1-cf68-4c28-9630-6a350ac68e3a`) with the game's own buildings standing where they belong, the castle wall along the bottom and magenta for the sky; then one painting over the whole of it, with the open-world map (`44eb7bc7-e19a-42ea-9029-d84e77727aed`) as the style reference.
- `city-mask`: R = water, G = fire, B = toxic. `city-relief`: R = height, G = opaque (the sky is cut out), B = where water falls.
- Pictures with holes (`city-atlas`, `city-horizon`) are one JPEG twice: colour multiplied by alpha, then the alpha as grey. Pack with `python3 scripts/city_assets.py <folder with the cut pictures>`; it prints the table for `CityAtlas`.
