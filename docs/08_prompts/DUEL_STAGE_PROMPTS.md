# Duel stage — curtain, valance, VICTORY / DEFEAT banners (2026-12-20)

Art's brief: the duel opens on a curtain with both hero cards that parts on the table; at the end the loser's card shatters and a generated, animated victory / defeat banner drops before the result window. Code: `Views/Combat/Dice/DuelStage.swift`. Words are typeset in code on each banner's blank band (`DarkFantasyTheme.duelVerdict`, `DescentInkedTitle`).

Model nano_banana_3, style anchor = approved iron ribbon job `69dd6457-e75f-47c8-a42f-8a51b76c3dc9` (`image_references`), `ANCHOR_RIBBON` preamble + style bible `tail("magenta")` verbatim. Keyed with `scripts/ingest_generated_sprite.py` (`key_out` → `unmix_key_haze` → `bleed`), cropped to bbox.

| Asset (`DuelStage/`) | Job | Aspect | @1x pt | Notes |
|---|---|---|---|---|
| ~~`duel-banner-victory`~~ (removed 2026-12-26, see VICTORY_EMBLEM_PROMPTS.md) | `f3092812-50e5-458d-ba59-520251a67ef4` | 3:4 | 240 wide | blood-red velvet, gold fringe, crown + laurel + crossed swords; band centre 26.5 % of the height |
| ~~`duel-banner-defeat`~~ (removed 2026-12-31, see DEFEAT_EMBLEM_PROMPTS.md) | `333f58ce-9f70-4f3a-9487-1fdb5be4d2ca` | 3:4 | 240 wide | torn scorched charcoal, bent rod, sword over cracked shield; band centre 26 % |
| `duel-curtain` | `a3100b80-23ba-423f-848b-a790eedf1381` | 9:16 | 200 wide | left drape; the right one is its mirror. Keyed width 383 px — @3x upscaled ×1.57 (velvet, no fine line work) |
| `duel-valance` | `d39c302b-496c-4620-bff5-4a8e0713267d` | 16:9 | 390 wide | swagged valance, iron rod, skull plaque |

Prompt shape: "Pen and ink illustration of one VICTORY WAR BANNER … a broad EMPTY horizontal band … completely blank, where a word is typeset later in code: no text, no letters, no runes on it …" (defeat, curtain half, valance likewise; full prompts in the Higgsfield jobs above).

## The stands (2026-12-23)

Art: monsters and spectators pop up behind the finale, rejoice at a win, go "ugh" at a loss. Code: `Views/Combat/Dice/DuelCrowd.swift`. Model nano_banana_3, magenta key, style bible verbatim; anchor = three shipped portraits (hellknight, grave knight, widowmaker) on one sheet, media `ad1d20b0-54dd-47f5-bae4-8d311216b7b5`.

| Sheet | Job | Notes |
|---|---|---|
| Cheering, 8 regulars, 2 rows of 4 | `3bea8d02-b622-44c3-ae26-18254d5cdbf6` | goblin, cyclops, skeleton, dwarf / orc, rat-man, imp, hag; first roll |
| Booing | `6ec49545-956f-437b-b9f1-8a33c9e23e6d` | edit of the cheering sheet, "change ONLY their poses and expressions" |
| Tomato, splat, bone, cabbage | `cc6fa300-a0ca-4a74-aa47-0938e1aef907` | |

Cut: `python3 scripts/duel_crowd_assets.py cheer.png boo.png toss.png` → `Assets.xcassets/DuelCrowd`. Sounds: Mirelo SFX 2, `crowd_boo` job `0c36a6f3-3b36-4b24-8172-8cbdbbfd5f5a`, `crowd_cheer` job `ca19b284-04ae-4cc2-a1c1-dbc647e70840`.

## The filthy curtain (2026-12-25)

Art: the curtain is "brand new, fresh"; it has to be old, burnt, stained, nasty. Edits of the first curtain (`a3100b80…`) and valance (`d39c302b…`), nano_banana_3, 2k, magenta key, "keep EXACTLY the same framing, silhouette, folds … change ONLY its condition".

