# Runaway Cart art: prompts and jobs (2026-12-24)

Six paintings for the Gold Mine's ride. Model `nano_banana_2_1`, 1:1, 2k; all approved on the first roll. Everything else in the scene (coin, gem, chest) is game art. Pack them with `python3 scripts/cart_ride_assets.py <dir>`.

| Raw | Subject | Reference | Key | Job |
|---|---|---|---|---|
| `wall.png` | seamless rock wall, front-on, thin gold veins | `bg-gold-mine` `57f32b96` | none | `940c4b98-3a3a-40ee-8455-c5290b9b609d` |
| `cart.png` | the side-view cart seen from behind and a little above, empty | `mine-cart-side-full` `6ed58fb0` | FF00FF | `6d75406b-e8ab-4cbf-9aa5-84b5267790a7` (edit of `d4d96a93-4be6-4616-9497-daa84c8ca812`) |
| `arch.png` | timber frame, front-on, two lit lanterns, empty opening | `bg-gold-mine` | FF00FF | `4daf917a-119f-47e5-8d7a-15fd25e7fc1a` |
| `track.png` | seamless railway from directly above, six sleepers | `bg-gold-mine` | none | `6d4b2722-399a-49bd-ab5a-30a93c0e976e` |
| `sheet-a.png` | 2 × 2: amethyst cluster, powder keg with skull and fuse, cracked boulder, gold nugget | `chest_godplate` `1c5bda93` | 00FF00 | `e08f4e6f-73f9-4dc8-9503-136f7789eaaa` |
| `sheet-b.png` | 2 × 2: cracked glowing wall, the same wall broken open, three gold bars, cave bat | `chest_godplate` | 00FF00 | `a4656636-788f-45b7-8dbf-65d4b13ab8e8` |

Exception to "no light in a PNG": the cracked wall and the lanterns carry their painted glow; the light they throw is the shader's.

The shader mirrors `cart-wall` and `cart-track` at their edges, so a seam cannot show.

## 2026-12-26: wheels along the rails

The first cart was painted from behind, but its wheels from the side, as if it rolled sideways (Art). `cart.png` is now an edit of that painting: "change only the wheels and the undercarriage", wheels edge-on with the flange inside, an axle between them; the body is unchanged. Not taken: `4f160ddf-654a-4fb3-b703-548dca584577` (wheels in front of the frame), `3a56c0a5-1f2c-41b0-8c8b-70bb4e4781b3` (the hook cut by the axle).

`CartRideScene.cartWidth` puts these wheels on the rails of `cart-track`: check the pair again when either picture changes.

## 2026-12-26: the ride's result is a reward card

Art: "in a normal modal with a picture of the cart". `CartRideResultView` is a `RewardCard(family: .mine)`; three carts for it, `nano_banana_2_1`, 1:1, 2k, key FF00FF, reference `6d75406b` (the cart itself), first roll. Ingest: `scripts/ingest_generated_sprite.py <raw> <name> --pt 280 --key FF00FF --out …/RewardArt`.

| Asset | Subject | Job |
|---|---|---|
| `reward-art-cart-full` | heaped with gold: hauled up | `c310ad9a-2364-44e9-889d-624ad543b8cc` |
| `reward-art-cart-tip` | on its side, the load spilled: she tipped | `db0d55ac-c368-48a0-a2dc-fe985e07385a` |
| `reward-art-cart-empty` | bare, a cobweb and a rat: nothing carried | `9485ac1d-ae0b-49a0-972b-d8c06a770a80` |
