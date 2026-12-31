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

## The walkers' steps (2026-12-31)

Art, on the hub: "more projections for the NPCs in the city, they are flat now". Each of the seven was one picture that slid along its road and was mirrored. Now each has painted steps: four from the side, four from the front, and the thief four from behind (`CityAtlas.steps`). Approved by Art on the thief's sample the same day ("да супер, делай других").
Model `nano_banana_3`, 4:1, 2K, thinking high, one strip of four steps a call, 0.75 credits each. One reference on every call: the walker himself cut out of `city-atlas`, four times enlarged, on the key colour.

| Walker | Key | From the side | Front | Back |
|---|---|---|---|---|
| `doctor` | green | `aff9d5d2-2d8a-4770-ad92-b33a910d39e6` | `bc856c85-97e0-4d79-8234-906024fd1320` | |
| `thief` | magenta | `2b77d769-9a09-4d4f-bfe6-50b07ed247ad` | `46d3d065-3a9e-4c0e-9f46-5855a9bed89a` | `404595d6-2147-44fc-8ca5-cf441ce6f653` |
| `rat` | green | `a1b2009f-f2b8-4327-a413-dc245f88c42a` (a run) | | |
| `knight` | green | `c92210db-4949-44a1-90eb-6c422cdcab2d` | `8ed9d89d-4eba-4fe0-85a5-334fc6613fb3` | |
| `digger` | magenta | `33f5ce9e-9477-4d44-bb97-f9b0207a0405` | `814426d4-0859-42bf-bc37-798acd8a4811` | |
| `butcher` | green | `aae5f5af-417c-476e-9051-e93fbaad7ec6` | `938ad7ec-2b4d-49c7-bbac-cfadc964b467` | |
| `cultist` | green | `c97aef67-db1f-4307-9335-8f196462eb5c` | `08fcf26a-13ea-4771-a536-403a565dac9f` | |

- Head of every prompt: "Image 1 shows this very character as he is painted in the game: keep his design, proportions, face, clothes, colours and props exactly, and match its pen-and-ink technique, thick black outline weight, colouring and level of detail exactly. Redraw him as a SPRITE STRIP: the same single character FOUR times in one row, four frames of one walk cycle, each frame alone in its own equal quarter of the picture, all four the same size, feet on the same ground line, wide empty gaps between frames, nothing overlapping." Then the view ("strictly from the SIDE, in profile, walking to the RIGHT" / "straight from the FRONT, he walks TOWARD the viewer… seen slightly from above as in an isometric town" / "straight from BEHIND… his face is NOT seen") and the four frames leg by leg, then the style bible word for word with the key colour swapped in, then "no ground, no frame lines, no numbers, no borders between the frames". Full prompts are stored with their jobs.
- What has to be said twice: a thing on a belt or in a hand "in EVERY frame, in the same place in all four" (the thief's first back strip, `868dc463-4022-4eda-8856-29404cc71b31`, lost his dagger in two frames of four and was rolled again); the knight's peg leg "the same leg in all four frames"; from the front the cart stands between the collector and us.
- Green key for whoever carries blood or purple, magenta for the green and olive ones.
- Only the thief's road leads away from us, so only he has a back. The rat runs along the wall and has its side alone. A new road steeper than 45 degrees up the picture needs that walker's back strip.
- Cut and pack: `python3 scripts/city_walker_frames.py <raw strips> <cut pictures>` (strips named `<id>-s.png`, `-f`, `-b`; it keys them, cuts the four steps, brings them to the atlas's size and notes the body's middle and the soles), then `python3 scripts/city_assets.py <cut pictures>`; paste the printed table into `CityAtlas` and the page's size into `atlasSize` of `City.metal`. The folder of cut pictures also needs `moon.png`, `cloud1-5.png` and `a-cage.png`; they can be taken back out of `city-atlas` itself (colour on the left, alpha on the right).
- The atlas grew from 2048 x 1408 to 4096 x 1472 px, about 13 MB more of texture while the hub is up. The steps are 200 px tall at most (the single pictures were 230): the screen asks for about 170 at rest.
- The lantern's own light is painted on the gravedigger's front strip; the glow around it is still the code's.
