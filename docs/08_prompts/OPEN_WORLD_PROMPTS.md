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

## Whoever walks there, and what lies about (2026-12-28)

Prototype: https://claude.ai/artifact/XqsLaneG6qzM4tvqBcqNCq. Approved by Art 2026-12-28. Model `nano_banana_3`, 2K, reference `577e305f-2b6d-4b39-981d-0384f57b588f`. Full prompts are stored with their jobs.
Cut into strips, then packed by `python3 scripts/world_folk_assets.py <strips> <portraits>`: `world-folk` (every frame, 3 px per world unit) and `Folk/folk-<id>` (portraits at 3x, data sets).

| Who | From the side | Front and back |
|---|---|---|
| `dog` | `26236304-29e4-419d-b4ce-be49e6f46736` | `9d6f5f23-2d3d-42cf-9c9a-15e376e3fc15` |
| `leg` | `2cbd52b4-c5da-47b3-93ee-b40be6741db1` | `b9d8d308-7170-41d5-9679-b425913b4ffd` |
| `dead` | `b2b0e1e5-5570-4434-8366-7fcafaa0fcd4` | `8f117f74-4b60-4c74-861f-7b9bdd539785` |
| `stump` | `f095cf59-35ba-4729-881a-f467f95c31f6` | `cc4f803b-82e5-479e-bbad-d07b9718c2c0` |
| `miner` | `e808af5d-e20d-4838-bbf2-831dcedbd57d` | `11fc7323-3074-46e9-85cd-28fbc7bcb875` |
| `pilgrim` | `aace8438-2d06-49b6-8426-ff714f374459` | `b987ad9b-ac78-4c68-90c2-0a707a728997` |
| `beetle` | `83826644-261a-404c-b8c9-ccc82ac36377` | `2a07d3ca-22f1-43b1-8eca-4221b1ad83da` |
| `thawed` | `c55cdc2a-47fc-4d14-bddb-12ac5824b663` | `8fb0116e-b1b2-40ec-b046-a78757e70d79` |
| `crab` | `5c8773e7-c3bb-4db7-bb49-0dbe803a2892` | `a8fb8bba-1727-4d88-8155-4469859b1a9b` |
| `shadow` | `7aed04a3-fa9e-40d5-868b-aded37973040` | `b01f0997-2c18-4e37-aca1-b5f4e5431800` |
| `cart` | `97674319-7708-4b83-8aed-141e24691b52` | `987deb3a-0e47-45c7-b5b8-da4f2f01c0e5`, diagonals `07ef7c39-432e-4970-9f01-f5c87d85a654` |
| `shaving` | `c352f08b-1fd4-4077-8407-4e98ab53f116` | `8b727768-37b1-47ea-a95e-7bd97ee62514` |
| `crow` | the game's `arrival-crow-1…4` | `c6e014b1-140f-4ed6-b6cc-df79d43a390a` |
| `deep` | `cbd284c1-811e-47ab-a340-b780bd90cdeb` | does not walk |
| finds: hand, husk, bag, jar, nest | `99652b5e-e9e6-4e8b-960c-15a863488401` | |
| finds: ice, slag, box, ears, clam | `cc536abb-a545-4b14-bf5c-b17218213789` | |

### Three-quarter views for everybody (2026-12-31)

