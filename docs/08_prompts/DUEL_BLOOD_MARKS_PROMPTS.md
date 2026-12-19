# Duel blood marks — prompts and job (2026-12-19)

Art, 2026-12-19, on the duel screen: "I see the background of the blood asset, and the assets need
to be more varied — now it's as if there are only these."

- The marks a blow leaves on a portrait (`DiceStrikeMarksView`) were one painting, `fx-blood-mark`,
  set left and right in turn. Now there are six: `FX/fx-blood-mark-1…6`. Each mark takes a painting
  the portrait doesn't already show, mirrored or not, 0.82–1.05 of the size (1.05–1.2 on a crit),
  turned up to ±12°.
- The stains on the table (`DiceBloodSplat`) are drawn in code, not painted: six big splats and
  eight drops, each seed with its own number of blots, satellites and streaks. The pale squares
  around them were the plane's highlight and reflection showing through the see-through texels; the
  empty texels are now cut out (`opacityThreshold`).

## The sheet

- Model: Higgsfield `nano_banana_3`, `4k`, aspect `3:2` (4992×3328), job
  `076dab7f-d13d-4cfe-9b61-1a46a118b8e2`.
- Anchor: the old `fx-blood-mark` on flat green, upscaled ×3 (media `de695dbd-3e2f-485b-a4dc-b73ec45edae4`).
- Key: green `#00FF00` — magenta sits too close to the crimson and the pink highlights.
- Cut: the 3×2 grid by cells (nothing crosses a cell edge), then
  `python3 scripts/ingest_generated_sprite.py <cell> fx-blood-mark-N --pt 100 --key 00FF00 --margin 12 --out …/FX`.
  Tiny droplets came out olive (blood blended into the green key); pixels with `G ≥ 0.75·R` and
  `B ≤ 0.7·G` (brighter than 70) were recoloured to the marks' blood, then re-quantised.

## Prompt

> Image 1 is the STYLE ANCHOR: an approved blood mark from the same game. Match its pen-and-ink
> linework, its black ink outline weight, its deep crimson and dark wine-red colours, its pale wet
> highlight streaks and its crosshatching exactly; do NOT copy its shape. Pen and ink illustration of
> a sprite sheet of six separate blood marks left on a fighter's portrait by sword blows in a dark
> fantasy mobile game, seen perfectly flat and straight on, no perspective, arranged in a grid of
> three columns and two rows with wide empty gutters of background between them, each mark centred
> in its own cell, all six about the same overall size. Every mark has a different shape: one, a
> heavy round blot with two short drips running straight down; two, a long diagonal smear swiped by a
> blade, ragged at both ends, with a few droplets beside it; three, a burst splash with a dense crown
> of spatter droplets thrown outward and no drips; four, a narrow blot with one long thin drip running
> far down; five, a cluster of three small blots of different sizes with tiny drips; six, a
> crescent-shaped spray of fine droplets and dots curving across its cell. Every drip runs straight
> down. Bold black ink outlines on every element, colored with deep crimson and dark wine-red tones
> with pale pink wet highlight streaks, lit by one key light from the upper left, warm bone-coloured
> key, cool slate-grey shadows, no cast shadow on the ground, isolated on a flat bright green
> background, centred with margin, comic book lineart style, crisp sharp black outlines, fantasy RPG
> rulebook illustration, not a painting, not concept art, not a 3D render, no blur, no glow, no fog,
> no text, letters or logos. The ENTIRE background is one flat, uniform, solid bright green colour
> (#00FF00) edge to edge, no pattern, no frame, no border, no grid lines.

Fire, ice, poison and lightning still have one mark each (`fx-<element>-mark`); `markVariants` is
where a new set goes.
