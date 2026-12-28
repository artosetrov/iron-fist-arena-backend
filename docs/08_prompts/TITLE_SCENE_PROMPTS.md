# The title scene (2026-12-27)

Art for `Views/Auth/Title`: He Who Remembers over the dragon's door, the world behind him. Canvas: https://claude.ai/artifact/GcUVm3txLT8tzPX4t9XY57. Accepted by Art 2026-12-27.
Model `nano_banana_3` (Higgsfield). Full prompts are stored with their jobs. Assets: `Assets.xcassets/Title` (data sets, read by `TitleRenderer`).

| Asset | Job | Notes |
|---|---|---|
| `title-remembering` | `96a9432a-4224-49ea-9865-2a49cd506317` | 4K, keyed on green; the pupils are painted out, they are `title-irises` |
| `title-irises` | cut from the same picture | 15 pupils, 60 px each |
| `title-lids`, `title-lid-map` | drawn in code | 22 lids painted shut; the map holds each eye's own coordinates in R and G |
| `title-world` | `b684b760-1f46-4d47-b13f-036ac7c6fc67` | after the approved world map, empty in the middle |
| `title-gate` | `2febf486-ec7d-42d1-b60d-837ef78fab4f` | graded to night, the gap painted black |
| `title-five` | `6a39f0b6-b2cf-410a-b425-7b3199515dfa` | graded to night |
| `title-dragon` | `OpenWorld/world-dragon` of the game | mirrored in the shader |
| `title-crows` | `arrival-crow-1…4` of the game | one strip |
| `title-fog` | drawn in code | tiles |
| the other nine | `Bosses/boss-*-full` of the game | 400 px |

Style reference: the premium avatars (`human_m_alchemist`, `orc_m_berserker`, `skeleton_m_gravedigger`, `demon_m_abyss_warden`), media `37a76682-040a-4cf4-a26e-7ec1118aba3d`. The formula: "ink and watercolor, grotesque caricature, bulging bloodshot eyes, rotten teeth, warts".

## His roar (2026-12-28)

Art: "he roars when I tap the screen, but it is not heard". It was `creature_growl`, the small beasts' growl, with no lift, under the theme. Now `titan_roar` + `_2`, 2.9 s, mixed by `scripts/sfx/titan_roar.py` from three takes in `scripts/sfx/src`. Model `mirelo_text_to_sfx_2`, 4 s, four variants a job.

| Source | Job | Variant |
|---|---|---|
| `titan-roar-bellow` | `048152af-c206-4c1c-8c74-8a50ede89041` | 0 |
| `titan-roar-bellow-2` | the same | 3 |
| `titan-roar-shriek` | `e0974d62-66aa-4f47-a151-3de3594aaab8` | 0 |

In the app: `SFX.gain` 4, and the theme ducked for `.roar` up to the echo.
