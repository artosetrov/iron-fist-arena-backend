# Daily Tribute's seven chests and the pigeon loft — art log (2026-12-26)

Art for the restaged Daily Tribute and for the mail's new room. Asked for by Art on 2026-12-26:

- Daily Tribute: "не нравится как сундуки внизу сделаны, галочки не кастомные, фон обрезан, сундук в воздухе, все сундуки одинаковые, скучно и шаблонно".
- Messages: "можно как-то угореть что это голубиная почта, голубятня мерзкая грязная с измученными голубями, которые как из лора тоже пьют эту воду и едят друг друга".

Higgsfield `nano_banana_3`, 2k, `thinking_level: high`. The `ART_STYLE_GUIDE.md` bible and the fixed light sentence ride on every call word for word; backdrops use the common tail of `SCREEN_BACKDROPS_PROMPTS.md` plus the mood sentence of the open-world scenes ("Grim and foul: everything aged, rotten, stained and broken, skulls, bones, chains and cobwebs, nothing clean, nothing pretty, a place people died in.").

## Assets

| Asset | Use | Job | Refs | Ingest |
|---|---|---|---|---|
| `bg-tribute-vault` | Daily Tribute backdrop (`DescentBackdrop`, 9:16) | `d442586b-4dba-434a-94d9-9a4b06e6c9f1` | `rush2-bg-treasure` (the same room), `bg-black-market`, `bg-shop` (style) | JPEG 1530×2720 / 1020×1813 / 510×907, quality 76 |
| `bg-pigeon-loft` | Messages and the conversation thread (`ScreenBackdrop`) | `4a1984c0-819d-4a7e-b8c3-8827b31edf37` (an edit of `18cb3443-3b9e-4f5d-ade6-0eb039cf6162`: "make it fouler") | first take: `bg-black-market`, `bg-shop`, `bg-raven-post` | the same |
| `tribute-chest-pauper-closed` / `-open` | Day 1 | `5860a4d6-7b17-40eb-9bf6-fe750c1ab962` / `2d9a1283-2384-437f-90c0-0221fd153396` | `rush2-chest-wood-closed`, `rush2-chest-gold-closed`; the open one is an edit of the closed job with `rush2-chest-gold-open` for the lid | `--pt 300 --key 00FF00` |
| `tribute-chest-apothecary-closed` / `-open` | Day 2 | `fda44180-9b75-4913-8275-a337d1ae0ae0` / `9d50ea8b-41e0-4cf5-ab27-ed8e25283e96` | the same | `--pt 300 --key 00FF00` |
| `tribute-chest-bone-closed` / `-open` | Day 4 | `a4a3ea95-8351-4266-94b2-9ae0586a3f63` / `d75cc19e-60b6-4584-9312-869c4e944c99` | the same | `--pt 300 --key 00FF00` |
| `tribute-plinth` | The stone under today's chest | `aa605149-5a80-4339-ba91-0bcf83f33e20` (3:2) | `rush2-chest-wood-closed`, `rush2-chest-iron-closed` (camera, line) | `--pt 400 --margin 0 --key 00FF00` → 1200×685 |
| `tribute-ledge` | The week's ledge, one block a day | `9c34b3c4-0b19-45e2-8d72-9c66a6d53864` (4:1, an edit of the five-block take) | the five-block take | `--pt 440 --margin 0 --key 00FF00` → 1320×312 |
| `EmptyStates/empty-pigeon` | Messages → ALL, empty | `19e2921e-5efe-4f43-a85b-04e0ec8bf3cc` (1:1) | `empty-inbox` (the raven: composition, post, size) | `--pt 180 --key FF00FF --out …/EmptyStates` |

Days 3, 5, 6 and 7 keep their art: `rush2-chest-wood-*`, `rush2-chest-iron-*`, `rush2-chest-gold-*`, `tribute-chest-gem-*`.

Key residue after ingest: 0 px on every sprite.

## Numbers the code reads off the art

- `DescentGeometry.backdropLuma` (mean luminance of the @3x image; the props over their opaque pixels): `bg-tribute-vault` 0.302, `tribute-plinth` 0.423, `tribute-ledge` 0.413. The stone and the ledge go through `descentNightGrade` like the room, each with its own pool of light — ungraded they read as pasted on.
- `TributeChestStage.Stone`: the stone is 1.667 × the chest's side wide; the chest's feet stand at 45 % of its height (the front edge of the top face).
- `TributeWeekLedge.Metrics.blocks`: the seven blocks' centres across the ledge — 0.127, 0.260, 0.397, 0.530, 0.659, 0.792, 0.927. Top slab 0–34 % of the height, a block's face 36–85 %. Re-measure if the ledge is regenerated.

## Prompts

Sprite tail (the bible, green key):