| Asset (`DuelStage/`) | Job | Notes |
|---|---|---|
| `duel-curtain` | `da17680f-9db1-4ea2-b6d9-bfaceb28cf69` | left drape: two burnt holes, claw rips, sackcloth patches, bloody hands |
| `duel-curtain-right` | `dee217ea-cbe4-46dc-8844-53e03706846b` | painted as a left one, mirrored in code, so the damage doesn't repeat |
| `duel-valance` | `43b03968-3d93-4e73-95f2-1ba75a9a603a` | spare: `6d047036-24a0-4284-8a6e-44ea9e56ac6c` |

Cut and grade (less red, less light): `python3 scripts/duel_curtain_assets.py <folder>` (names in the script). The holes are real holes: the backing behind the closed drapes is solid.

## A curtain for every race (2026-12-25)

Art: "every race has its own curtain: whom you fight, that curtain hangs". Edits of the filthy velvet above (`da17680f…`, `dee217ea…`, `43b03968…`), same model, frame and key; only the material and the trim change. The velvet stays the humans'.

| Race | Left | Right | Valance | What it is |
|---|---|---|---|---|
| orc | `277af827-7f14-414b-9dcf-0dc2479ea325` | `345acb19-bdf5-4535-b0ac-7a9c9a324a5c` | `5fb1aa4c-d7b5-4646-8cd0-b6aa72a4e627` | stitched hides, war paint, tusks |
| skeleton | `9eb81a09-18dc-4e64-9166-2d4354ebbda6` | `7b9c18f4-a147-4781-a574-f7ad3827a11a` | `262dba5d-47a0-4fc0-9d65-c0540984ebdc` | burial shrouds, a skull pressing through |
| demon | `285a38b0-49e7-4eb2-b3e8-f1791595e6bf` | `a98105a3-4019-4bbc-8633-57aad730dbfe` | `683ad203-a8d2-4633-86bc-cd53730bc38c` | wing membrane, eyes in the folds, chains |
| dogfolk | `3ec7c93e-f56d-464f-9221-a30052cfb4eb` | `8961e211-fc5d-4672-aada-0c3eaef7443e` | `42e5ec22-7943-446f-bccf-bc6dd32adbf7` | pelts, a flayed wolf, fangs and feathers |

`ArenaPit/arena-blood-splash`: `fc3f99fe-d1d6-49cb-bb00-2a130de0a135` (green key; spare `c6745524-e16a-4d8e-8527-8d6bd8c97c23`), what the collision throws at the glass before the curtain falls.

## The townsfolk beside the table (2026-12-25)

Art: people of the city at the sides of the table who react to every hit and block, one solid stand, all races mixed, people over the rail; greens only at whoever let a crit through, and it must be clear who threw them. Code: `Views/Combat/Dice/DuelStands.swift`. Model nano_banana_3, 16:9, 2K, magenta key. One sheet per race and mood, ten plain townspeople in two rows of five, waist up, turned three-quarters to the table; roar and boo are edits of the calm sheet, so every person keeps his place.

| Race | Calm | Roar | Boo |
|---|---|---|---|
| human | `3e1295c8-5414-423a-b53d-a1d6574717b6` | `a8a09882-3c0a-4301-b0a8-f4b112a3005c` | `6c72b451-cf37-46e8-bc22-7db087ead9db` |
| orc | `e5f04d26-fad6-4d6c-9037-31f668106677` | `f1482cba-5775-4005-9e0f-d84cd01bb5a8` | `37bba707-08a1-4a79-a85b-8e94265574e1` |
| skeleton | `75b70878-b7f5-4dbc-b8a3-508072790409` | `609a4b78-35ba-4a06-9052-a5e633ddae50` | `232374c2-6dd2-4790-9423-e93a0a408986` |
| demon (4 × 2) | `465d0dc1-f54c-4828-a93c-8da4ada91f94` | `546cb165-23ee-44e3-ba36-a959785248d4` | `e96c6d47-2151-4c31-a688-5b2def72adda` |
| dogfolk | `53fbc805-b90b-4b15-bb78-0179834f5593` | `8c016484-0272-4ed4-91b0-00fcc27564e8` | `6adcf586-6fce-4c24-8704-8af8fe9b7319` |

Rail: `dcb0f0ff-926f-464a-b23f-cc8c98e42fbf`. Cut: `python3 scripts/duel_stands_assets.py <folder>` → `Assets.xcassets/DuelStands`. Violet demons are keyed by distance from pure magenta: the haze pass greys their skin. Tomato, splat, bone and cabbage are the finale's. Sounds: `python3 scripts/sfx/duel_stands.py` (jobs in its header).
