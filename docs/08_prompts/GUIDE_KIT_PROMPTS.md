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

Scene introductions reuse the painted onboarding panels: `onboarding-tavern-keeper` (Grothmund), `onboarding-arena-battle` (Arena Master), `onboarding-merchant-meet` (Merchant).

## Prompt shape

Each prompt opens with the anchor sentence ("Image 1 is the STYLE ANCHOR … Image 2 is the approved button sheet forged by the same smith: match their pen-and-ink linework … do NOT copy their shapes or layout"), describes the pieces with wide magenta gutters, says hollow parts are "the same flat solid magenta (#FF00FF) as the background", and ends with the style-bible tail verbatim (key light from the upper left, warm bone key, slate shadows, no cast shadow, comic book lineart, no blur / glow / fog / text / particles, flat magenta edge to edge). Full texts are in the Higgsfield history under the job ids above.

## Rules

- AI paints, code rules: the halo, the pulse, the press, the ripple and all text are code.
- No scale animation: the ring grows by its frame, the gauntlet moves by offset.
- Reduce Motion: everything holds still.
