# The hall of a live duel: where its art and sounds come from

The hall (`Hexbound/Hexbound/Views/Combat/Dice/LiveDuelHall.swift`, `docs/06_game_systems/LIVE_DUELS.md`, *The hall on the screen*) uses the paintings and the sounds of the prototype "Skargath: ожидание живого соперника" (2026-12-29) unchanged. Nothing was generated for the app; the two scripts in `scripts/live_hall/` only cut and level what the prototype carries.

## Pictures

| In the app (`Assets.xcassets/LiveHall`) | From | Higgsfield job (`nano_banana_3`) |
|---|---|---|
| `live-hall-wall` | the cellar with the cracked wall | base `a4e245b3-24b6-4030-8d3b-0e88649574b7`, cracked wall `af9f0a05-dd42-4783-9449-d417de1aa5af` |
| `live-hall-hole` | the same wall, broken through (painted on green, keyed) | `1df217d9-6b33-415b-8bc3-64ca64640fb7` |
| `live-hall-finger-1…4` | four fingers (on green, keyed) | `c8dd84a5-3e5c-4e93-a62d-5c2415989a24` |
| `live-hall-titan`, `-titan-eyes`, `-titan-irises`, `-titan-lids-1…3` | He Who Remembers as on the title: `Assets.xcassets/Title/title-remembering`, `-irises`, `-lids`, `-lid-map` | see `TITLE_SCENE_PROMPTS.md` |
| `live-hall-blood` | `arena-blood-splash`, recoloured blue | see `ARENA_PIT_PROMPTS.md` |
| `live-hall-stones` + `live-hall-stones-map` | cut out of `live-hall-wall` by the script: 26 stones, one sheet | none |
| `live-hall-flame-1…4`, `live-hall-dust` | the prototype's flame and dust sheets, the flames tinted as it tints them | none of their own |

A whole hand (`5e20d07e-6b4e-4701-99ea-2b398fe2d672`) was turned down in the prototype: it was cut off at the wrist. The fingers alone are used.

The rival who is awaited is not the prototype's hooded piece: he is his own wooden piece (`Assets.xcassets/Figurines`), darkened while he is a shadow.

`python3 scripts/live_hall/build_assets.py <the prototype's a/ folder>` writes the whole folder. The layers of the titan's face (eyes, irises, lids) are all cut to one box of his picture, `FACE` in the script and `LiveHallLayout.face` in the app: change them together. Re-running gives the same bytes.

## Sounds

Higgsfield `mirelo_text_to_sfx_2`; `python3 scripts/live_hall/level_audio.py <the prototype's a/ folder>` levels them and writes ALAC.

| File | What | Job | Loudness in the app |
|---|---|---|---|
| `wall_knock.caf` | a blow on the wall from behind | `5e405f61-478a-40a5-92da-b27f5077cbc9` | -20 LUFS |
| `wall_smash.caf` | the wall bursts | `8b03f0f6-1684-44e8-9b9f-90d144a7eafa` | -16 LUFS |
| `wall_roar.caf` | he roars | `1bf1997c-4a39-4af9-a21c-938bc53af36d` | -13.5 LUFS |
| `wall_spit.caf` | he chokes and spits the rival out | `8e9d9de2-c26e-4e18-b466-263566c1d178` | -19 LUFS |

The roar is not `titan_roar`: on the wall it read as a trumpet (Art, 2026-12-29, on the prototype: no "trumpets of victory" there). None of these is the fanfare.