Art: "and in the open world too" (more projections, as for the city's walkers the same day). Until then only the king's barrel had `-df` and `-db`. Model `nano_banana_3`, 4:1, 2K, thinking high, 0.75 credits a strip, first roll of all 24 taken. Two references a call, by job id: the walker's side strip and his front and back (the crow: front and back alone).

| Who | `-df`, towards us and to the right | `-db`, away and to the right |
|---|---|---|
| `dog` | `e0c71345-ceb4-47b7-9c77-fe2bb5c2d989` | `064e1903-e993-49d9-85c1-d83e919220d6` |
| `leg` | `8c5805d4-822a-4bf5-8fa8-4147ac6f7bf2` | `12c59c29-42b4-4505-920e-7eb62ad685f4` |
| `dead` | `015dc93f-0bf6-4909-88c3-143d86fdb16a` | `690ba7f3-99e5-4a85-b677-06e022f90d15` |
| `stump` | `e6e32d8d-6408-41aa-a80e-56248564c381` | `b719e73b-9146-4511-b50f-676422a8a6f9` |
| `miner` | `9aa626fe-17d7-4960-bf69-0c7d3e788002` | `a25fdc95-a39f-4aa2-9b50-7bfe1983c1fc` |
| `pilgrim` | `72e520a0-fb1e-41e5-87b3-6185ffdad376` | `3c80d4aa-3a7b-4a9b-9eb4-368e6d4762be` |
| `beetle` | `d115d813-b307-4abd-926f-e0adc179fedb` | `0586e0e4-c4c7-4058-8597-fb4be8c5af8d` |
| `thawed` | `88fe618e-80f3-48a8-92bb-512cc79d505e` | `86a8ecaf-6b38-4635-8e76-bd829d274ce1` |
| `crab` | `a777ba86-1cd6-4c04-82de-2e0a5a4397cb` | `cc20eb9b-ed81-44b4-8e51-67e63adadaf2` |
| `shadow` | `64d5e702-b31f-4a39-bf59-86574b3a3a02` | `e2d3d567-5b32-4a93-9665-7357322bdd2a` |
| `shaving` | `055baaaf-d13a-4961-93ff-0856d423f8e6` | `f1444dea-a18d-4ef0-a701-50c288580e34` |
| `crow` | `60380019-1601-48da-be92-ab608854ced6` | `92a39ea3-1f3c-452c-9449-c154c0f760f9` |

- Head of the prompt: "Image 1 is a sprite strip of this very creature as it is painted in the game, seen from the side: keep its design… Image 2 shows the same creature from the front and from behind: use it for what the side does not show. Redraw it as a new SPRITE STRIP: the same single creature FOUR times in one row, four frames of one walk cycle…", then "VIEW: THREE-QUARTER FRONT, seen slightly from above as on an isometric map: it walks toward the viewer and to the RIGHT, down and to the right across the picture… halfway between the side view and the front view; the same angle in all four frames" (BACK: "away from the viewer and to the RIGHT, up and to the right"), the frames one by one, the style bible word for word. Magenta key, green for the outline.
- One plain cycle a strip, no tricks: "its mouth is shut" (the snag), "free of any block of ice" (the thawed one), "upright, never bowing" and "an unlit candle stub" (the pilgrim: the flame is the code's), "whole, never fallen apart" (the shavings). The leg: stands, crouches, in the air, lands, the order its hop is played in.
- Added to the page by `python3 scripts/world_folk_add_strips.py <raw strips>` (names `<id>-df.png`, `<id>-db.png`), then `python3 scripts/world_folk_anchors.py` for their anchors. The page grew from 2240 to 3232 px in height, about 8 MB more of texture while the map is up.
- Small slips left in: the snag's eye shows in its `-df` strip; the thawed one drags a lump of ice on one foot in `-db` and not in `-df`.

## The omen's shadow (2026-12-26)

`open-world-shadow`: the shadow He Who Remembers throws over the land when a storm's lightning shows him (`Omen`). A stencil, black on white, 9:16, 2K, `nano_banana_3`. Not a painted asset: the game never shows it, the shader only keeps the lightning's light out of it, so the style bible and the fixed light sentence do not ride on these calls.

| What | Job |
|---|---|
| **in the game**: he leans over and reaches down | `8aaa6704-fc5f-427a-8475-2cd83eee1dac` |
| spare: the same pose, standing taller | `40e1b0e7-385a-4e07-9a1c-6de644a16353` |
| spare: crawling over the edge of the world | `229dccb1-5cb3-4da9-8fd8-f5fa84c41579`, `ed171763-724c-4b34-ba6d-ce299a745281` |
| turned down by Art ("a template skeleton; cooler, scarier, more detail") | `65dc844b-0fe4-4a6f-98e4-f7599f8b89cc`, `dc420519-1d7b-4aa7-8eed-44ce4406c1b8` |

- Made by `python3 scripts/world_shadow_asset.py <master.png>`: white where the shadow lies, hairlines inside the bones closed, a soft edge, 768 × 1365.
- What the prompt asks for, and what a new stencil has to keep: a gaunt colossus that is not an anatomy chart; a cracked skull with one eye open (a hole the light comes through) and saws stuck in it; ribs sawn to stumps; chains, hooks, ropes, a ladder and hanged men the size of ants hanging from him; **the right arm a splintered stump, the left hand whole** with fingers too long. The last one is the secret the city's talk hangs on.
- The first prompt named "a skeleton giant" and attached the hub's horizon as a reference: it came back as an anatomy poster with its hands up. The words "not an anatomy chart", the pose and the things hanging from him did the work; the reference was dropped.

## The windows of the places (2026-12-27)

Behind the thing on a place's card. Canvas: https://claude.ai/artifact/YVjeQVPvoue6S5jVzW5Dtt. Model `nano_banana_3`, 16:9, 2K.
Cut with `python3 scripts/world_spot_windows.py <masters>`, masters named by the spot's art. Full prompts are stored with their jobs.

| Asset | Job |
|---|---|
| `spot-window-bell` | `4a0e7c19-f1ef-485b-b0f0-0aca0a1348ec` |
| `spot-window-bones` | `6a73809d-dfc9-4e62-8781-70122cfbe7fa` |
| `spot-window-burrow` | `d1735ddc-8d36-482f-a89c-028f9a312355` |
| `spot-window-camp` | `9d51557e-864d-4922-b291-88ed72a57a5d` |
| `spot-window-cart` | `e44a0762-e7a6-4083-a12f-e052996ba319` |
| `spot-window-chest` | `0eb51131-7a3f-40f5-b604-d51be356987d` |
| `spot-window-colossus` | `c9616a5c-07c1-4b34-a1bc-0a38905e847d` |
| `spot-window-dice` | `03b07e32-6f5b-4de7-8b2d-f6426df09a27` |
| `spot-window-gallery` | `2712488b-04fc-4543-af28-1ff6767a3948` |
| `spot-window-graves` | `9cff0197-2a0a-4859-b5b4-c444f8fa70f3` |
| `spot-window-ice` | `dfdc3c4d-b2cd-4219-b9bc-7ce241d685d6` |
| `spot-window-lantern` | `e608b4a7-47f2-4805-aa85-0374fc53ced4` |
| `spot-window-mill` | `78229e69-c456-4f17-a497-8ecf3fa33592` |
| `spot-window-pines` | `487c7c53-c48f-444f-ad13-343b414150d4` |
| `spot-window-pool` | `2eb4510f-d6a7-4030-a69d-a6964cc4ee91` |
| `spot-window-rock` | `9d87146a-41e1-49da-bfd8-b6408ae30104` |
| `spot-window-shallows` | `6f15bbe3-4727-4321-a5cd-f00eea3abab0` |
| `spot-window-shore` | `2c3ce5cf-0833-407c-bd41-74efb5dd9d05` |
| `spot-window-skull` | `8cda30ff-0b52-4335-b7bb-b454460d856b` |
| `spot-window-stones` | `648dccde-5718-4a00-92cf-5d8e6ea22ebb` |
| `spot-window-sword` | `7eb93138-8ddf-4704-8ee2-32b2a4ee0759` |
| `spot-window-tower` | `37074857-f51b-455c-901c-0a219d340fcd` |
| `spot-window-wheel` | `72ece3e4-5a5d-4d62-b5fc-07cee7e967b8` |

- Two references on every call: the tower's window (the approved one: framing and emptiness) and the place's own backdrop from the deeds page (mood and colours). The tower's had only the backdrop.
- **The place without its thing.** The thing is `spot-<art>` in front of the window, so the prompt names it as absent. The left and the middle stay low and empty for it; what goes on there is on the right third, about 74 % across.
- `world-chain` and `world-chain-hot` are `lair-chain` on its side, the hot one recoloured; `spot-tower-cold` is the tower with its torch cut out; `spot-tower-eyes` are the bosses' eyes in the dragon's violet. All made by the script.
