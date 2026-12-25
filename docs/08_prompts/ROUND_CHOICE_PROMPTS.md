# The round's choice window (2026-12-25)

The painted pieces of `DiceChoiceModal`: `Assets.xcassets/RoundChoice`. Approved by Art on the canvas "Hexbound: выбор зоны на теле", page "Твоё слева, его справа". Model `nano_banana_3`; the full prompts are stored with their Higgsfield jobs.

Cut pieces (transparent PNG) → `python3 scripts/round_choice_assets.py <dir>`.

## Fighters, race x class

One standing figure, front view, hands down; the RIGHT half is kept (168 x 570 px), the left one is mirrored in code. Humans came first, from the old zone figure as the anchor; every other race is an edit of the human of that class, "change only the race": the body matches the human's pixel for pixel, so any two halves make one figure. The dress comes from the class, head and hands from the race. Mages of other races are on cyan (`#00FFFF`), the rest on magenta.

| | warrior | rogue | mage | tank |
|---|---|---|---|---|
| human | `79269ebc-5796-4398-9294-a2aabce10864` | `6e4171f2-5ad1-4029-98cc-32c101f5a61c` | `feb3cb54-8f65-43be-ad8d-7602bb48763c` | `86ab6c03-4d53-454b-b825-a05a0710dcb6` |
| orc | `efc47da8-b74a-434a-ba8e-457dc19dba52` | `bd251965-2739-48d9-ac25-597316852d94` | `f7526260-0d88-4224-b962-79801e594c61` | `cba0a939-b901-4d6e-a19b-94af07087e01` |
| skeleton | `f797bc24-98e2-4077-b6c5-c3708f272b4b` | `2d8f2ed9-7b4c-4995-a707-991138dfef8a` | `e8a294c8-69d5-47dd-8bd0-27f4b95721b0` | `a8bce665-8cb9-4108-91a1-2ce4728ac637` |
| demon | `97030a73-e518-46c7-91b4-035874c6d3ef` | `6f9591c2-9b68-4959-94bd-54a7b32e8c4e` | `54f4ebaf-211d-4cf4-9403-bd141a29b07d` | `904d7d5e-17ac-42fc-8bd6-e7fe43d5e7d1` |
| dogfolk | `1edd9da1-67b5-40f7-acd3-6667e030eada` | `e91c4924-19b6-4a8d-a0b5-79aa342f1ce1` | `07d0ff0d-91ab-4f47-9297-3dda60f3d14f` | `4ec82022-e9c3-4ef4-a564-70296153de70` |

Zones by height: head 0-23 %, body 24-63 %, legs 64-100 % (`RoundZone`). A new race or class needs its half on the same lines, or the figure is blank.

## The rest

| Piece | Asset | Job |
|---|---|---|
| red stroke | `round-stroke-strike` | `1e956822-63ce-4da2-8e77-477083f85d36` |
| blue stroke | `round-stroke-guard` | `987a7c85-0d23-493e-bfa9-2ed3fdeca05f` |
| chalk ring | `round-chalk` | `ec6bb114-02de-45a0-b8ad-2f947e448007` |
| blood under the digits | `round-count-blot` | `7b5a43b6-2f83-4d98-9b4e-2ecfa673af9f` |
| crossed swords | `round-swords` | `e110b585-9edc-4048-a2c1-023683d1e4b8` |
| shield | `round-shield` | `f7eeade5-19a3-421e-959e-8f102795b60d` |
| split shield | `round-shield-broken` | `8fc9038a-dde7-4441-94ce-5b178a7020fd` |
| goblin, calm | `round-goblin`, `round-goblin-legs` | `d03b0459-1ffe-4013-96a4-85e2a37d88f1` |
| goblin, snorting | `round-goblin-snort` | `44844a68-ddba-4ae5-826e-6f7c3c5e6dc4` (an edit of the calm one, face only) |

The goblin's arms are shortened (rows 110-400 of 1000 pressed to 140) and he is cut above the belt into body and legs on one 558 x 850 canvas; the hip is at (275, 597).

Sounds (Higgsfield Mirelo): `scripts/sfx/round_choice.py`.
