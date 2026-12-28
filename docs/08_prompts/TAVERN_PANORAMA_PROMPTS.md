# The tavern: art

The hall of the tavern and the hero's room over it (`Views/Minigames/Tavern/`, `TavernDetailView`). Higgsfield, `nano_banana_3`,
27.12.2026, from the prototype Art approved. Replaces the 9:16 `bg-tavern` of `TAVERN_INTERIOR_PROMPTS.md`; the icons and
busts there stay.

The originals are not in the repository. Fetch them by job, name them as in the table (`<name>.png`), then:

```bash
python3 scripts/tavern_assets.py <dir>
```

It writes `Assets.xcassets/Tavern`, the card backdrop `bg-tavern` and the two round faces, and prints the places of the cut
pieces for `TavernMap`.

| Name | What | Job |
|---|---|---|
| `hall` | The panorama, 4672 x 3504, everybody and everything painted in | `7a3b5ae6-650c-4374-aa26-b498b7ce42b0` |
| `osric-leg` | His left leg ends under the knee | `7bba901b-e65b-486c-acb0-cb8f88ceb7a2` |
| `candle` | The candle on the bar | `e0cc21a3-f122-40d8-a88a-df8d4c6896f0` |
| `plate-grotmund` | The bar without his hand and rag | `5b2d0f90-584a-47e6-a2e8-a13b42c9ccb3` |
| `plate-osric` | The hearth without the raised tankard | `af81c1f9-28a4-40fc-8f67-d79b2488f2e2` |
| `thief-and-rat` | The thief on his crate, the rat on the box of stones | `32f12332-a18c-452c-acf2-cd2919bdb1a2` |
| `mort` | Mort on the stairs, his box, the helmet on the post | `0d42bcb2-a541-4793-a2a7-8b6a376b40dc` |
| `portrait-and-tapestry` | The late king, the tapestry | `354f5e7d-1291-458f-aa56-d5b5ba91df76` |
| `chalk-hand` | The hand in chalk | `07b4b910-6069-4534-8abc-4fb0a7d0e6cc` |
| `blink-gretta` | Eyes shut | `401b5f53-de0e-4801-a55b-e337e50f3c1b` |
| `blink-thorgul` | Eyes shut | `cf5d3485-c51f-4338-a171-e6c2f07c3724` |
| `blink-osric` | Eyes shut | `18d9f9b3-160c-47be-8e56-7a5c5c592398` |
| `blink-thief` | Eyes shut | `4ceb5e41-ffa9-4dcd-9d0e-beddaae6dfa8` |
| `blink-mort` | Eyes shut | `c85b8171-92db-406b-8f33-895e96e4477c` |
| `room-1-sand` | The garret, the mannequin in rags, 1530 x 2720 | `c811874b-1b30-4fd7-8b70-c5f5784089f7` |
| `room-2-sand` | The room, the mannequin in rags, 1530 x 2720 | `cc8ef9aa-b19c-44b6-83be-07f468714643` |
| `room-3-sand` | The large room, the mannequin in rags, 1530 x 2720 | `8adc35a2-ccbe-43c7-8578-1c5a09dbfb2c` |
| `room-4-sand` | The upper chambers, the mannequin in rags, 1530 x 2720 | `40d2d750-4d6a-40fa-9f92-aef9befed0a1` |
| `room-1-city` | The same room, the mannequin in an arena fighter's kit | `0ec8a3a2-145d-4b88-bd7f-a155b484be70` |
| `room-1-rot` | The same room, the mannequin in the Rot set | `1b1a8e62-da12-44e2-af6b-c2194534e261` |
| `room-1-frost` | The same room, the mannequin in the Frost set | `8abdd6fb-7dca-46aa-8d04-b367ebb794e8` |
| `room-1-eclipse` | The same room, the mannequin in the Eclipse set | `ad26ffc1-da3b-41ab-95a7-fa6d00c138f8` |
| `room-2-city` | The same room, the mannequin in an arena fighter's kit | `4c37c53f-9a6d-44ba-a2d4-73ab841ad580` |
| `room-2-rot` | The same room, the mannequin in the Rot set | `e6d0da56-4e2f-499e-ad01-1448cdb396a2` |
| `room-2-frost` | The same room, the mannequin in the Frost set | `7367a6d2-e36b-4850-abfb-90df7023dbbf` |
| `room-2-eclipse` | The same room, the mannequin in the Eclipse set | `ea31f57e-5fad-4d8c-9ba7-4531fa0a0067` |
| `room-3-city` | The same room, the mannequin in an arena fighter's kit | `706fea2b-6a25-4be7-924a-1817ee9c9e8b` |
| `room-3-rot` | The same room, the mannequin in the Rot set | `9bc896a3-bfd8-4a15-8e3e-922a7587f700` |
| `room-3-frost` | The same room, the mannequin in the Frost set | `dc202fa4-1100-4b2e-8436-8a3e2f74746e` |
| `room-3-eclipse` | The same room, the mannequin in the Eclipse set | `19fe53d8-c216-402e-8f92-c6fb9f3e6a67` |
| `room-4-city` | The same room, the mannequin in an arena fighter's kit | `ec674e51-af74-4484-95cc-52141a2379a3` |
| `room-4-rot` | The same room, the mannequin in the Rot set | `d74c7dbe-f6ee-4fb9-847f-2ed8df9a079d` |
| `room-4-frost` | The same room, the mannequin in the Frost set | `4244d711-f2b0-44f9-b60a-9a805eafc6ac` |
| `room-4-eclipse` | The same room, the mannequin in the Eclipse set | `37134936-a00e-4ede-836f-1754d68a9e5a` |