> …bold black ink outlines on every element, colored with [BASE] tones with [ACCENT] accents, same chest family as the reference chests: the same three-quarter camera angle from slightly above, the same proportions, size in the frame and line weight, lit by one key light from the upper left, warm bone-coloured key, cool slate-grey shadows, no cast shadow on the ground, isolated on a flat green #00FF00 background, centred with margin, one subject only, comic book lineart style, crisp sharp black outlines, fantasy RPG rulebook illustration, not a painting, not concept art, not a 3D render, no blur, no glow, no fog, no text, letters or logos, no particles. The ENTIRE background is one flat, uniform, solid green #00FF00, edge to edge, no pattern, no stripes, no frame, no border.

**Pauper's box, closed** (weathered grey-brown wood, rust and bone; dull straw-yellow rope):
> Pen and ink illustration of a pauper's offering box, the poorest chest of the set: a small crude crate knocked together from warped rotten grey planks of different widths, tied shut with frayed hemp rope knotted around it, one bent rusty hasp with a nail pushed through it instead of a lock, a cracked corner patched with a strip of dented tin, a split in the flat lid, a few bent nails sticking out, a tiny rat skull and a tuft of dirty straw caught under the rope, the lid closed, …

**Pauper's box, open** (edit of the closed job):
> Edit the first image: open this same crate. The flat plank lid is lifted and stands tilted back behind the box, the hemp rope is cut and hangs loose down the sides, the rusty hasp hangs open. The open crate holds a poor man's hoard heaped to the top: tarnished copper coins and a few gold coins, loose buttons, a few yellowed teeth, a bent spoon and one worn leather glove, with the tiny rat skull lying on top of the heap. Keep everything else identical: … The second image only shows how an open lid of this chest family sits. …

The hoard is the thief's sack from the city talks ("пуговицы, зубы и твоя перчатка") and the spoon he gave back.

**Apothecary's case, closed** (dark walnut, tarnished brass and bone; dull blood-red wax):
> Pen and ink illustration of an apothecary's potion case: a low wide travelling case of dark stained walnut with tarnished brass corner caps, a brass carrying handle on the flat lid, two cracked leather straps with buckles across it, a brass clasp shaped like a small skull sealed with a blob of dark red wax, scorch marks and old dark stains running down from the lid seam, a tiny empty corked glass vial and two loose corks tied to the handle with string, the lid closed, …

Then one edit, because the brass staple in the wax read as a letter C: "change only the red wax seal under the small skull clasp: remove the brass crescent shape from the middle of the wax, so the seal is a plain round blob of dark red wax with a shallow round thumb dent in its middle and the same drips, no symbol, no letter, no mark on it."

**Apothecary's case, open** (edit of the first closed job; the seal is broken on it, so the letter is gone):
> Edit the first image: open this same potion case. The flat lid stands upright behind the box on its hinges with the brass handle still on it, the two leather straps are unbuckled and hang down the front, the red wax seal is broken in two. The open case is packed with dirty straw and two rows of small corked glass potion vials filled with dark red and deep purple liquid, a few gold coins tucked into the straw. …

**Bone casket, closed** (yellowed ivory bone, dark wood and charcoal; dried-blood brown):
> Pen and ink illustration of a bone casket: a coffer built from long yellowed bones lashed with dried sinew over dark old wood, the domed lid made of a curved ribcage with dark wood showing between the ribs, a horned beast skull mounted on the front as the clasp with a bone pin through its jaw, a row of teeth set along the lid's edge, knuckle bones for feet, cracks and brown stains on the bone, the lid closed, …

**Bone casket, open** (edit of the closed job):
> Edit the first image: open this same bone casket. The domed ribcage lid stands upright behind the box, the row of teeth along its edge now pointing up, the horned beast skull clasp stays on the front of the box. The open casket is filled to the top with gold coins, a few small corked potion bottles and loose finger bones. …

**Tribute stone** (grey stone and bone; dull gold):
> Pen and ink illustration of a low round stone dais for a treasure chest to stand on, seen from the same three-quarter angle slightly above as the reference chests: one thick circular slab of worn grey flagstone on a wider cracked base ring, its flat top completely empty and clear, the rim cut with a band of plain notches (no letters), chipped edges, hairline cracks, old dark stains running down the side, a few gold coins, two small bones and three melted unlit candle stubs lying on the base ring, …

**Ledge** (grey stone and bone; dull gold and rust). First take, five blocks:
> Pen and ink illustration of a long low stone ledge seen straight from the front and slightly from above, a single wide horizontal object: a thick bench built of five big worn grey stone blocks set side by side, its flat top surface visible as an empty band along the top (nothing standing on it), a tall plain front face with cracks, chipped corners and rusty iron cramps joining the blocks, old dark stains, a few gold coins and small bones lying at its foot, a cobweb at the left end, …

Then the edit that ships:
> Edit this image: rebuild the same long low stone ledge from exactly seven stone blocks of equal width set side by side (seven, not five), each block with its own flat top slab and its own plain front face, six vertical joints between them, one rusty iron cramp across each joint near the top of the front face only. The front face of every block stays plain and empty in its middle: no carving, no symbol, no letters, only light cracks and stains near the edges. Keep everything else identical: …

