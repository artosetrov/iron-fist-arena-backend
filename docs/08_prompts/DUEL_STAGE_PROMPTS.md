# Duel stage — curtain, valance, VICTORY / DEFEAT banners (2026-12-20)

Art's brief: the duel opens on a curtain with both hero cards that parts on the table; at the end the loser's card shatters and a generated, animated victory / defeat banner drops before the result window. Code: `Views/Combat/Dice/DuelStage.swift`. Words are typeset in code on each banner's blank band (`DarkFantasyTheme.duelVerdict`, `DescentInkedTitle`).

Model nano_banana_3, style anchor = approved iron ribbon job `69dd6457-e75f-47c8-a42f-8a51b76c3dc9` (`image_references`), `ANCHOR_RIBBON` preamble + style bible `tail("magenta")` verbatim. Keyed with `scripts/ingest_generated_sprite.py` (`key_out` → `unmix_key_haze` → `bleed`), cropped to bbox.

| Asset (`DuelStage/`) | Job | Aspect | @1x pt | Notes |
|---|---|---|---|---|
| `duel-banner-victory` | `f3092812-50e5-458d-ba59-520251a67ef4` | 3:4 | 240 wide | blood-red velvet, gold fringe, crown + laurel + crossed swords; band centre 26.5 % of the height |
| `duel-banner-defeat` | `333f58ce-9f70-4f3a-9487-1fdb5be4d2ca` | 3:4 | 240 wide | torn scorched charcoal, bent rod, sword over cracked shield; band centre 26 % |
| `duel-curtain` | `a3100b80-23ba-423f-848b-a790eedf1381` | 9:16 | 200 wide | left drape; the right one is its mirror. Keyed width 383 px — @3x upscaled ×1.57 (velvet, no fine line work) |
| `duel-valance` | `d39c302b-496c-4620-bff5-4a8e0713267d` | 16:9 | 390 wide | swagged valance, iron rod, skull plaque |

Prompt shape: "Pen and ink illustration of one VICTORY WAR BANNER … a broad EMPTY horizontal band … completely blank, where a word is typeset later in code: no text, no letters, no runes on it …" (defeat, curtain half, valance likewise; full prompts in the Higgsfield jobs above).
