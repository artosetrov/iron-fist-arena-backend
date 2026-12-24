# Gate hero select — card slot and crypt backdrop (2026-12-20)

Art asked for a darker gate backdrop with a real slot in the wall that each
selected hero card settles into, so all the focus is on the card.

## Assets

| Asset | Source job | Notes |
|---|---|---|
| `gate-card-slot` | first pass `0cbae66b-314e-4fb1-a9f2-844332f21285` (in a stone wall: the cropped wall read as a cut-off box); current: stone removed by edit `bf5160ce-a87a-43c6-8c6b-4283390ee769`, upscaled `6320a2ff-9135-48dd-93af-7b7cf3c39624` | Iron card socket alone: claw clamps, horned skull crest on top, rune lock below. Magenta keyed, own silhouette. 430pt @1x/2x/3x. Void edges measured into `SlotArt` in `CharacterSelectionView.swift`. |
| `bg-gate-crypt` | `267f4d33-ea5c-4071-9dc2-24e365856463` | Dim crypt with a chained rune door around y≈0.31 (matches `GateRift.center`). JPEG, 510pt wide. |

Model: `nano_banana_3`, anchor `69dd6457-e75f-47c8-a42f-8a51b76c3dc9` as `image_references`.
Every call carries the style bible tail from `ART_STYLE_GUIDE.md` verbatim.

## Prompts (subject part; style bible appended verbatim)

- **Slot:** "An empty card socket set into a dark stone wall, front view, centred: a tall rectangular forged-iron frame with riveted bands, four curved claw clamps at the corners, a horned skull crest on a gold-rimmed shield above, a small rune lock plate with a keyhole below, a hanging chain on the left. The inside of the frame is an empty pitch-black recess. Flat solid magenta (#FF00FF) background outside the stonework. No text."
- **Backdrop:** "A dim underground crypt hall seen straight on, a sealed stone door with glowing faint runes and heavy chains in the upper third, worn flagstone floor, pillars fading into darkness at the sides, very low key light, deep shadows, muted colours, lots of empty dark space in the middle and lower half. No characters, no text."

## Code

`GateCardSlot` (in `CharacterSelectionView.swift`) sits behind the deck, sized
`cardWidth × widthPerCard`, its void centred on the current card. The slot is
dimmed; a class-coloured rim glow flares when a new hero settles in
(`seatTick`, off under Reduce Motion). The backdrop is `bg-gate-crypt` under a
`bgAbyss` 0.5 veil, with the class glow moved down to the door and halved.
Side cards dim to 0.35.

- **Slot, stone removed (edit of the first slot):** "Edit the first reference image: keep the riveted iron card frame exactly identical (same claw clamps, same horned skull shield on top, same rune lock plate at the bottom, same proportions and colours) and remove everything else: no stone wall, no stone blocks, no chains, no rubble. Only the iron frame floating alone, its inner opening pitch black." + the template.

## Gate stamp (2026-12-24)

`Gate/gate-stamp`: the blank iron plaque with split wax seals behind "Seal II Broken" / "The Gate Is Open" (`GateStamp` in `TutorialView`). It replaced a code-drawn rounded rectangle. The word is type (`DarkFantasyTheme.title`), set in the calm middle: 52 % of the width, centred 14.3 % of the height above the image's middle, because the chains hang below the plate.

`nano_banana_3`, 2k, 21:9, thinking high, magenta key, reference = the guide dialog sheet `8b1a704b-d519-460c-911c-673e1f7299b4`. Job `03a19d93-fe75-4958-a759-ddc02db5d002`. Ingested with `ingest_generated_sprite.py --pt 312 --margin 6`.

## Gate scene in layers (2026-12-24)

Art: "the background must be cool, grim, in our style, wow, with animation, atmosphere and depth". `GateAmbience` in `TutorialView` moves five planes; `scripts/gate_layers.py <folder>` cuts them from masters that share one 9:16 canvas. All `nano_banana_3`, 4k, thinking high.

| Master | Job | Plane |
|---|---|---|
| gate with doors (approved picture) | `3473ddde-9d23-4b90-981f-6a46535472f5` | source of the three edits below |
| `nosky.png`, edit: sky to magenta | `3e6c08ad-94ac-432f-91e1-a7c855a5ebab` | `gate-arch` |
| `noteeth.png`, edit: teeth removed | `6f746f05-ca08-4a33-a3f4-c0e858ebc307` | `gate-door-left`, `gate-door-right` |
| `sky.png`, edit: gate removed | `5bba21a5-ceb9-4e6a-baa9-f54c981533ee` | `gate-sky` |
| `city.png` | `346a5469-6769-4857-8b87-1e8423d278ea` | `gate-city`, seen through the open doors |
| `frame.png` (2k) | `336bba90-c571-4f0c-bed2-421d0b560fdb` | `gate-frame`, darkened, blurred, the noose left out |

Spare gate, a horned demon with stone hands: `88455afa-093e-44f4-8e1d-bfbea8d6b42e`.

Code only: the drift of the planes, the coals in the skull's eyes (brighter with each broken seal), the doors on their hinges, fog, embers, crows, the far flash.
