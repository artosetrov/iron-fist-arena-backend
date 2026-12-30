# Gate hero select — card slot and crypt backdrop (2026-12-20)

Art asked for a darker gate backdrop with a real slot in the wall that each
selected hero card settles into, so all the focus is on the card.

## Assets

| Asset | Source job | Notes |
|---|---|---|
| `gate-card-slot` | first pass `0cbae66b-314e-4fb1-a9f2-844332f21285` (in a stone wall: the cropped wall read as a cut-off box); current: stone removed by edit `bf5160ce-a87a-43c6-8c6b-4283390ee769`, upscaled `6320a2ff-9135-48dd-93af-7b7cf3c39624` | Iron card socket alone: claw clamps, horned skull crest on top, rune lock below. Magenta keyed, own silhouette. 430pt @1x/2x/3x. Void edges measured into `SlotArt` in `CharacterSelectionView.swift`. |
| `bg-gate-crypt` | `267f4d33-ea5c-4071-9dc2-24e365856463` | Dim crypt with a chained rune door around y≈0.31. JPEG, 510pt wide. **Left the game 2026-12-26**: the hero select stands before the city gate, see the last section. |

Model: `nano_banana_3`, anchor `69dd6457-e75f-47c8-a42f-8a51b76c3dc9` as `image_references`.
Every call carries the style bible tail from `ART_STYLE_GUIDE.md` verbatim.

## Prompts (subject part; style bible appended verbatim)

- **Slot:** "An empty card socket set into a dark stone wall, front view, centred: a tall rectangular forged-iron frame with riveted bands, four curved claw clamps at the corners, a horned skull crest on a gold-rimmed shield above, a small rune lock plate with a keyhole below, a hanging chain on the left. The inside of the frame is an empty pitch-black recess. Flat solid magenta (#FF00FF) background outside the stonework. No text."
- **Backdrop:** "A dim underground crypt hall seen straight on, a sealed stone door with glowing faint runes and heavy chains in the upper third, worn flagstone floor, pillars fading into darkness at the sides, very low key light, deep shadows, muted colours, lots of empty dark space in the middle and lower half. No characters, no text."

## Code

`GateCardSlot` (in `CharacterSelectionView.swift`) sits behind the deck, sized
`cardWidth × widthPerCard`, its void centred on the current card. The slot is
dimmed; a class-coloured rim glow flares when a new hero settles in
(`seatTick`, off under Reduce Motion). The backdrop was `bg-gate-crypt` under a
`bgAbyss` 0.5 veil until 2026-12-26; it is the city gate now, under the same veil.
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

## City gate: portcullis and doors (2026-12-26)

Art, on the rift and then on a first prototype where the crypt wall split in two: "должны быть не каменная стена, а решётка ворот… или ворота, сейчас не логично". He picked the portcullis **with** the door leaves behind it. The hero select now stands before the gate the arrival used to walk through, and ENTER opens it (`GateScene`, `GateRift`).

`python3 scripts/gate_portcullis_assets.py <folder with arch.png, portcullis.png, doors.png>` writes `Assets.xcassets/CityGate` and prints the numbers of `CityGateLayout`.

| Imageset (`CityGate/`) | Size @3x | Source |
|---|---|---|
| `citygate-arch` | 1530×2720 | The arrival's gate painting (`arrival-gate-arch`, in git at `e60ba66a`), the stub of its raised portcullis cut away. |
| `citygate-soffit` | 930×500 | Drawn by the script: the arch's underside where the stub hung, a plain shadow with an ink edge. What was painted there was painted between the stub's bars. |
| `citygate-portcullis` | 955×2550 | Job `e555da79-ab2a-4b16-b7f6-c5609907fe28`, keyed off magenta (`key`), scaled to the height; its two outer bars stand in the jambs, out of sight. |
| `citygate-leaf-left` / `-right` | 543×2434 | Job `9b7954fb-ea9f-455c-b4d6-9977bd5a15c7` (the pair, five straps, 1 : 1.9), then the edit `ee25fd11-af7a-41b7-a882-bbe259e0eda5` (seven straps, 1 : 2.24), cut at the seam. Wider than the doorway: 91 px of each leaf stand behind the jamb, the hinge is at the jamb's edge. |

All `nano_banana_3`, 4k, 9:16, thinking high. References: the arch painting for both; for the doors also the Gate of Trials' doors (`6f746f05-ca08-4a33-a3f4-c0e858ebc307`). The masters were keyed and scaled with the script's own `key` where they were generated, and brought over as JPEG (quality 93) with a lossless alpha.

Nothing is lit or shaded in the files: the dark of the hero select, the shade on the iron (`colorMultiply` 0.8) and the light through the gate are code.

