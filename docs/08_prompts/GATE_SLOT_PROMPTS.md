# Gate hero select — card slot and crypt backdrop (2026-12-20)

Art asked for a darker gate backdrop with a real slot in the wall that each
selected hero card settles into, so all the focus is on the card.

## Assets

| Asset | Source job | Notes |
|---|---|---|
| `gate-card-slot` | `0cbae66b-314e-4fb1-a9f2-844332f21285`, upscaled `bf7be118-df61-42aa-8fea-612ad9b6b3f2` | Iron card socket: claw clamps, horned skull crest on top, rune lock below. Magenta keyed, cropped to the frame. 430pt @1x/2x/3x. Void edges measured into `SlotArt` in `CharacterSelectionView.swift`. |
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