Not in the game yet, for the trophy board of the large room: empty `3c87441d-2972-4a45-a6f8-327628118f5c`, with eleven trophies
`d611a9a2-a3c5-4b27-a2a6-550b342e7c99`.

## How the painting is put together

1. The hall is painted once, whole. Everything after that is a masked edit of a crop. Its colours are brought back to the
   painting's, measured on a ring around the mask, and it is laid in with a soft edge, so nothing outside the mask moves.
2. What moves is cut out: Osric's arm with the tankard, Grotmund's hand with the rag. The hall gets the plate painted without
   them. Five pairs of eyelids lie on the same page.
3. Light is not painted: no halo, no cone, the flames flat ink. The shader (`PaintedPlace.metal`) darkens the painting and adds the
   hearth, the candles, the lantern and the windows. The chandelier's candles were painted unlit: their flames are the shader's.
4. A room is one painting. The four other dresses of the mannequin are masked edits of it: only that rectangle ships
   (`tavern-dress-1…4`), never the whole room again.

A new thing in the hall: a masked edit of a crop, a line in `paint_hall`, a frame and a stud in `TavernMap`, its words in
`TavernTalk`.

## Prompts

### The hall

References: 1 the old `bg-tavern`, 2 `npc-tavern`, 3 `npc-dungeon`, 4 `npc-mine`, 5 `npc-city-knight`.

