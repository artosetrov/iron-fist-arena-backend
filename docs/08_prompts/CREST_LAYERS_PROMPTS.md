# Crest layers — prompts (layered Hexbound logo)

The game logo rebuilt as separate painted layers so the title screen can animate it (`Views/Components/HexboundCrest.swift`). It replaces the single-PNG `hexbound-logo` on the title screen; the old asset stays in the catalog for now. Generated 2026-10-17.

Since 2026-12-19 the crest stays alive after it lands (Art: "make something really cool with this element, lots of animation, everything moves, made of different assets"). The motto rides a blood-red leather ribbon (Art's pick B of three tagline concepts), the bony hands drum their fingers, and every nine seconds a hero presses out of the slate behind the wordmark. See *Ribbon*, *Hand rig* and *Soul in the slate* below.

## Pipeline

- Model `nano_banana_2_1`, 2k, thinking medium.
- Two references on every call:
  - Image 1 = style anchor `Items/chest_godplate`, job `1c5bda93-1f54-4c55-9261-c03d3d8fe087`.
  - Image 2 = the old logo, flattened on #0D0D12, media `888a752d-4231-4bac-8005-c1bfaf192bd6`. It is used for motifs only.
- Prefix: *"Image 1 is the STYLE ANCHOR from the same icon set: match its pen-and-ink linework, outline weight, lighting and colouring exactly; do not copy its subject. Image 2 is the current HEXBOUND game logo: use it only for the shapes and motifs of the one part described below, redraw that part in Image 1's pen-and-ink style with no glow, and draw ONLY that part — nothing else from Image 2."*
- Then the `ART_STYLE_GUIDE.md` template verbatim, with the fixed light sentence. The class tail is *"a separate layer of a game logo kit, big clear shapes,"*. The prompt ends with the flat-key sentence.
- Key colour: magenta `#FF00FF`, except the gem, which is purple and so uses green `#00FF00` (guide §5).
- Ingest: `scripts/ingest_generated_sprite.py <raw> <name> --pt <pt> --key <key> --out Hexbound/Hexbound/Resources/Assets.xcassets/Crest`.
- **Brand-lettering exception.** The wordmark is the one layer that carries letters. It is the logo itself, not UI text. Its negative clause reads "no other words, letters or logos" instead of "no text, letters or logos". The spelling was checked at 100%.
- Everything else follows "AI paints, code rules":
  - the forge glow on the letters, the gem's violet light, the warm pool, the storm-light sheen, the embers and the soul's light and cracks are drawn in code;
  - the motto "Forge your Fate" is typeset on the ribbon: Pirata One 27 (`DarkFantasyTheme.crestMotto`), bone paint with an ink rim (`crestMottoBone`, `crestMottoInk`).

## Layers

| Asset | `--pt` | Subject (after "Pen and ink illustration of") | Job (chosen) |
|---|---|---|---|
| `crest-plate` | 300 | a large ornate hexagonal shield frame seen straight from the front, a pointy-top hexagon with vertices at the top and bottom, a thick border of blackened iron with raised bronze filigree, rivets and curling thorny vines, two small bone-white skull ornaments on the upper left and upper right corners of the border, an empty round metal socket at the top point of the border with nothing set in it, and inside the border a recessed flat panel of dark weathered slate stone with a few fine cracks, the panel completely blank — blackened iron, dark bronze and slate grey; tarnished gold filigree | `b75d5e45-6573-442e-8693-762cdf74fe5c` |
| `crest-wordmark` | 340 | *Since 2026-12-28 (Art's pick of three), model `nano_banana_3`, 21:9, 2k; the only reference is the old lettering, media `002eb4a2-f46e-4e6b-a731-cf32d340ae2b`; full prompt, no prefix:* Video game title lettering that reads exactly SKARGATH, eight letters: S K A R G A T H. Same hand as the reference lettering: pen and ink, bold black ink outlines, golden bronze metal letters with hatched shading, faint rune scratches, worn chipped edges, one line, slightly arched. New word, same family, but meaner: the first S and the last H are taller and end in sharp hooked claws, the K has a blade-like leg. Not a painting, not 3D, no glow, no light rays. Only the word, no frame, no emblem, no other text. Isolated on a flat solid magenta #FF00FF background, centred with margin on all sides. | `16f10b4d-8840-46d9-8fc7-24caba149db2` |
| ~~`crest-wordmark`~~ | 340 | *Retired 2026-12-28 (the old name).* the single word HEXBOUND spelled H-E-X-B-O-U-N-D in large heavy fantasy display lettering, all capitals on one straight line, letters slightly flared with sharp wedge serifs, each letter cast in gold-bronze metal with crosshatch shading for volume, a thick black ink outline around every letter, a few fine engraved rune scratches on the letter faces, the X a little larger than the other letters — warm gold and bronze; deep umber shading. 21:9 | `1bffbb89-9f74-4a59-ac9b-76cdefd03f8d` |
| `crest-gem` | 100 | a single faceted hexagonal amethyst gemstone seen from the front, set in a small ornate bronze claw mount with six prongs — deep violet and plum; tarnished gold mount. Green key | `71d7ac23-1cd2-43a8-b9e2-5d0f5ccf0e92` |
| ~~`crest-banner`~~ | 260 | *Retired 2026-12-19 (replaced by the ribbon).* An empty horizontal subtitle plaque, a long riveted bronze-and-iron plate with notched swallowtail ends and a recessed dark centre strip, completely blank with nothing written on it — dark bronze and blackened iron; tarnished gold rim. 4:1 | `f6479ce0-cde3-4885-8754-41fb4b2d5c5d` |
| `crest-chain` | 140 | a single short iron chain hanging straight down, seven thick oval links and a round ring at the top — blackened iron and gunmetal; rust brown. 1:4 | `88eb390c-5a79-4176-812c-20f6c04609ca` |
| `crest-claws` → `crest-hand-*` | 200 | *Since 2026-12-19 a rig source, not in the catalog: `scripts/crest-rig/crest-claws@3x.png`, cut by `scripts/crest_hand_rig.py`.* Two skeletal hands side by side reaching up from below, long bony fingers curled forward over the top of an edge as if pulling themselves up, cracked yellowed fingernails, the edge they grip is not drawn — bone white and aged ivory; dark brown cracks. 16:9 | `d8be1ef5-41f6-409f-b9b1-85bac94e9467` |

Rejected alternates:

- `62cc9d7b-44bc-409e-bfde-896e2adfce98` — the plate with a brown panel. The gold letters read better on slate.
- `76719545-618d-4359-a894-497865131331` — the hands with straight raised fingers. They don't grip.
- `b6683c48-…` — the second wordmark. Generation failed and wasn't needed.

Key residue is 0 px on every layer.

## Assembly (HexboundCrest)

All values are in units of the crest width W (300 pt on the title screen). The box is W × 1.16 W. Each layer is positioned by its centre (x, y) and its width w:

| Layer | x | y | w | Order |
|---|---|---|---|---|
| warm light pool (code) | 0.50 | 0.48 | 1.28 | back |
| chains (behind the plate, pivot at the top ring; sway ±2.2° once settled) | 0.165 / 0.835 | 0.80 | 0.075 | |
| plate | 0.50 | 0.48 | 0.80 | |
| soul in the slate (`CrestSoul`, masked to the plate's window) | 0.50 | eyes at 0.318 | 0.80 | |
| bony hands (`CrestHands`; wrists fade out: opaque to 55 %, clear at the bottom) | 0.50 | 0.90 | 0.52 | |
| embers (code; behind the gem, the wordmark and the motto) | — | 0.86 → 0.24 | — | |
| gem + violet light (code, Ø 0.4 W; breathes, flares with the soul) | 0.50 | 0.186 | 0.16 | |
| wordmark + forge glow (template silhouette, blur 0.03 W) | 0.50 | 0.45 | 1.00 | |
| ribbon + motto (`CrestRibbon`, centre of the band) | 0.50 | 0.665 | 0.86 | front |

Intro cues, in seconds from appear:

| Time | Step |
|---|---|
| 0.10 | plate: fade, rise 10 pt, blur 8 → 0 |
| 0.30 | chains swing in from ±14° (`springBouncy`) |
| 0.40 | hands climb 18 pt |
| 0.55 | gem; its light flares to 1 and rests at 0.35 |
| 0.70 | wordmark is struck left → right (soft-edged wipe); its glow flares to 1 and rests at 0.3 |
| 1.05 | the ribbon snaps open from the middle (`springBouncy`), the tails unfold |
| 1.30 | the motto is inked on |
| 1.30–2.50 | one storm-light sheen across the letters; then one every 8 s |
| 2.2–3.4 | the idle fades in: ribbon wave to full, fingers, chain sway, embers |
| 2.6 | the first hero in the slate |

`mode: .still` shows everything in place and idles at once (first hero at 1.2 s). The crest keeps the mode it first appeared with for its clock: the title screen flips `mode` to `.still` once the launch is done, and the idle must not jump. Everything runs on one `TimelineView` clock (60 fps), so a frame is a function of time. Reduce Motion pauses the clock: the crest assembles with plain fades and then holds still — no wave, no fingers, no embers, no heroes.

## Ribbon (2026-12-19)

One sheet, sliced into three layers (`Assets.xcassets/Crest`): the front band and the two folded tails, blood-red leather with stitched edges and rivets, nothing written on it.

- Model `nano_banana_3`, 2k, style anchor `Items/chest_godplate` (job `1c5bda93-1f54-4c55-9261-c03d3d8fe087`) as Image 1, the `ART_STYLE_GUIDE.md` template verbatim.
- Green key `#00FF00`: magenta is too near the red leather (guide §5). Key residue 0 px.
- Chosen sheet `c1fcf80b-9894-4276-adf9-f17fced9a04c`; alternate `32334d21-1054-4c2a-a479-e14cfedd4e00`.
- Concepts Art chose from: A forge plate (`7dc49fec-…`), **B ribbon** (`21f4899e-8221-4b1e-a6cb-f0bbd5f88f85`), C stone tablet (`8e2dfc85-…`).

| Asset | @3x px | Placement |
|---|---|---|
| `crest-ribbon-band` | 810 × 150 | the front band, 0.86 W wide |
| `crest-ribbon-tail-left` | 357 × 224 | tucked 200 px (at @3x scale) under the band, its top 25 px below the band's top |
| `crest-ribbon-tail-right` | 355 × 223 | mirror of the left |

Motion (`CrestRibbon`, shaders in `HexboundCrest.metal`): `ribbonWave` lifts each column of the whole ribbon — band, tails and letters together — along a travelling wave, `lift = amp · reach · (0.75 sin(xk − 2.4t) + 0.35 sin(0.53xk + 1.3t + 1.7))` with `k = 2π / (0.55 · width)`, `amp = 0.026 × band width` and `reach = 0.25 + 0.75 (|u − 0.5| · 2)^1.6`: pinned near the middle under the wordmark, free at the tails. `ribbonShade` multiplies colour by `1 + 2 · slope`, clamped to 0.75–1.25, so the folds catch the light. The tails also flutter ±3° on their own.

## Hand rig (2026-12-19)

`scripts/crest_hand_rig.py` cuts the left hand of `crest-claws` (the right one is the left mirrored, alpha IoU 0.98) into six layers on the hand's full 300 × 399 px canvas, so every layer lines up and every joint is a fixed point: `crest-hand-base` (palm and wrist), `-pinky`, `-ring`, `-middle`, `-index` (cut at the knuckle) and `-thumb` (its tip). Pivots in px: pinky (50, 159), ring (89, 135), middle (132, 123), index (181, 131), thumb (263, 157). The master stays in `scripts/crest-rig/` because the cut lines are in its pixels.

Motion (`CrestHands`): every 2.8 s the fingers drum the plate, little finger first, 0.13 s apart — lift (−4°, stretched 1.07 from the knuckle) 0.12 s, strike (+2°, 0.92) 0.08 s, settle 0.18 s. Every 7.5 s the hand grips the edge (+3°, 0.9) for 0.6 s. While a hero strains in the slate the fingers clutch (+2.5°, 0.93 at full push). The thumb never quite rests. The right hand runs 1.37 s behind the left.

## Soul in the slate (2026-12-19)

Art: "now and then the heroes' avatars behind the letters, as if they want to break out". Every 9 s a bundled paid skin (20 of them, shuffled each launch, `CrestSoul.order`) presses out of the plate's slate window behind the wordmark. The skins sit on one grid (`scripts/avatar_grid.py`), so one placement fits all: a 0.80 W square with its eye line at 0.318 W, just over the middle letters' tops.

The look, all code over the portrait (shaders in `HexboundCrest.metal`):

- `crestStone` maps the portrait's tones onto the slate (`crestSlateDark` / `Mid` / `Light`); its brightest spots — eyes, runes, gems — keep burning violet (`crestSoulEmber`).
- `crestRelief` cuts it into the stone with a light from the upper left; a second copy is laid over the plate as overlay, so the plate's grain runs through the face.
- A shadow under it falls further as it lifts; violet light (`crestSoulGlow`) leaks round it; a glare lights the eye line at the height of the push.
- `crestBulge` swells the face toward the viewer (7 % at full push); eight cracks run out from round the face (seeded per visit), violet light in them (`crestCrackGlow`), a dark broken edge and a hot seam.
- The whole crest trembles at each heave (±1.4 pt), the gem flares with it, the hands clutch.

Every layer is masked to the plate's hexagonal window — points (0.5, 0.279), (0.7275, 0.3663), (0.7275, 0.6251), (0.5, 0.7594), (0.2725, 0.6251), (0.2725, 0.3663), feathered 2 pt — one by one, so the overlay and the light blend with the plate under them.

| Seconds into the cycle | Beat |
|---|---|
| 0.0–1.4 | surfaces in the stone |
| 1.4–3.0 | pushes out, the cracks run, the light grows |
| 3.0–4.0 | strains three times; the crest trembles at each heave |
| 4.0–5.2 | sinks back, the cracks close |
| 5.2–9.0 | only the slate |
