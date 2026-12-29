# Game glyphs: the icons that replaced the system's symbols (2026-12-28)

> **Status**: `canonical`. Assets: `Assets.xcassets/GameGlyphs`, cut by `python3 scripts/game_glyph_assets.py <masters>`.

Art, 2026-12-28, with a screenshot of the shop's "Failed to Load" (a red system triangle, a system arrow on Retry): "иконки все кастомные". Every icon a player sees is the game's own; names and art are paired in `GameIcon.painted`, `scripts/check_painted_icons.py` keeps it so.

Model `nano_banana_3`, 2K. Full prompts are stored with their jobs.

| Master | What | Higgsfield job |
|---|---|---|
| `marks.png` | 20 signs cut from bone on black, 5 × 4 (cross, plus, minus, check, chevron, arrow, refresh, dots, i, !, ?, search, eye, eye shut, star, hollow star, flag, swap, clock, lock) | `4d40cf7f-f5aa-4b3f-8f1c-7c5812d19bf2` |
| `things.png` | 16 pictures, 4 × 4 (warning, broken gear, door, trash, stranger, blood, leaf, paw, spider, snake, moon, paint, empty purse, stool, empty bowl, broken hourglass) | `3e22facd-bd69-4673-911f-67a0aaa5cc0b` |
| `hands.png` | 9 pictures, 3 × 3 (thumbs up, laughing skull, shocked skull, waving bones, stop, boot, broken bolt, whirlwind, letter) | `3aa7fe52-4b0a-48d2-8c87-e3d4a4d68c31` |
| `pigeon.png` | the dead messenger pigeon: no connection (1K) | `7a246a38-12e6-4825-9166-7abb4e1761d8` |

Style anchors: `icon-helmet` `da7cacb1-95a8-43f6-bc09-376a55738353` and `icon-sword` `fe306996-1e6e-44c6-bba1-d424c654131a`; the pigeon also carries `things.png`.

- **A sheet, not one call per icon**: kit-mates in one picture share line, light and weight. "Strict 4 by 4 grid with wide empty gutters, never touching another" was enough for the cutter.
- **Signs are drawn almost white on black** so that their light becomes the alpha: they take any text colour and the cracks stay see-through. Turned variants (left, up, down, out) are made by the script.
- Black subjects (spider, hood) are lifted in the script (`LIGHT`), or they drown on the dark screens.
- What the catalogue already had is reused: seals, crests, `fx-forge-hammer`, `lore-book`, item and race icons.