```
Pen and ink illustration of a wide panoramic interior of a grim old tavern built inside a stone hall, shown whole from left to right like a stage, seen from slightly above at a gentle three-quarter view, for a horizontally scrolling mobile game screen. Same tavern world, drawing style, line weight, caricature proportions and palette as reference 1.

Left to right:
1) Far left: a steep worn wooden staircase climbing along the stone wall to a narrow upper gallery with a wooden railing and two closed plank doors of guest rooms; the door at the top of the stairs is heavy and iron-banded. Barrels and sacks under the stairs.
2) Left of centre: a long dark oak bar counter. Behind it stands Grotmund the innkeeper, a skeleton in a hooded purple robe and a stained leather apron with a rag over his shoulder, wiping a pewter tankard (exactly the character of reference 2). On the counter: a thick greasy ledger book lying closed with a long knife stuck between its last pages as a bookmark, and a short row of small corked glass vials of dark red potion. Behind him shelves of dusty bottles; on the very top shelf, alone in the middle and set apart from everything else, one old dented pewter mug with a little dark blue liquid at the bottom. A large battered copper washbasin hangs on the wall beside the shelves. Big oak water barrels stacked at the end of the bar, each branded with a simple burned crown mark.
3) Right of centre: the main table, a single heavy slab of grey weathered standing stone laid on wooden trestles, with a deep dent shaped like a knee in its top and one dark bluish stain. At it sit two people, apart from each other: Gretta the gate guard, an old hooded woman with long grey hair, an iron lantern and a big ring of keys (exactly the character of reference 3), with a few broken pieces of a carved bone mask laid out on the stone in front of her; and Thorgul the mine foreman, a big green-skinned orc in a dented miner's helmet, his pickaxe leaning on the slab, a few quarry stones with veins of gold in front of him (exactly the character of reference 4).
4) Far right: a big rough stone fireplace with a fire, the flames drawn as flat orange ink shapes, and beside it in a battered wooden armchair Sir Osric the Legless, a red-bearded drunk knight in dented steel plate armor, one leg missing below the knee and a wooden crutch leaning on the chair, raising a foaming wooden tankard and laughing (exactly the character of reference 5).
Ceiling of dark wooden beams with an iron ring chandelier with candle stubs and cobwebs; floor of worn stone flags with straw. No other people. The upper eighth darker and quiet, the bottom fifth calm floor with big quiet shapes. Each character stands clear of the others so each reads alone.

Bold black ink outlines on every element, colored with muted earth tones of gray stone, brown oak, dark iron and bone with warm orange firelight and a few cold blue accents, lit by one key light from the upper left, warm bone-coloured key, cool slate-grey shadows, no cast shadow on the ground, comic book lineart style, crisp sharp black outlines, fantasy RPG rulebook illustration, not a painting, not concept art, not a 3D render, no blur, no glow, no fog, no text, letters or logos, no particles
```

### The rooms

The garret, then the mannequin and the chest put into it with a masked edit. References: the hall; the mannequin; the first chest.

```
Pen and ink illustration of a small cramped rented room upstairs in the tavern of the reference image, the same stone walls, dark oak beams, iron and straw, the same drawing style, line weight and palette as the reference image, vertical full-bleed scene for a mobile game screen, seen from the doorway at eye level. Low sloping roof beams with cobwebs; a narrow straw mattress bed with a moth-eaten grey blanket against the right wall; a small deep window with iron bars high in the back wall showing a dark night sky and far-off city rooftops; a rough wooden stool by the bed with a candle stub, the flame drawn as a flat yellow shape, and a clay water jug; a few iron wall hooks on the left wall; a worn plank floor with loose straw. The floor in the middle of the left half is empty and clear, and the floor in front of the bed on the right is empty and clear. The upper eighth darker and quiet, the lower parts calm with big quiet shapes. Bold black ink outlines on every element, colored with muted earth tones of gray stone, brown oak, dark iron and bone with warm candle-orange and a few cold blue accents, lit by one key light from the upper left, warm bone-coloured key, cool slate-grey shadows, no cast shadow on the ground, comic book lineart style, crisp sharp black outlines, fantasy RPG rulebook illustration, not a painting, not concept art, not a 3D render, no blur, no glow, no fog, no text, letters or logos, no people, no particles, no mannequin, no chest
```

```
The first image is an illustrated attic room. Edit ONLY the two masked areas and keep every other pixel identical. In the left masked area: the wooden armor-stand mannequin from the second image, dressed exactly the same, standing on the plank floor on its iron tripod stand, full figure from head to stand, slightly turned to the right, a little smaller than a man. In the right masked area: the wooden crate chest from the third image standing on the floor at the foot of the bed, same rope, same skull on its lid. Both lit by the candle on the stool and the cold blue window light, soft shadows on the floor. Same pen-and-ink linework and flat watercolour wash, no glow, no text
```

The three bigger ones in one go. References: the garret, the mannequin, the chest of that size.

