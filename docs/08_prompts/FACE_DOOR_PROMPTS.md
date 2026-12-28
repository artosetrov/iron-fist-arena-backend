# The door with a face: art (2026-12-28)

The quest that opens the Descent. Approved by Art in the prototype (2026-12-28, "да супер делай").
Model: Higgsfield `nano_banana_3`. The style bible and the fixed light sentence of `ART_STYLE_GUIDE.md`
go on every call; the prompt itself is kept with each job.

| Asset | Raw file | Job | Notes |
|---|---|---|---|
| `jaw-left`, `jaw-right` | `door-full.png` | `a1d95c82-db51-4784-ad62-0a64a2463c8c` | The whole mask on the door (based on `rush2-ev-runedoor`); the halves are cut out of it |
| `door-face-shut` | `al-empty.png` | `dc83acac-d80c-4070-b6c4-405af9e15686` | The same door without the jaw, laid pixel on pixel |
| `door-face-open` | `al-open.png` | `3b0ae628-ea48-4d7d-838b-d2635c2b169a` | The slab gone, the stairs behind it, laid pixel on pixel |
| `boss-the-knot-full` | `rat.png` | `5b62cc1c-72e6-40db-b919-bed951888ff5` | Magenta behind |
| `knot-nest` | `den.png` | `ba706c23-9ad9-4458-bb0e-92a6333052e1` | |
| `cellar-well` | `well.png` | `bd3fff75-e831-49e0-b11b-b5f6f429c015` | The grey rat on the rim is part of the painting |
| `quest-seal` | `seal.png` | `7110c9de-0b7a-4164-8a40-936da0598ea3` | Green behind; the glow of the eyes is code (`QuestSeal`) |

Cut by `scripts/face_door_assets.py`. Where the jaw and the slab lie on the door: `FaceDoorArt`,
`FaceDoorSlab` (`Views/Minigames/FaceDoorView.swift`). New paintings of the door must keep the frame.
