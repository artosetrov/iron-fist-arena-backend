# Boss flow and daily quests — backdrops (2026-12-20)

Art's picks from the canvas "Hexbound — кит v2 и экраны" (2026-12-20): the die sheet К1/К2, daily quests Д1 and
the whole boss flow Б1–Б6. Screens and cinematics: `Hexbound/CLAUDE.md` → Motion System → *Boss flow*;
canvas notes: project doc `claude/BOSS_FLOW_DICE_QUESTS_PROTOTYPE_2026-12-20.md`.

Model `nano_banana_3` (Higgsfield), 9:16, 2k → 1530×2720, the `SCREEN_BACKDROPS_PROMPTS.md` template (common tail),
anchors `175e7278-3494-4479-9fe5-d89702f31dd7` (`bg-hall-of-champions`) + the quest board below. Shipped as JPEG
imagesets, @3x 1530×2720, @2x 1020×1813, @1x 510×907, quality 76.

| Asset | Where | Job | Alternate |
|---|---|---|---|
| `bg-pit-training-camp` | Training Camp boss pit: the dungeon screen, the dossier, the intro, the shatter, the awakening (`BossPitBackdrop`) | `8d18613c-381a-4058-9a8f-129ad5f9e7c9` | `76f5342b-9ed5-4a8c-985c-821e9b08c36d` |
| `bg-quest-board` | Daily quests (`ScreenBackdrop`) | `555cc2d2-d4ec-4eeb-8087-1cbf3cc74624` | `73ac6d52-…` |

`bg-quest-board`: a room with the quest board, the template's tail, anchor `bg-hall-of-champions`; the full prompt is
stored with its job.

## Boss pit — `bg-pit-training-camp`

> Pen and ink illustration of a training camp boss pit at night seen from the arena floor, a round sunken sand arena with a low ring of rough grey stones and a weathered wooden palisade behind it, a heavy iron-banded wooden gate with hanging chains in the back wall, two tall iron braziers at the left and right edges with flat orange flames, tattered blood-red training banners on poles, a battered straw training dummy and a weapon rack with practice swords at the far side, old dented shields and broken spears near the walls, the sand floor in the middle wide, empty and flat with faint scuff marks and a few cracked flagstones so a large creature can stand there, a dark night sky with a flat crescent moon and silhouetted pine trees in the upper third, bold black ink outlines on every element, colored with muted earth tones of gray stone, brown oak, dark iron and bone with ember orange and blood red accents, lit by one key light from the upper left, warm bone-coloured key, cool slate-grey shadows, no cast shadow on the ground, full-bleed vertical scene for a mobile game screen background, same drawing style, line weight and palette as the reference images, the upper third darker and quiet, the middle and lower parts calm with big quiet shapes so interface panels can sit over them, comic book lineart style, crisp sharp black outlines, fantasy RPG rulebook illustration, not a painting, not concept art, not a 3D render, no blur, no glow, no fog, no text, letters or logos, no people, no particles

The boss stands on the middle of the sand: the screens put its feet at 0.62–0.66 of the screen height.

### Pits for the other dungeons

`BossPit.asset(for:)` looks for `bg-pit-<dungeon id with hyphens>` (`bg-pit-desecrated-catacombs`, …). Same
prompt, the dungeon's own place and accents (the trail map prompts in `DUNGEON_TRAIL_MAPS_PROMPTS.md` describe each),
the floor in the middle empty. Until one ships, the dungeon falls back to its boss's corner of the trail map
(`BossLairBackdrop`).

## Sprites the cinematics reuse (no new art)

`rush2-map-seal` (the seal a boss sleeps under), `gate-seal-broken` (cracked, then burst into quarters), `crest-chain`
(the four chains, tiled), `fx-slash`, `fx-crack-great` (cut to the boss's own outline in code), `fx-chip-1…4`,
`fx-dust-1…3`, `fx-ring`, `fx-sparks`, `rush2-stamp-slain` (the Descent's approved worded stamp), `card-frame-1`
(the dossier's card), `hero-level-seal`.
