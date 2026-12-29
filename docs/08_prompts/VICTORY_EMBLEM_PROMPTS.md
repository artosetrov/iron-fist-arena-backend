# Victory emblem (2026-12-26)

Art on the SLAIN stamp: "I don't like the plate, I want a cool animated phrase with a cool victory sound"; after six prototypes: "it has to be like a coat of arms … He Who Remembers, the dice, the swords, the weapons, and the people below". Approved prototype: the artifact "Hexbound: герб победы". Code: `Views/Combat/Dice/VictoryEmblem.swift`, played by `DuelFinaleOverlay` over every won fight on the dice table (arena, boss, rush, Descent).

What he turned down on the way, so nobody brings it back: a word set in a font, a cheerful horn, spirits out of the horn, tentacles, a slab of bone, dice that are not the game's, the numbers on the same plate as the word.

## Art

Model nano_banana_3, keyed on green. Cut: `python3 scripts/victory_emblem_assets.py <folder>`; the folder holds the five masters under these names.

| Master | Asset (`VictoryEmblem/`) | Job | Notes |
|---|---|---|---|
| `rememberer.png` | `victory-rememberer` | `ecd33756-560e-482c-864b-c1f17c2fed2a` | an edit of `51d20686-d535-4e17-a4e6-f6892b91f067`; he holds a slab there, only the crowned hood is cut, his left shoulder mirrored for the right |
| `trophy.png` | `victory-trophy` | `d7c66086-920e-4b9b-ae7f-94db52c38e35` | spears, skulls, rags, fanned out |
| `sword.png` | `victory-sword` | `a997d2d0-0440-4327-9449-d13e2d0953bb` | one sword, drawn twice |
| `banner.png` | `victory-banner` | `3bc40f33-5839-48e1-84fa-8d629fa5f38c` | **VICTORY is painted on it**: ART_STYLE_GUIDE §1, exception of 2026-12-26 |
| `pennants.png` | `victory-pennant-left`, `-middle`, `-right` | `0cafc34e-04ac-4bcf-ad20-185610226f4b` | blank; the numbers are set in code |

**The skull over the rounds** (Art, 2026-12-27: "the place over the rounds is empty, put an icon there or something"): `victory-skull` is the game's own `rush-ui-combat-skull`, cropped and cut at 1x/2x/3x by the same script (`skull()`, no master needed). It is stamped in with the number.

**The people below** (Art, 2026-12-27: "the city's people must cheer at the bottom, as before") are the townsfolk of the duel table, the roar row of `DuelStands/stands-<race>`, 24 of them in three rows (`VictoryCrowd`). They rise with the horn and jump from the banner's fall to the end. The five peoples on their knees (job `5025f088-1b11-4618-89ee-b76248412854`, `victory-kneeling`) left the game that day.

**The rival on their hands** (Art, 2026-12-28: "let's do something fun with Victory too"; canvas "Hexbound: карта победы на арене", board "VICTORY → карта, всё подряд"): after a duel with a rival (`DuelFinaleOverlay.carriesRival`: arena, PvP, bots; not bosses, the Descent or the rush) the townsfolk carry him in from the left in his open coffin, toss him twice and throw him out over the top. The card that follows drops him from there and nails him shut (`RivalCoffin.swift`). No new art: `VictoryToss.coffin(with:)` puts the pieces of `ARENA_COFFIN_PROMPTS.md` together once, off the main thread. The beats are in `VictoryToss`; the screen is no longer than before. Reduce Motion: nobody is carried.

The reds are darkened by the script: old blood, not a fresh flag. The crows are the hub arrival's (`arrival-crow-1…4`). The dice are the real faces of the player's dice in this match (`DiceFaceArt.pictures`).

## Sound

`victory_horn.caf`, 4.7 s, cut by `scripts/sfx/victory_horn.py` from `scripts/sfx/src/victory-horn.mp3`. The mix: ElevenLabs Music `c7e95bbb-8fcd-4c6f-b866-88996ee713f1` (the doom horn), `e860934b-38c1-4567-81fa-d96528296068` (the low one), `5c89042f-1711-4c10-a337-f4b1c05bd262` (the slam), and the game's own bell, chant, `anvil_strike`, `scroll_unfurl`, `dice_hit`, `torch_ignite`. The emblem's beats are the mix's beats (`VictoryEmblem.swords`, `hit`, `diceLand`): move one, move both.