**Vault** (accent tarnished gold):
> Pen and ink illustration of a king's treasure vault under a castle, a tall view from the doorway at standing eye level: a round stone arch and barrel vault overhead hung with cobwebs, a back wall of big stone blocks in the upper middle with two plank shelves of dusty potion bottles and tied sacks, a torn parchment chart of an invented coastline pinned to the wall (not a real-world map), a large iron key on a nail, a three-armed iron candelabra with flat yellow flames standing on a crate at the left, the worn flagstone floor fills the whole lower half of the picture and runs toward the viewer, a wide clear patch of bare flagstones in the middle of the floor with nothing standing on it, high banks of gold coins heaped against both side walls and spilling across the floor edges, a slumped skeleton half buried in the coins on the left, toppled goblets, a few loose bones, closed iron-banded chests stacked in the side alcoves. [mood] [backdrop tail] First reference image: this is the same vault; keep its stonework, shelves, coin heaps, skeleton and palette, but recompose it as a taller room with the floor filling the lower half. Other reference images: match their pen-and-ink line, hatching and palette exactly (style only, not their layout).

The old `rush2-bg-treasure` has the Earth's continents on its wall chart; this one asks for an invented coastline.

**Pigeon loft** (accents sickly pale blue and wax red). First take:
> Pen and ink illustration of a filthy pigeon loft at the top of a castle tower that serves as a city's post office, a tall view from the doorway: sagging rafters overhead crusted with grey-white bird droppings and hung with cobwebs, the walls lined with rows of rotten wooden nesting boxes and pigeonholes stuffed with rolled letters and dirty straw, a dozen mangy half-plucked grey pigeons with bald patches, ragged feathers, bulging pale blue eyes and blue-stained beaks and feet, small message tubes tied to their legs, some hunched in the boxes, some perched on a rail staring at the viewer, small pigeon skeletons left lying in a few of the boxes, a stone drinking trough against the wall filled with flat bright blue water, three pigeons drinking from it, blue stains running down its side, on the floor two pigeons pecking at a dead pigeon among loose feathers and tiny bones, a heavy oak sorting desk across the lower part with melted candle stubs (flat yellow flames), heaps of rolled parchments tied with string, cracked red wax seals, an open ledger with blank pages, an inkwell and a quill, a skull paperweight with one scrawny pigeon sitting on it, a narrow barred window with a flat crescent moon, droppings streaking every surface. [mood] [backdrop tail]

Then the edit that ships:
> Edit this image, keep the room, the camera, the layout and every object exactly where it is, and make it fouler. The pigeons become wretched: scrawny and half-plucked, with bald scabby pink patches on necks and breasts, broken ragged feathers, crooked necks, bulging pale blue eyes and blue-stained beaks, a thin line of blue drool hanging from two of the beaks, no iridescent green or purple on them. Thick grey-white bird droppings crust the rafters, the perch rail, the tops of the nesting boxes and the desk edge and run down the walls in long streaks. More loose feathers and small bird bones lie on the floor and in the straw, and two more small pigeon skeletons sit in the nesting boxes. The water in the stone trough stays flat bright blue with blue stains running down the stone. …

The blue is the lore's: what ran from the stump into the city's forty-one wells and glows after boiling. The birds drink it like everyone else.

**Empty-state pigeon** (magenta key: the subject's accents are blue):
> Pen and ink illustration of a wretched carrier pigeon perched on a short rough wooden post, the same composition, post and size in the frame as the reference raven: a scrawny half-plucked dull grey pigeon with bald scabby pink patches on its neck and breast, a few ragged broken feathers sticking out, a crooked neck, bulging pale blue eyes looking in two different directions, a blue-stained beak and blue-stained feet, a small rolled parchment message tied to one leg with string, one loose feather caught on the post, bird droppings streaked down the wood, … no iridescent green or purple on the feathers, …

## Rejects and lessons

- `da7ac8cd-ff28-49a1-bcad-01e8e63f3b7e` — apothecary's case, first closed take: a brass staple pushed through the wax read as the letter C at display size (§6, "runes that read as Latin letters count as text"). Fixed by one edit of the seal.
- `1c94a6a8-ce0b-42c2-92b3-bc943a7d0c46` — the ledge in five blocks: seven days do not sit on five blocks. Ask for the count the layout needs in the first prompt.
- `18cb3443-3b9e-4f5d-ade6-0eb039cf6162` — the loft's first take: the pigeons came out too healthy for "измученные". "Make it fouler" as an edit kept the room and the composition.
- Asking for "a parchment map" drew the real world's continents on the old vault. Say "an invented coastline (not a real-world map)".

## Acceptance

Seen in a display-size mock of both screens (HTML, the game's fonts and kit) and in a simulation of the night grade over the vault, the stone and the ledge. Still to approve on a 3x device in the assembled screens (§7): the chest's feet on the stone at every phone height, the ledge's numbers at 16–18 pt, the loft behind a long list, the pigeon at 180 pt.

`bg-raven-post` and `EmptyStates/empty-inbox` are no longer referenced by the app; the imagesets stay until nothing else can need them.