```
A rented room upstairs in a dark fantasy tavern, one step up from the bare garret in the first reference: timber walls and beams, a small window with night sky and city roofs, a proper wooden bed with a wool blanket and pillow on the right, a small table with a lit candle and a clay jug, a worn woven rug on the plank floor. On the left wall a wall-mounted wooden weapon rack holding a sword, an axe and a spear. In the middle of the floor, slightly left of centre, the wooden armor-stand mannequin from the second reference, dressed exactly the same, standing on its iron tripod stand, full figure visible. In the lower right foreground, at the foot of the bed, the chest from the third reference standing on the floor. The bottom fifth of the picture is plain plank floor. Seen from the doorway at eye level. Hand-drawn dark fantasy comic illustration, bold black pen-and-ink outlines, cross-hatching, flat muted watercolour wash, warm candlelight against cold blue night light, the same style as the first reference. No people. No text, no letters, no logos
```

```
A large room upstairs in a dark fantasy tavern, far bigger than the garret in the first reference: rough stone walls with heavy timber beams, a tall arched window with night sky, a big bed covered in furs on the right, a bench and a lit iron candelabra. On the back wall, to the right of the window, a long dark wooden trophy board with eleven small empty wooden mounting plaques on iron hooks in a neat row, nothing hanging on them yet. On the left wall a weapon rack with a sword, an axe, a spear and a round shield. In the middle of the floor, slightly left of centre, the wooden armor-stand mannequin from the second reference, dressed exactly the same, standing on its iron tripod stand, full figure visible. In the lower right foreground the bone chest from the third reference standing on the floor. The bottom fifth of the picture is plain floor. Seen from the doorway at eye level. Hand-drawn dark fantasy comic illustration, bold black pen-and-ink outlines, cross-hatching, flat muted watercolour wash, warm candlelight against cold blue night light, the same style as the first reference. No people. No text, no letters, no logos
```

```
The best chambers on the top floor of a dark fantasy tavern, spacious and rich compared with the garret in the first reference: stone and dark oak, a stone fireplace with a burning log fire on the left wall, a four-poster bed with dark red curtains and furs on the right, a thick patterned carpet, a tall window with night sky and the city roofs. On the back wall a grand dark wooden trophy board with eleven small empty wooden mounting plaques on iron hooks in two rows, nothing hanging on them yet. A weapon rack with fine weapons beside the fireplace. In the middle of the floor, slightly left of centre, the wooden armor-stand mannequin from the second reference, dressed exactly the same, standing on its iron tripod stand, full figure visible. In the lower right foreground the gem-studded chest from the third reference standing on the carpet. The bottom fifth of the picture is plain floor. Seen from the doorway at eye level. Hand-drawn dark fantasy comic illustration, bold black pen-and-ink outlines, cross-hatching, flat muted watercolour wash, warm fire and candlelight against cold blue night light, the same style as the first reference. No people. No text, no letters, no logos
```

### The mannequin

Painted alone on magenta, once for every dress, then put into each room as a reference. In rags:

```
Pen and ink illustration of a single old wooden tailor's mannequin on a three-legged iron stand, seen from the front, a plain smooth wooden egg-shaped head and jointed wooden hands showing, dressed in the poor kit of a sand-pit fighter: a worn padded linen gambeson with patches and old blood stains, a rope belt, cloth wraps on the forearms and a boiled leather skullcap on the head, nobody wears it, bold black ink outlines on every element, colored with dusty beige linen, brown leather and dark iron tones with faded rust-red accents, same drawing style, line weight and material rendering as the reference image, lit by one key light from the upper left, warm bone-coloured key, cool slate-grey shadows, no cast shadow on the ground, isolated on a flat magenta background, centred with margin, one subject only, comic book lineart style, crisp sharp black outlines, fantasy RPG rulebook illustration, not a painting, not concept art, not a 3D render, no blur, no glow, no fog, no text, letters or logos, no particles, no floor
```

In a set the kit is named instead: "dressed in the full Rot set: exactly the helmet, chest armour, gloves, boots …", the six pieces of
the set (`BROOD_SETS_PROMPTS.md`) as references. Into a room:

