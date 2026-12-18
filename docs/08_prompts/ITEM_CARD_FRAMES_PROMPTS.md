# Item card frames and card face (2026-12-18)

Art for the painted item card (`Views/Inventory/ItemModalCard.swift`, filled by
`ItemDetailSheet`): five frames, one per rarity, and the leather card face. Chosen on the
"Hexbound — Item cards" canvas (2026-12-17). Nano Banana 2.1 via Higgsfield, 2K, `9:16`,
thinking `high`.

| Asset | Job | Key | Reference |
|---|---|---|---|
| frame common (oak, black iron) | `7768c65f` | magenta | hero card frame tier 1 |
| frame uncommon (bronze, emerald) | `fc12e96d` | magenta | hero card frame tier 2 |
| frame rare (silver, sapphire) | `a9afe7f6` | magenta | hero card frame tier 3 |
| frame epic (dark gold, horns, amethyst) | `a51d096a` | green (purple subject) | hero card frame tier 4 |
| frame legendary (gold, wings, amber) | `2175fd02` | magenta | hero card frame tier 5 |
| card face (leather, arcane circle) | `0358481e` | none | — |

## Prompt — frames

The style bible goes on verbatim; `{tones}`, `{accent}`, `{details}`, `{key}` per rarity.

> Pen and ink illustration of an empty tall portrait-format item card frame: a slim
> rectangular border almost twice as tall as it is wide, with a raised crest at the top
> centre, four ornate corner pieces, a small ornament at the bottom centre, and long
> straight left and right side rails that are plain and identical along their whole middle
> section with no ornaments on them, no round socket or medallion in any corner, bold black
> ink outlines on every element, colored with {tones} and {accent} accents, {details}, lit
> by one key light from the upper left, warm bone-coloured key, cool slate-grey shadows, no
> cast shadow on the ground, isolated on a flat {key} background, centred with margin, one
> subject only, comic book lineart style, crisp sharp black outlines, fantasy RPG rulebook
> illustration, not a painting, not concept art, not a 3D render, no blur, no glow, no fog,
> no text, letters or logos, no particles. The frame is hollow: the whole area inside the
> frame is the same flat {key} colour as the background. The ENTIRE background is one flat,
> uniform, solid {key} edge to edge, no pattern, no stripes. Same metalwork style, line
> weight and rendering as the reference card frame, but no round socket, and the frame is
> taller and narrower.

| Rarity | tones | accent | details |
|---|---|---|---|
| common | dark weathered oak wood and black riveted iron | dull grey iron | wooden planks bound with black iron straps and rivets, the crest is a small plain iron shield boss with no gem, simple iron corner brackets |
| uncommon | aged bronze and brass | emerald green | riveted bronze plates with thin engraved border lines, the crest holds one faceted emerald in a bronze setting, bronze corner plates with one small emerald stud each |
| rare | polished silver steel and pale grey | sapphire blue | bevelled silver rails with two engraved border lines, the crest holds one faceted sapphire flanked by two small sapphires, silver filigree corners with a small sapphire in each |
| epic | blackened gold and dark bronze | violet amethyst | dark gold filigree corners with small amethyst studs, two curled dark horns flanking the crest, the crest holds one large faceted amethyst in a claw setting |
| legendary | rich polished gold and warm brass | fiery amber topaz | the crest is a pair of spread golden wings around one large faceted amber topaz, ornate gold filigree corners with small amber studs, a small golden laurel at the bottom centre |

## Prompt — card face

> Pen and ink illustration of a card face surface texture that fills the whole image edge
> to edge: deep indigo-black aged leather with faint engraved geometric arcane lines and
> soft worn mottling, bold black ink outlines on every element, colored with deep indigo,
> charcoal and slate tones and faint muted bronze accents, quiet large shapes with very low
> contrast so text stays readable on top of it, lit by one key light from the upper left,
> warm bone-coloured key, cool slate-grey shadows, comic book lineart style, crisp sharp
> black outlines, fantasy RPG rulebook illustration, not a painting, not concept art, not a
> 3D render, no blur, no glow, no fog, no text, letters or logos, no particles, no frame, no
> border, no objects

## Ship

1. Key the frames (magenta, or green for the epic one) and crop to the metalwork, 1080 px
   wide: `frame-<rarity>.png` in one folder, with the raw `card-face.jpg`.
2. `python3 scripts/item_card_frames.py <dir>` — re-lays each frame for a 370 pt card at
   @3x (corners, crest and bottom ornament at one scale, plain bars filled from a plain
   column, rails tiled with mirrored copies of their plain middle), despills the green
   one, writes `Assets.xcassets/ItemCardFrames/item-frame-<rarity>` and
   `item-card-face` at @1x/@2x/@3x, and prints the cap insets, crest rise and ornament
   drop for `ItemModalCardStyle`. New art: measure `PIECES` in the script first.
3. Approve on the assembled card at display size, every rarity.

The frames carry no glow, shadow or text: the rarity glow, the light rays, the shadows and
every word on the card are drawn in code.
