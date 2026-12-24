# The arena's living pit (2026-12-24)

Art for `Views/Arena/Pit`, behind the opponent deck. Canvas: https://claude.ai/artifact/1tnDuhukdXC6hoEPvswgCv. Approved by Art 2026-12-24.
Model `nano_banana_3` (Higgsfield), 4K, style reference `bg-arena` (upload `e35703bf-dba7-4498-ad5c-7c9a3363dfe0`). Full prompts are stored with their jobs. Assets: `Assets.xcassets/ArenaPit`.

| Asset | Job | Key |
|---|---|---|
| `pit-bowl` (9:16; stored 1440 x 2560) | `f19e4c82-6966-47ec-9314-0b466f33e1ac` | none |
| `pit-atlas`: spectators 0-7, cheering at the viewer | `391523d3-56be-4a5d-90c9-9e0d9c360bc8` | magenta |
| `pit-atlas`: spectators 8-15, looking right | `fdf63472-a504-4a55-b791-65ddace1395f` | magenta |
| `pit-atlas`: what they throw | `30829485-0376-405c-912e-daeb00d46171` | green |
| `pit-atlas`: carcass, cage, skulls on chains | `ddb6cd1b-f217-467d-a146-330835dbee30` | green |
| `pit-atlas`: the bone heap | `5ceb1331-c3bb-435f-be42-b94d74533dbe` | green |
| `pit-mask`, `pit-rail` | drawn in code from the painting | |

- Raw meat keys on green: on magenta its reds go with the background.
- `pit-mask`: R = depth, G = the crowd that sways, B = fire. `pit-rail`: what stands in front of the first row (the rail, the braziers, the skull).
- Pack with `python3 scripts/arena_pit_assets.py <folder with bowl, cr1, cr2, props, hang, heap .png>`; it prints the table for `PitAtlas`. A new painting needs new outlines in `masks()`.
