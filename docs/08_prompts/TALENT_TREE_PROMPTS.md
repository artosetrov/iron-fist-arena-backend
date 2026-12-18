# Talent tree art — prompts and jobs (2026-12-18)

The forged talent tree (Hero → TALENTS): four node frames, a lane banner per path, the vault
backdrop. Approved by Art on the "Talent tree" canvas
(https://claude.ai/artifact/5ShpjvcQn3sjNg4sfyXo6G). Cut into `Assets.xcassets/TalentTree` by
`python3 scripts/talent_tree_assets.py <masters>`.

## How they were made

- Model: Higgsfield `nano_banana_3`, `4k`, aspect `4:1` (sheets) — the backdrop at portrait size.
- Style bible from `docs/08_prompts/ART_STYLE_GUIDE.md` verbatim (pen and ink, bold black
  outlines, one key light from the upper left), key background solid `#00FF00`.
- Anchors: frames and the warrior banners ride on the approved hero HP frame
  (job `5eabe24f-e02a-4265-a702-4db952605ca5`); the rogue, mage and tank banners ride on the
  warrior banner sheet (job `2656d434-db3f-4848-93f6-3547306bea7c`) so every banner has the
  same rod, cloth cut and size.
- Keyed with `scripts/ingest_generated_sprite.py` (`key_out`, `unmix_key_haze`, `bleed`) at
  4096-px sheet scale, sliced by alpha column gaps; 0 key residue.

| Piece | Job | Notes |
|---|---|---|
| Frames (stat ring, talent ring, keystone octagon, horned ultimate relic) | `314ea1b1-ddf5-4698-8652-d0bf60e693b9` | openings filled with key green |
| Warrior banners (Resilience oak, Faith sun, Executioner axe, Berserker skull) | `2656d434-db3f-4848-93f6-3547306bea7c` | |
| Rogue banners (Assassin dagger, Duelist rapiers, Saboteur poison flask) | `8658c8de-f228-4b1f-87f7-b6bf1a0518bb` | |
| Mage banners (Pyromancer flame, Arcanist star, Cryomancer snowflake) | `6f2d4691-9566-44e5-8afc-a839e253cf2e` | |
| Tank banners (Protector tower shield, Warden portcullis, Juggernaut bull) | `92b5d25e-cde0-415b-979d-f0d475535893` | |
| Vault backdrop | `9a41861b-8e5a-41c4-b8f8-c51c1774d6b3` | opaque, 3060×5440 |

Avoid green and magenta cloth: the key is green and the repo's other sheets key magenta.

## Frame prompt (sheet of four)

> Image 1 is the STYLE ANCHOR from the same game HUD set (an approved forged iron health bar
> frame): match its pen-and-ink linework, black outline weight, crosshatching, dark blued iron
> and antique gold materials and lighting exactly; do NOT copy its shape, its heart ruby or its
> layout. Pen and ink illustration of a sprite sheet of four separate empty socket frames for
> the nodes of a talent tree in a dark fantasy mobile game, seen perfectly straight on, flat, no
> perspective, standing in one row from left to right with wide empty gutters of background
> between them, each frame centred vertically in the image. Every frame is hollow: a band of
> forged metal around one empty opening, and the ENTIRE opening inside each frame is the same
> flat, solid bright green (#00FF00) as the background, with nothing at all painted inside it.
> Frame one, the smallest: a plain round ring of dark blued forged iron with a thin antique gold
> edge along its inner border and six small round rivets evenly spaced around it. Frame two, a
> little larger: a round ring of dark blued forged iron with a wider antique gold inner bevel and
> four small square iron studs at the top, bottom, left and right. Frame three, larger: an
> octagonal seal frame of heavy dark iron, each of its eight corners capped with a small antique
> gold plate, a thin gold bevel around the octagonal opening. Frame four, the largest, about
> twice as wide as frame one: a round relic frame of dark iron with a heavy antique gold rim,
> crowned at the top with a small spiked black iron crown flanked by two curled ram horns of
> bleached bone. The rings are even in thickness all the way round, about one sixth of each
> frame's width. [style tail]

## Banner prompt (sheet of three, per class)

> Image 1 is the STYLE AND SHAPE ANCHOR: four approved war banners from the same game. Match
> exactly their size, their shape, the short black iron rod with round iron finials at the top,
> the swallowtail-cut cloth, the frayed edges and small tears, the pen-and-ink linework, black
> outline weight, crosshatching, materials and lighting; do NOT copy their emblems or their
> cloth colours. Pen and ink illustration of a sprite sheet of three separate hanging war
> banners for the three paths of a `<class>`'s talent tree in a dark fantasy mobile game, seen
> perfectly straight on, flat, no perspective, standing in one row from left to right with wide
> empty gutters of background between them, all three the same size and the same shape as the
> banners in image 1: a short horizontal black iron rod with round iron finials at both ends at
> the top, and below it a tall narrow cloth banner hanging straight down, about three times as
> tall as it is wide, its bottom edge cut into a swallowtail notch. Each banner carries one bold
> simple painted emblem in its upper half; its lower half is plain cloth. Banner one: `<cloth>`
> with `<emblem>`. Banner two: … Banner three: … [style tail]

Style tail (both): *Bold black ink outlines on every element, … crosshatched ink shading, big
quiet shapes, lit by one key light from the upper left, warm bone-coloured key, cool slate-grey
shadows, no cast shadow on the ground, isolated on a flat bright green background, centred with
margin, comic book lineart style, crisp sharp black outlines, fantasy RPG rulebook illustration,
not a painting, not concept art, not a 3D render, no blur, no glow, no fog, no text, letters or
logos, no particles. The ENTIRE background is one flat, uniform, solid bright green colour
(#00FF00) edge to edge, no pattern, no stripes, no frame, no border.*

## Sizes in the app

| Imageset | Display | Notes |
|---|---|---|
| `talent-frame-stat` | 54 pt wide | socket ⌀ 0.667 of the width at (0.5, 0.495) |
| `talent-frame-talent` | 62 pt | ⌀ 0.677 at (0.501, 0.499) |
| `talent-frame-keystone` | 74 pt | ⌀ 0.676 at (0.497, 0.501), rounded-square socket |
| `talent-frame-ultimate` | 100 pt | ⌀ 0.62 at (0.497, 0.54) — the crown sits above the ring |
| `talent-banner-<class>-<lane>` | 46 pt wide | warrior: resilience faith exec berserk; rogue: asn duel sab; mage: pyro arc cryo; tank: prot ward jug |
| `talent-vault-bg` | 402 pt wide, JPG | behind the tree at 62 % under two dark gradients |

The socket numbers live in `TalentNodeKind.socket`; the script prints them when the frames
are recut.
