# Dice skins and class emblems

> **Status**: `canonical`. Builds on `DICE_3D_THROW.md`. Code: `Models/DiceLook.swift`, `Views/Combat/Dice/DicePanelArt.swift`, `Views/Combat/Dice/Table3D/DiceFaceArt.swift`, `Views/Combat/Dice/DiceDieView.swift`.

## Rules

- **Cosmetic only.** The server never sees the skin, and the skin changes no odds.
- **A random skin per match and per fighter.** `DiceSkin.pick(matchId:fighterId:)` is FNV-1a, so the same match always looks the same. Both of a fighter's dice share the skin.
- Before the match id arrives, a die shows a provisional skin. `DiceBattleViewModel` redraws the faces as soon as `/pvp/match/start` answers, before the first throw.
- **Emblems by class.** Head, chest and legs are drawn for the owner's class, `dice-emblem-<class>-<zone>`: the player's class on the player's dice, the opponent's on the opponent's.
  - Hero → Dice shows the hero's class on the classic frame.
  - In the Descent, the foe's dice keep the default look (warrior, Iron & Ember).
- **Attack vs guard is read from the panel, not from the frame.** `DicePanelArt` draws it:
  - attack: crimson with a crossed-swords watermark;
  - guard: steel blue with a shield watermark.
  - It is the same on every skin and the same in 3D and 2D.

## Skins

| `DiceSkin` | Tiles | Panel (share of the side) |
|---|---|---|
| `ironEmber` | `dice-face-attack` / `dice-face-guard` (original) | 0.232–0.778 |
| `boneCarver` | `dice-skin-bone-carver-{attack,guard}` | 0.178–0.830 |
| `obsidianVein` | `dice-skin-obsidian-vein-…` | 0.178–0.830 |
| `dragonHoard` | `dice-skin-dragon-hoard-…` | 0.178–0.830 |
| `frostbound` | `dice-skin-frostbound-…` | 0.171–0.830 |
| `voidShard` | `dice-skin-void-shard-…` | 0.152–0.838 |

- The tiles are seedream edits of the approved `dice-face-*` tiles, so the shape and panel position match.
- Body colour, metallic and roughness of the 3D body are set per skin in `DiceSkin`.
- Adding a skin:
  1. a case in `DiceSkin` (fill in every `switch`);
  2. two imagesets in `DiceSkins/`;
  3. measure `panelBox` on the new tile.

## Emblems

- Assets: `Assets.xcassets/DiceEmblems`, 12 imagesets (4 classes × head/chest/legs), 128 pt.
- Every emblem sits on a square canvas with **the same opaque area, 36% of the canvas**. Tall boots stop at the canvas height (~28–30%).
- Code draws every emblem at `DiceLook.emblemScale` = 0.60 of the face, with no per-asset tuning.
- **Warrior and Guardian were told apart on 2026-12-29** (Art: "the armour of the warrior and the tank hardly differ"): the warrior's chest and leg are a barbarian's now (wolf fur, chainmail, leather, crimson rag; job `261421d6`, green key), the Guardian's three are a fortress of hammered steel (job `915d515e`, magenta key). The horned helm stays. Cut with `scripts/dice_emblems.py`, which also writes the deeds page's copies.
- A new emblem needs:
  - the same ink style;
  - the warrior sheet as golden anchor;
  - a flat key background;
  - a key-out of key colour inside the silhouette too;
  - despill only along the edge.

  Then normalise the area the same way (36%, capped at the canvas side).

## Not baked into the art

Glow, text and the attack/guard colour. A rune flash is emissive in 3D and a shadow in 2D, as before.