- **Portcullis:** "Pen and ink illustration of a heavy forged-iron castle portcullis seen straight on, alone: the whole lowered gate, a tall narrow rectangle about two and a half times taller than wide, the same iron grille as the raised portcullis hanging in the archway of the reference image, flat riveted vertical bars crossed by flat riveted horizontal bands in an even grid of square openings, eleven bars across, a straight heavy beam along the top edge, a row of pointed spikes along the bottom edge, bold black ink outlines on every element, colored with soot-black iron and rust-brown tones and dull orange rust accents, dents, pitting and streaks of rust, the flat magenta background showing through every opening between the bars, nothing behind the grille, no wall, no arch, no chains," + the template's tail from "lit by one key light".
- **Doors:** "Pen and ink illustration of the two leaves of a tall city gate door, shut, seen straight on, alone: one tall narrow rectangle about two and a half times taller than wide with a straight top edge, split by a seam down the middle into a left leaf and a right leaf, sized to close the archway of the first reference image, in the same wood and ironwork as the doors of the second reference image, built of dark weathered vertical oak planks bound by wide forged-iron straps with rivets running across each leaf, an iron ring handle on each leaf beside the seam, bold black ink outlines on every element, colored with dark brown oak and soot-black iron tones and dull orange rust accents, cracks, knots and scratches in the planks, nothing around the doors, no wall, no arch, no frame," + the same tail.
- **Doors, taller (edit of the first):** "Edit the reference image: make this two-leaf door much taller and narrower in proportion. The pair of leaves together must be one rectangle 2.7 times taller than wide, reaching from near the top of the picture to near the bottom, with seven arrow-headed iron straps on each leaf instead of five, evenly spaced. Keep the same vertical oak planks, the same iron frame with corner plates, the same ring handles at mid-height beside the seam, the same colours and ink lines, the same flat magenta background. Change nothing else." + the template. It came out 1 : 2.24, not 1 : 2.7: the leaves are kept in their own proportion and their sides go behind the jambs.

Before these were painted the PR carried stand-ins for half a day: the stub of the raised portcullis repeated down, and the Gate of Trials' doors stretched out of their own planks. They are in git at `b04df6d1`.

## Rats at the gate (2026-12-27)

`gate-rat-1` … `-6` (`CityGate/`, 168×88 @3x): one run cycle, job `dfa1fe8b-ac8a-4403-92c9-0783b1c1db71` (first painted for the new title screen), cut off its green key by `python3 scripts/gate_rat_frames.py <rats.png>`.

## The lamplighter (2026-12-30)

`gate-runner-1` … `-5` (`CityGate/`, 486×504 @3x): a goblin running with a torch, one step. `nano_banana_3`, 2k, 3:2, thinking high, magenta key, job `1721bc8f-22a3-4864-a489-04ec0a8ab1b1`; reference = `crowd-goblin-cheer`, `crowd-ratman-cheer`, `crowd-hag-boo` on one white sheet (media `c9635dee-7998-43c6-accb-5eab7961ff4f`). Cut by `python3 scripts/gate_runner_frames.py <runner.png>`. His light on the gate is code. Behind him `gate-beast-1` … `-6` and `gate-beast-glow-1` … `-6`: `nano_banana_3`, 4k, 21:9, job `a7fabe03-6d85-4cdb-b4cf-69c4a9642356`, references = the same sheet and the lamplighter; cut by `python3 scripts/gate_beast_frames.py <beast.png>`. It is painted in full light; the dark is code. Rejected: `a414264b-7f2b-4d09-b94e-da765282aeb2`, made without a reference or the style bible, a painterly human ("не в стиле игры").

## The city behind the gate is the hub's city (2026-12-28)

Art: "there it is not our arena but some Colosseum… look at how the city looks, the fountain, the market, so that it is all alike and not some fake pictures". `bg-arrival-city` was a Roman amphitheatre at the end of a street of tidy timber houses; nothing of it stands on the hub.

`nano_banana_3`, 4K, 9:16, thinking high. Job `475f8ed9-f828-4cdf-8027-b0aac8d5bdc4` (spare from the same call: `85984896-4485-4f48-9a8d-28a4b7974686`, a lower eye, the sand not seen). References, in order:

1. the old `bg-arrival-city` (`fd3763c7-bc4e-4816-a8bd-12ecb67882b3`): layout only, for the dais, which the hero lands on;
2. a model sheet cut out of the game (`3f426c30-2a36-4402-a895-30275a429565`): the arena and the market from `city-map`, the dead god from `city-horizon`, the skull moon from `city-atlas`;
3. the whole `city-map` (`e75c8304-a0d7-4ea5-acbb-6e832d1f43aa`).

- The hero's card covers the middle from 48 % to 79 % of the height, so the arena stands above it and the fountain and the shop at its sides, inside the middle 80 % of the width (a phone crops the rest).
- The model baked a red halo round the moon; it was taken off the sky afterwards. The glow is `drawMoonlight`'s.
- A new painting needs its points measured again: `dais`, `moon`, `fires` in `GateArrivalBackdrop`.
