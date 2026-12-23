# Forged UI kit «Плита» — prompts and pipeline (2026-12-18)

The painted interface kit (Art: "все элементы были кастомные … кнопки, плашки, модальные окна и их фон, прелоудеры … UI кит со всеми
состояниями"; then "все кнопки должны быть из ассетов … и не только кнопки, все элементы интерфейса"). Of three button directions on
the canvas Art picked **A «Плита»**: a slab of forged metal with cut corners and rivets.

Canvas (every piece, size and state, live): https://claude.ai/artifact/DiQfTKSUgYUMN5DLGzB5xZ
Code: `Theme/ForgedKit.swift`, `Theme/ButtonStyles.swift`, `Views/Components/ForgedSeal.swift` · assets: `Assets.xcassets/ForgedKit/`
· exporter: `scripts/ui_kit_assets.py` · cutting scripts and the prompt texts: `scripts/ui-kit/` (see its README).

## Pipeline

1. Higgsfield `nano_banana_3`, 4k, `thinking_level: high`, PNG, the ART_STYLE_GUIDE template verbatim (`prompts.tail()`), key `#FF00FF`.
   References (`image_references`, the value is a job id): **Image 1** = the approved iron ribbon (`dice-ribbon-iron`, job
   `69dd6457-e75f-47c8-a42f-8a51b76c3dc9`) on every call; **Image 2** = the approved A button sheet once it existed, so new pieces look
   forged by the same smith; **Image 3** = the colour plates where enamel is used. A state (pressed, disabled) is an *edit*: the
   approved sheet goes in as Image 1 with "redraw this exact sheet as its … state, change only …".
2. **What makes a plate stretchable** (in the button prompts): every face is blank; the long middle is plain and identical along its
   length, all ornament sits on the two ends. Cut into a left cap, a seamless tile and a right cap; the caps keep an alpha fade on
   their inner edge and are drawn over the tiled middle, so no seam shows at any width.
3. Key with `scripts/ui-kit/key.py` (the steps of `ingest_generated_sprite.py`; 0 key residue on every sheet). **Purple does not
   survive a magenta key** — the amethyst plate came out charcoal; `rekey.py` restores the raw paint inside the plate's outline.
4. Cut with the scripts in `scripts/ui-kit/` (parts land in `out/`), then `collect_masters.py`, then
   `python3 scripts/ui_kit_assets.py <masters>` → imagesets (`fk-…`, palette-quantised, @1x/@2x/@3x) and `ForgedKitMetrics.swift`.
5. The seal's parts are cut as squares centred on their own axis (centres from the round holes, to a fraction of a pixel), so a
   layer does not wobble when it turns.

Not painted, on purpose: the Apple and Google sign-in buttons — both brands set the look of their own button.

## Jobs

| Sheet (`gen/<name>.png`) | Job | Holds |
|---|---|---|
| `A-slab` | `86ed312a-b4bd-44ea-8bc1-0fe6c7a3bea6` | the three base plates: gold, iron, outline (3:1 strip each) |
| `A-pressed` | `0921dad7-8d59-4a78-a94c-8ef7dc9de04c` | edit of `A-slab`: faces sunk and darker |
| `A-disabled` | `20dcab87-637c-41e3-b05f-5a37615388a9` | edit of `A-slab`: gold gone, lead grey |
| `A-families` | `9bf0d35c-862d-4a4a-8747-f29b12141ca2` | crimson, cobalt, amethyst enamel plates |
| `A-families-pressed` | `c159fe36-ecca-4e38-a371-b1073d9e3481` | their pressed state |
| `A-families2` | `e0fd1a67-6374-434b-a8ee-612538e6fee9` | violet (unused), emerald, ember |
| `A-families2-pressed` | `3703bc8f-d6d0-4adc-9732-8be993db0808` | their pressed state |
| `icons` | `02b3245f-9c78-4a3c-8022-8faab3490bfa` | icon plates: square iron, square gold, round stud |
| `icons-pressed` / `icons-disabled` | `98cc6062-06b4-4978-8142-8b29130bbe8e` / `9130c1a3-9bab-4692-97be-c0eb30d1234c` | their states |
| `A-panel` | `b88ddcfd-6e2e-4ccf-b2e2-7f8f4664955b` | the panel (9-slice) and the divider rail with its boss |
| `A-bars` | `9016be38-be5e-4480-98e7-cd11dc18ae49` | progress bar: forged frame, gold fill, bed |
| `A-controls` | `adc4aab9-fcff-4042-92f0-d3a4af0a3a00` | switch track off / on, red stud, check, cross, plus |
| `A-seal-parts` | `f47dd0dd-ee6b-4642-b9bb-3dd96ef3402c` | loading seal: hex frame, ring (replaced), gear, disc (unused), core stone |
| `A-seal-dial` | `6e0a6ff5-92e5-4493-ae9f-18559e4e4f16` | the seal's dial: diamonds and tally strokes |
| `combat-plaques` | `b1058d6b-4a95-4c3f-b41a-ac874a9b9e09` | duel outcome plaques: hit, crit (fanged), pierce (notched), miss |
| `combat-shields` | `f08c5732-8892-4aea-9df6-f417d2eeff41` | the block shield: tall, wide, broken into four shards |
| `combat-bits` | `ccb70fcf-6ac1-4377-a9c1-af95d1f7963f` | first-strike seal, focus pip off / on, chevron, two bursts (being redone), cycle arrow, tag |
| `fx-blood`, `fx-fire`, `fx-ice`, `fx-poison`, `fx-bolt` | `7649bd2d-ac04-4984-a695-aadbe1359ff3`, `926cc95b-0a8f-4b8f-b813-c974cc8137b6`, `64bd942e-313f-4a4e-b3f8-f6bca5bee67a`, `ef314fce-52a5-4a25-af8e-d888b368eb43`, `abce79ad-b92c-444b-baaa-b37234505516` | battle effects per element: burst, great burst, six pieces of debris, the mark left behind (Image 2 = the matching HP-bar effect sheet) |
| `fx-shared` | `4136f9cd-5d34-4f4f-b918-c0df0dd07763` | cracks, steel sparks, shock ring, dust, slash, stone chips |

Closed directions, kept for the record: B «Скоба» buttons `ba57027a-95ff-44f5-b599-34dd2466ba73`, panel
`40d25332-ec46-4ad3-82c9-cc8388ab334e`; C «Клык» buttons `cfddb40d-0502-45c0-bcfe-d14d8935a583`, panel
`f6ac08b5-8ae8-4925-bc08-bd325079a095`.

Two things the sheets taught:

- **The first seal ring came back engraved with real runes** (Elder Futhark, among them two zigzag "sig" marks side by side). That
  does not ship. The dial was redrawn with invented marks only — diamonds and tally strokes — and the word "rune" is out of the
  prompt. The six-pointed star disc of the same sheet is not used either.
- One prompt for the second colour sheet was refused by the provider's filter; reworded with two references and no hex codes it passed.

## The kit in the app (first wave)

| Asset | Size @1x | Notes |
|---|---|---|
| `fk-plate-<family>[-pressed]-<l\|m\|r>` | 56 pt tall; caps 50×56, tile 61×56 | families gold, iron, smoke (outline), crimson, cobalt, amethyst, ember. Drawn at any height; the tile repeats |
| `fk-plate-disabled-*`, `fk-plate-smoke-disabled-*` | same | one grey plate for every filled family; the outline keeps its own |
| `fk-icon-<iron\|gold\|round>[-pressed\|-disabled]` | 56 pt | icon buttons, the close stud, the switch's knob; also what a plate narrower than 1.45 × its height becomes |
| `fk-panel`, `fk-panel-sm` | 105 pt (30 pt corners), 77 pt (22 pt) | 9-slice, `resizingMode: .tile` |
| `fk-divider-<l\|m\|r>`, `fk-divider-boss` | 12 pt rail | 3-part like the plates |
| `fk-bar-frame-<l\|m\|r>` | 30 pt | the frame over `fk-bar-bed` and `fk-bar-fill` (20 pt strips); `fk-bar-fill-neutral` is tinted in code |
| `fk-switch-<on\|off>`, `fk-mark-cross` | 32 pt, 24 pt | |
| `fk-seal-<frame\|gear\|dial\|core>` | for a 180 pt seal | squares centred on the part's axis |

The masters hold more than the bundle does (emerald and violet plates, the red stud, check and plus marks, the duel pieces): a piece
is exported when code starts to draw it — add it to `scripts/ui_kit_assets.py`.

## Not done yet

- Duel pieces (plaques, shields, seal, pips, chevron, arrow, tag) are cut and on the canvas, not in the app.
- Battle effects: the sheets are generated; they are being cut and staged on the canvas before any code.
- Hand-rolled modals (about thirty), buttons built in place (`.plain`, `.scalePress`), inline progress bars, text fields,
  tooltips, screen headers and rings still use the code-drawn ornamental system.
