# Arena spoils card: the bounty notice, the cross, the seal (2026-12-26)

Art on the arena victory card: "the stars are extra, and all of it could be cooler". He approved the prototype (the canvas "Hexbound: карта победы на арене") and asked for it in the game. Code: `Views/Components/ArenaSpoils.swift`; what the card is: `docs/07_ui_ux/REWARD_CARDS.md`, *The spoils card*.

> **2026-12-28:** the notice and the cross left this card for the rival's coffin (`ARENA_COFFIN_PROMPTS.md`). The notice is still used by the quest board (`QuestBoardDone.swift`), the seal and the ribbon by this card; the cross is out of the app and the script no longer cuts it. What is said below of the print, the window and the cross is history.

Three new painted pieces, on one sheet so they share light, line and blood. Nothing on them is text: the rival's name, the line under it, "First win" and the multiplier are set in code.

| Asset (`Assets.xcassets/RewardArt/`) | What | Size |
|---|---|---|
| `reward-bounty-notice` | a blank bounty notice on two forged nails, a double ink line round its portrait window | 200 × 283 pt |
| `reward-bounty-cross` | a cross slashed in two strokes of blood, with drips | 160 × 159 pt |
| `reward-seal-blank` | a wax seal with a blank centre | 60 × 60 pt |
| `reward-first-win-ribbon` | the torn crimson ribbon: the Library's `lore-ribbon-0`, copied so the card does not depend on the Library's art script | 151 × 41 pt |

## The sheet

- Model: Higgsfield `nano_banana_3`, `4k`, aspect `3:2` (4992 × 3328), `thinking_level: high`, job `17e29cba-254e-4542-a0c5-9ece799f2f0a`. One generation, no re-rolls.
- Anchors (`image_references`, by job id): Image 1 the duel's blood marks `076dab7f-d13d-4cfe-9b61-1a46a118b8e2`, Image 2 the message parchment `7359f5ca-4e47-4150-8417-42bfc930a1dc`.
- Key: green `#00FF00`, as for the blood marks: magenta sits too close to crimson.

## Prompt

> Image 1 is the STYLE ANCHOR: approved blood marks from the same game. Match its pen-and-ink linework, its black ink outline weight, its deep crimson and dark wine-red colours, its pale wet highlight streaks and its crosshatching exactly; do NOT copy its shapes. Image 2 is the PAPER ANCHOR: an approved parchment sheet from the same game. Match its warm beige and pale tan paper tones, its sepia ink line and its paper grain exactly; do NOT copy its shape. Pen and ink illustration of a sprite sheet of three separate objects for the interface of a dark fantasy mobile game, seen perfectly flat and straight on, no perspective, with wide empty gutters of background between them, nothing touching and nothing overlapping. LEFT, filling the left half of the image from top to bottom, tall and upright: one blank bounty notice, a single rectangular sheet of old parchment about two thirds as wide as it is tall, hung on two crude hand-forged black iron nails driven through its two top corners, the sheet sagging very slightly between the nails, its bottom edge ragged and torn, one lower corner curled up, small burn holes and nicks along the sides, dark greasy stains and one dirty thumb smear near the edges, two short knife cuts; in its upper two thirds a large blank upright rectangular window drawn with a rough hand-ruled double ink line, completely empty inside, plain clean paper, where a portrait is printed later; below the window the paper is completely empty and clean; no writing, no drawing and no marks anywhere in the middle of the sheet. TOP RIGHT: one big cross mark made of exactly two rough diagonal strokes slashed with a wide dry brush loaded with dark blood, crossing in the middle, each stroke ragged and split at both ends with dry-brush streaks, heaviest where the two strokes cross, a few droplets thrown beside them and two short drips running straight down from the crossing; nothing behind it and nothing under it. BOTTOM RIGHT: one round wax seal seen from straight above, dark crimson sealing wax pressed flat, an irregular squeezed-out rim with small lobes and one hairline crack, a raised ring just inside the rim, and a completely blank smooth round centre with no emblem, no stamp and no symbol, because a number is typeset on it later. Bold black ink outlines on every element, colored with warm beige and pale tan parchment tones, dark iron grey, and deep crimson and dark wine-red accents, lit by one key light from the upper left, warm bone-coloured key, cool slate-grey shadows, no cast shadow on the ground, isolated on a flat bright green background, centred with margin, comic book lineart style, crisp sharp black outlines, fantasy RPG rulebook illustration, not a painting, not concept art, not a 3D render, no blur, no glow, no fog, no text, letters or logos, no particles. The ENTIRE background is one flat, uniform, solid bright green colour (#00FF00) edge to edge, no pattern, no stripes, no frame, no border.

## Cutting

```bash
python3 scripts/arena_spoils_assets.py <sheet.png>
```

It keys the sheet with the steps of `ingest_generated_sprite.py`, cuts the three regions, repaints the olive droplets in the blood's colour (the fix from `DUEL_BLOOD_MARKS_PROMPTS.md`: 15,080 px on the cross, 372 px on the seal), and writes the three imagesets at @1x / @2x / @3x. Key residue on this sheet: 0 px on every piece.

It also measures the notice's portrait window and prints it: `x 104..609, y 151..654 of 710 × 1005`. Those shares are `ArenaSpoilsLayout.window*` in `ArenaSpoils.swift`. A new sheet means pasting the new numbers there.

The PNGs in the repository are the script's cut of this sheet, palette-quantised with the script's own `imagequant` settings (it does that itself when the module is installed; where it ran, it was not, so the lossless pieces were quantised after).

## How the code uses them

- **The print.** The rival's portrait is laid into the window with no colour, its blacks lifted to the ink `#3B2617` (invert, multiply by `DarkFantasyTheme.bountyInkInverse`, invert back), then multiplied into the paper at 0.93. The notice, the print and the cross are one compositing group, so nothing multiplies into the scene behind.
- **The cross** is multiplied over the print at 0.8, turned 3°: the face stays readable through the blood.
- **The seal** carries the first win's multiplier ("×2", the server's figure) in Oswald, bone on wine; the ribbon "First win" in Pirata One.
