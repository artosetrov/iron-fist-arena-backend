# Opening film: "The Throw"

> 55.5 s, 9:16, 24 fps. Plays once before the first hero is forged (`IntroFilmView.swift`) and doubles as a Reel.
> In the app: `Hexbound/Hexbound/Resources/intro-film.mp4` (HEVC, 1080 × 1920, 24 MB, no burnt-in captions).

## Story

A god dies. Five peoples cut his bones into dice and hammer runes into them. His last breath is the Hex. The dragon holds the bank and has never lost a throw. The hooded narrator once bet everything against him; at the end he pushes the dice to the player.

## Script

| Start | Line |
|---|---|
| 0:00 | You want to know how the world ended? We rolled for it. |
| 0:05 | A god died here. Nobody wept. We brought saws. |
| 0:10 | We carved his bones into dice, and hammered runes into them. |
| 0:14 | Then he breathed out, one last time. We named it the Hex. |
| 0:19 | Men prayed. Orcs laughed. The dead got up. Demons came to feed. And the beasts learned to hunt. |
| 0:28 | Now every quarrel has one law. Throw the bones. |
| 0:33 | Below the city, a hundred horrors wait their turn. |
| 0:38 | And above them all... him. He has never lost a throw. |
| 0:45 | I should know. I bet everything I had. |
| 0:49 | Your throw. |

The same lines with exact times are the captions in `IntroFilm.lines`. Change the voice, change them too.

## How it was made

- **Art:** `nano_banana_3`, 4K, with the game's boss sheet as the style anchor (grimmer than the first pass).
- **Motion:** Seedance 2.6 from each painted frame. The last scene is composited from layers. Chains, skulls, fog, embers, debris and the flying dice are drawn over every scene in code.
- **Voice:** Eleven v4, "Vlad". **Music:** Eleven Music v2.5. **Effects:** the game's own SFX.
- **Mix:** -14 LUFS, true peak under -1.5 dB.

Sources, layers, clips and the build scripts are on Art's Mac in `_build/intro_film/v3_grim/` (not in git). Job ids: project doc `INTRO_FILM_THE_THROW_2026-12-23`.

## The name (2026-12-28)

The game became Skargath. The film's last card is now the title screen's own crest, ribbon and all, drawn from the game's layers by `scripts/intro_film_end_card.py`, not the old one-piece emblem. Only frames 1229–1331 (51.2 s on) were rendered again.

**A new wordmark** touches only that card. Render frames 1229–1331 with `render.py` (`source/source.zip` on the Mac), `LOGO` replaced by `crest(x)` from the script; take frames 0–1228 from the master `hexbound_the_throw_game.mp4`; keep the shipped sound (`-map 1:a -c:a copy`). The master's pixels were made with the BT.601 matrix and only tagged BT.709: give the new frames the same (`scale=out_color_matrix=bt601`), or the colour jumps at the join. The master and the Mac's own `LOGO` still say Hexbound.

## To replace the film

Export HEVC with the `hvc1` tag, 9:16, sound included, and overwrite `intro-film.mp4`:

```bash
ffmpeg -i film.mp4 -c:v libx265 -crf 27 -tag:v hvc1 -pix_fmt yuv420p -c:a aac -b:a 192k -movflags +faststart intro-film.mp4
```

Keep faces and lettering inside the middle 90% of the width: tall phones crop up to 4% from each side.