```
The first image is an illustrated room. Edit ONLY the masked area and keep every other pixel identical. Dress the wooden armor-stand mannequin in the armour from the second image instead of its rags, worn exactly as there: same helmet, pieces, colours and details. Same mannequin on the same iron tripod stand, same place and size, full figure. Lit by the room's candle and window light, a soft shadow on the floor. Same pen-and-ink linework and flat watercolour wash, no glow, no text
```

### The edits

All begin "Close-up crop of an illustrated tavern scene. Edit ONLY the masked area and keep every other pixel identical." and end "Same
pen-and-ink linework and watercolour wash, matching colours, no text".

- `osric-leg`: This knight is Sir Osric the Legless: his leg on the viewer's left ends just below the knee. Keep the knee guard; below it the leg is gone, the stump wrapped in a dirty stained cloth bandage tied with a cord, hanging over the edge of the chair seat. Where the shin and the armoured boot were, paint what is behind them: the worn stone floor flags and the front leg of the wooden chair. Keep the pickaxe head on the left as it is. No shin, no boot, no foot in the masked area.

- `candle`: Paint one short thick tallow candle standing on the wooden bar counter in a small black iron dish, lit, with a small calm teardrop flame and a few wax drips down its side. The candle stands upright on the counter surface, in front of the grey stone wall.

- `plate-grotmund`: Remove the skeleton's bony left hand and the white cloth rag it holds, and paint what is behind them: the left side of the pewter tankard and his brown leather apron and purple robe. Keep the other bony hand holding the tankard handle exactly as it is. No hand, no bones, no rag in the masked area.

- `plate-osric`: Remove the knight's raised forearm, armoured gauntlet and the wooden tankard with its foam completely, and paint what is behind them: the stone fireplace with its burning fire and logs, flames drawn as flat orange ink shapes, the hearth stones and the stone floor, and the edge of his steel shoulder and upper arm armour. No tankard, no foam, no gauntlet, no forearm in the masked area.

- `thief-and-rat`: In the large masked area, the green goblin thief from the second image sits on top of the wooden crate under the stairs: same hooded patched green cloak, long ears, sly grin, a knife at the belt. He sits sideways, turned to the right towards the bar, short legs dangling over the front of the crate, a lumpy sack of loot on his lap with buttons and a glove spilling from it. He is small, the size of a child next to the barrels. In the small masked area on top of the little box of stones, the grey rat from the third image sits on the rim of the box, small, tail hanging down, looking at the viewer.

- `mort`: In the large masked area: the old gravedigger from the second image sits on the lower wooden steps, same flat cap, worn brown coat and grin, his shovel leaning on his shoulder, turned towards the room on the right. Next to his boots on the bottom step stands a small iron-bound wooden box whose lock is made of four bone dice in a row. Keep the steps and the stair rail visible around him. In the small masked area at the top of the stair post: a battered old iron helmet hangs on the post by its strap, dented, with three different repair patches.

- `portrait-and-tapestry`: In the tall left masked area: a long faded woven tapestry hanging from an iron rod on the stone wall, frayed at the bottom, showing in woven style the scene of the third image: a hooded giant warrior punching a horned giant, broken bodies at their feet, a stormy sky. In the right masked area: a large painted portrait in a heavy gilded frame hanging on the stone wall: a stern old king with a grey beard and a plain iron crown, pale clean skin with no blue at all, holding a clear glass cup of water, painted in dark oils, the gilding chipped. Both lit dimly from below.

- `chalk-hand`: In the masked area: a large chalk drawing scrawled on a few rough wooden planks nailed to the stone wall: a skeletal right hand like in the second image, drawn in white chalk with its five fingers spread, each finger marked with a cross and a chalk line leading to a tiny crude chalk sketch: a sinking ship, a mine door, a lantern, a rib cage, a goblet. Smudged, drawn by drunk hands, a couple of knives stuck in the planks.

- `blink-*`, here Gretta: Close both of the old woman's eyes: the eyelids shut, drawn as two short curved ink lines with a few wrinkles, the same skin tone, the same eye sockets and brows, nothing else changes.
