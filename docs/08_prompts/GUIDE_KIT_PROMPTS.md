# Guided tutorial kit — prompts and pipeline (2026-12-21)

Art: "больше детализации в туториал: фоны, стрелки, всё кастомное; затемняется экран, выделен только объект куда кликать и стрелка — ведём пользователя за ручку". Canvas: https://claude.ai/artifact/NC8cy8pjGU7QXinabk71bD ("Hexbound — Туториал за ручку").

Code: `Tutorial/GuideManager.swift` (steps, anchors, progress), `Tutorial/GuideOverlayView.swift` (veil, brackets, gauntlet, arrow, speech box). Assets: `Assets.xcassets/Guide`, written by `scripts/guide_assets.py <masters>`.

## Pipeline

Same as the «Плита» kit (`UI_KIT_PROMPTS.md`): Higgsfield `nano_banana_3`, 2k, `thinking_level: high`, PNG, magenta key; references = the iron ribbon anchor `69dd6457-e75f-47c8-a42f-8a51b76c3dc9` and the A-slab sheet `86ed312a-b4bd-44ea-8bc1-0fe6c7a3bea6`. Keyed with the steps of `ingest_generated_sprite.py` (`key_out` → `unmix_key_haze` → `bleed`), cut by connected parts (dilate 6 px, drop parts under 4 000 px²), sorted by row then x.

| Sheet | Job | Pieces → asset |
|---|---|---|
| pointer | `6c86d7c0-9058-48e0-97e7-285d3e1ac48f` | gauntlet pointing down → `guide-gauntlet` (fingertip at 59 % of its width); forged gold arrow → `guide-arrow`; hollow target ring → `guide-ring` |
| frame | `fb7b8989-2229-425f-8949-bc634e3d7d49` | four L brackets → `guide-corner-tl/tr/bl/br` |
| dialog | `8b1a704b-d519-460c-911c-673e1f7299b4` | speech panel → `guide-panel` (9-slice, caps 22 pt); portrait socket on a chain → `guide-socket` (hollow, the face sits under it); gold name tab → `guide-nametab` (3-slice, caps 30 pt) |
| — | procedural | `guide-veil`: dark warm smoke (three octaves of blurred noise + vignette), no model |

Scene introductions (2026-12-24, Art: "grim, nasty and cool, in the game's style"; they replaced the comic onboarding panels). The host of each place leans over his counter at the player. `nano_banana_3`, 2k, 3:4, thinking high; references = the intro film's scene, the boss sheet `460316cd-cf32-4052-b7f3-4623d3e14f83` as the ugliness anchor, and the NPC's own portrait. Keep the subject in the upper two thirds: the bottom fades into the veil and the speech box covers it.

| Asset | Job |
|---|---|
| `guide-scene-tavern` | `831e563e-8c65-4319-a79c-5fcf730e2eed` |
| `guide-scene-arena` | `a449c934-a2de-4ccb-8f77-41a5d38f772c` (spare, knight against orc: `254c9331-ccf1-42fd-a97e-01d317051be6`) |
| `guide-scene-merchant` | `9e3001d6-f460-4953-92b5-1f1e55c121fa` |

Every line is voiced (`scripts/npc_voice`, sources `guide:*`). Edit a line in `GuideManager.swift` and it goes silent until it is recorded again; a line with numbers has numberless recordings in the step's `voice:`.

## Prompt shape

Each prompt opens with the anchor sentence ("Image 1 is the STYLE ANCHOR … Image 2 is the approved button sheet forged by the same smith: match their pen-and-ink linework … do NOT copy their shapes or layout"), describes the pieces with wide magenta gutters, says hollow parts are "the same flat solid magenta (#FF00FF) as the background", and ends with the style-bible tail verbatim (key light from the upper left, warm bone key, slate shadows, no cast shadow, comic book lineart, no blur / glow / fog / text / particles, flat magenta edge to edge). Full texts are in the Higgsfield history under the job ids above.

## Rules

- AI paints, code rules: the halo, the pulse, the press, the ripple and all text are code.
- No scale animation: the ring grows by its frame, the gauntlet moves by offset.
- Reduce Motion: everything holds still.
