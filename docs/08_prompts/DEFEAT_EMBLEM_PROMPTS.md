# Defeat emblem (2026-12-31)

Art: "when I lose I want the same great ending as when I win, only a bad one; now it is just a modal". Approved prototype: the artifact "Skargath: экран поражения" (Art, the same day: "Да круто"). Code: `Views/Combat/Dice/DefeatEmblem.swift`, played by `DuelFinaleOverlay` over every lost fight on the dice table, a fight the player walked out of too. It replaced the painted banner with a typeset word (`DuelBannerDrop`, `duel-banner-defeat`).

**The idea.** The victory's coat of arms (`VICTORY_EMBLEM_PROMPTS.md`) on the same beats, with everything that rose there coming down here; at the end the player finds that the one in the coffin is he. After a won duel the townsfolk carry the rival off in his coffin and he is nailed shut on the card; after a lost one the player is nailed shut, seen from inside.

## What plays

Seconds since the knell; in the game the knell stands where the horn does, 1.55 s into the finale. The whole end holds the screen for 5.9 s, like a won one (`DiceBattleViewModel.emblemDuration`; a loss took 4.4 s before).

| At | What |
|---|---|
| 0 | the gong and the victory's own horn, which sags and dies. The screen goes cold, crows come down. The townsfolk stand up along the lower edge and do not hop: the boo row of `DuelStands` |
| 0.55 | He Who Remembers rises behind the rod as after a win: he was paid either way |
| 0.58, 0.71 | the two headsman's swords fall from above, points down, and cross |
| 0.72 | the fan of spears and skulls comes down crooked |
| 1.0 | the burnt banner with DEFEAT drops on its chain, jerks, swings and hangs crooked. Ash where the embers were |
| 1.16 – 1.32 | three burnt pennants |
| 1.72 / 1.94 / 2.06 | the skull, ROUNDS, DEALT (pale), TAKEN (red) |
| 1.98, 2.15 | the player's own two dice fall from above, bounce and split in two |
| 1.24 – 2.36 | tomatoes from the crowd at the eyes (they stay and run), a cabbage and a bone knock and fall away |
| 2.72 | the world goes away, the coffin's walls come up from beyond the screen's edges. Six lean over the rim |
| 3.02 | the last tomato |
| 3.3 – 3.5 | the lid swings over from the left and comes down. Dark, light only in the seams between its planks, the crowd heard through wood |
| 3.66 / 3.82 / 3.98 / 4.14 | four nails; the seams go out with each |
| 4.35 | dark; the result card |

The beats are constants of `DefeatEmblem` and `DefeatCoffin`; the sound is mixed to them (below). Change the two together.

**Reduce Motion**: the arms as they hang once everything is down, fading in; no throws, no coffin, and `battle_defeat` instead of the knell, whose lid and nails would knock at nothing.

**A fight he left**: the same, with "You left the fight" over the townsfolk until the coffin's walls come.

## Art

Model nano_banana_3, `thinking_level: high`, keyed on green. Cut: `python3 scripts/defeat_emblem_assets.py <folder>`; the folder holds the three masters under these names. Full prompts are in the Higgsfield jobs.

| Master | Asset (`DefeatEmblem/`) | Job | Notes |
|---|---|---|---|
| `banner.png` | `defeat-banner` | `3ce8884e-1aec-493f-85a8-64e77a060db1` | 4k, 16:9. An edit of `victory-banner`: the same rod and the same bone hand, the cloth black, burnt and torn. **DEFEAT is painted on it** in the same forged letters, rusted and bloody: ART_STYLE_GUIDE §1, exception of 2026-12-31 |
| `pennants.png` | `defeat-pennant-left`, `-middle`, `-right` | `69d70c5c-4cac-49f4-91ed-3a767c605a2a` | 2k, 1:1. An edit of the sheet of the victory's three: burnt, no gold, the lower end torn and bloody, the upper two thirds blank for the numbers, which are set in code |
| `coffin.png` | `defeat-coffin-inside` | `adf682a6-5574-40cf-a6a0-d98a5ea79178` | 4k, 9:16. Anchor `reward-coffin-box`. Seen lying on one's back, looking up: the walls in perspective with their torn lining, the opening flooded with green and cut out |

- **The key.** The banner and the pennants came on a dull green, `rgb(0, 177, 61)`, not `#00FF00`: that was the ground of the reference they were edited from. `key()` of `victory_emblem_assets.py` does not take it, so `defeat_emblem_assets.py` keys by the ground's own excess of green, read off the picture's corners (the coffin: off its middle).
- **What the script prints** and the code holds: the banner's rod at 0.138 of its height (`DefeatEmblemArt.rod`; the victory's is at 0.139), and the coffin's opening as a polygon in shares of the picture (`DefeatCoffin.hollow`). A new master needs both read again.
- The burnt pennants are lifted off the dark with a cold haze by the script, or they are lost on it.
- **From the game as it is**: `victory-trophy`, `victory-sword`, `victory-rememberer` (night is laid over them in code, `DefeatEmblemArt.tinted`), `victory-skull`, the boo row of `stands-<race>` (the 24 seats of `VictoryCrowd`, and six of them by name over the rim: `DefeatCoffin.leaners`), `crowd-tomato / -cabbage / -bone / -splat`, `reward-coffin-lid`, `arrival-crow-1…4`. The dice are the real faces of the player's dice in this match.
- The coffin's picture is drawn for a screen 402 × 874 (`DefeatCoffin.walls`) and scaled so that its opening keeps its share of any phone and its walls never end before the screen does (`DefeatCoffin.Box`).

## Sound

`defeat_knell.caf`, 4.6 s, one file from the knell to the last nail: `python3 scripts/sfx/defeat_knell.py` (ffmpeg, numpy, scipy). Nothing new is recorded, it is mixed from takes the game has:

- the horn is `victory_horn` itself, played ever slower (0.84 of its speed down to 0.42 over 3.6 s) and begun 0.195 s in, so that its slam meets the banner; a slowed `gong_hit` under its first note;
- in the open: `anvil_strike` (the swords), `body_thud` + `chain_rattle` (the banner), `stands_boo`, `crowd_boo`, `veg_splat`, `veg_thud`, `veg_bone`, `dice_hit`, `bone_crunch` (the dice split), `door_creak` (the walls), `swing_whoosh` (the lid);
- from 3.5 s everything in the open is heard through the planks (a 420 Hz low-pass);
- in the box: `chest_close` + `body_thud` (the lid), `footstep_wood` + `anvil_strike` three times and `wall_knock` (the nails).

Measured: -16.2 LUFS, true peak -2.3 dBFS (`victory_horn` is -15.9 / -2.3).

**One loss, one knell**, the same rule as for a win: `DuelFinaleOverlay` tells `AudioManager.defeatKnellSounded()`, and the result card that opens after the coffin plays neither `battle_defeat` nor `defeat-sting.mp3` (`defeatHasJustSounded`). In a guardian's lair and under Reduce Motion no knell plays and both sound as before (`DiceBattleViewModel.endsUnderKnell`).

## Pictures without a Mac

`.github/workflows/duel-pictures.yml`, on a Pro and on the smallest phone:

- `defeat`: the emblem's moments side by side (the clock held at each), three at full size, and the still one of Reduce Motion for a fight he left;
- `defeat-live`: the same inside the duel's own end (`DuelFinaleOverlay`), its clock held at eight seconds in turn (`previewHoldsAt`); the fourth is a fight he left. The film is of no use for this end: the screen stands still before it, and a film of a still screen keeps no time.
