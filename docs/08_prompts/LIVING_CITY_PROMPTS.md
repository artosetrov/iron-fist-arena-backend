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

## The five places, close up (2026-12-26)

Art, on the hub: "where is the fountain when you tap it". A tap on a place now shows the thing itself over its line, as a resident is shown over his (`CitySpot.art`, `TalkPortrait`). Assets: `Assets.xcassets/LivingCity/city-spot-<id>`.
Model `nano_banana_3`, 2K, thinking high. Two references on every call: the place cut out of `city-map` (the hanged man: his cage out of `city-atlas`), so the picture is the thing that stands in the city, and `spot-cart` of the open world (`dc1e4384-068f-4a05-9d06-5e0a4fd2bb33`) as the style anchor. The style bible of `ART_STYLE_GUIDE.md` word for word, with the key colour swapped in.

| Asset | Spot | Ratio | Key | Job |
|---|---|---|---|---|
| `city-spot-fountain` | The Red Fountain | 1:1 | green | `89e7f723-b3f0-4299-b2cd-6d65010eac25` |
| `city-spot-hand` | Hand of the God | 3:4 | green | `20931192-bb6a-4287-ad3d-90b66449803c` |
| `city-spot-crane` | Hanged on the Crane | 3:4 | green | `9ac2db10-8294-4b66-8d86-2a49d6f802ae` |
| `city-spot-falls` | Under the Falls | 3:4 | magenta | `b67839aa-12b7-4da1-ae10-cf0a4bc6c376` |
| `city-spot-crater` | Bone Crater | 1:1 | green | `22c29c22-cf4a-4a91-8395-072e9b707231` |

- Head of every prompt: "Image 1 shows this very thing as it is painted in the game's city, small and from afar: keep its design, materials, colours and viewing angle; redraw it alone, close up and large, with more detail. Image 2 is a STYLE ANCHOR, an approved object from the same game: match its pen-and-ink technique, thick black outline weight, colouring and level of detail exactly; do not copy its subject." Then the bible with the subject, then what must not come along from the crop ("No market stalls, no barrels, no people") and the flat key sentence. Full prompts are stored with their jobs.
- What each one has to keep, because the city's talk hangs on it: the fountain runs with blood, not water, and a cup hangs on its chain; the hand has its thumb on the side the painting has it and **one finger bent**; the hanged man is the skeleton in the cage of `city-atlas`, a miner, pickaxe in hand; behind the falls something pale holds a gold crown; the crater holds losers and one skull in a laurel wreath.
- Green key for all but the falls: the fountain's blood and the crater's banner are too near magenta. No grass in the prompts for the same reason.
- Ingest: `python3 scripts/ingest_generated_sprite.py <raw.png> city-spot-<id> --pt 240 --key 00FF00 --out Hexbound/Hexbound/Resources/Assets.xcassets/LivingCity` (`FF00FF` for the falls). Shown 176 pt tall.
- The crane's post runs off the lower edge of its picture: `CitySpot.isCutBelow`, the picture melts there. The other four stand whole on their own ground.
- First roll of all five was taken; no rejects.
