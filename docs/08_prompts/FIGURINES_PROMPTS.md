# The heroes' wooden figurines (2026-12-25)

One game piece per race and class, twenty in all: the hero's pawn on the open world map, on the Descent's map and on the round "back to your hero" button. Art, 2026-12-25: "Хочу статуэтку под каждый класс и расу свою". Drawn from `rush2-map-hero` (Higgsfield `a5d3dada-4c90-439f-9511-3ece5663bc84`), which stays as the piece shown before the hero is loaded.

Assets: `Assets.xcassets/Figurines/figurine-<origin>-<class>` (enum raw values), picked by `Character.figurineAsset`. Cut with `python3 scripts/figurine_assets.py <masters>`; masters are the raw PNGs named `<origin>-<class>.png`.

Model `nano_banana_3`, 2K, 1:1, `background: transparent` (no key). Full prompts are stored with their jobs.

| | warrior | rogue | mage | tank |
|---|---|---|---|---|
| human | `868d5507-e05c-42ff-b06b-1537e8f4af15` | `cd0a36f1-d366-48e9-b7be-3bcd5b1cd863` | `a48ce63e-2a7a-4eca-9afc-b3e2eb6fbf35` | `0a1a4f67-6b50-45cf-9b92-dbda7edaa580` |
| orc | `f3b2530a-37a9-47e3-ad29-ec4ed2508b4c` | `41df54e5-2dac-465b-800d-094a9a0ac3a3` | `04a89ef3-e016-4bb2-831e-b5396e41c24a` | `e594f301-fe79-424b-acec-715ece2be3c5` |
| skeleton | `eee7ab82-bdbe-45e1-aa96-d407f4ece8c0` | `17f7f126-fed0-4a73-8307-5888b55a5f44` | `5af5e7e5-8257-431d-bddf-0b9e72d001e9` | `fce14aba-08a0-4f9e-8439-4996e921c481` |
| demon | `60cd8f6d-4b3a-4c55-a1f4-4008cc2fc4e3` | `279831db-c023-4350-8e02-d493dc5c8f7b` | `af6480e4-cb67-4951-b046-be142390f23b` | `991e4110-5a4b-445c-a828-0fbf0714e73a` |
| dogfolk | `0130c673-b801-4144-acd6-eba0c90f31ee` | `65c9c292-1357-4c51-ac1a-a8547f93131d` | `33569896-4336-49b8-8e63-939828f23d13` | `f7d5ca67-069f-40f1-bedc-ef60d2e6dd5d` |

- **Race is the head and the wood:** human blank oak face, orc moss-green stain and tusks, skeleton pale birch skull, demon brick-red stain, horns and tail, beastfolk walnut wolf.
- **Class is the gear and the colour:** warrior oxblood cloak and axe, rogue green hood and curved dagger, mage violet robe, hat and staff, tank steel-blue armour and tower shield.
- **Same place for everyone:** all are drawn on one base with one torch and cut by one window, so feet, height and flame do not move from hero to hero. A new piece has to keep them; the script stops if the window cuts it.
- **They are wood, not creatures.** Orcs and demons first came out with living skin. The fix was an edit with the old figure as image 2: "flat knife-cut facets, long wood grain lines, thin faded paint, bare wood on the raised edges".
- A new race or class needs its figurines, all three sides, or the pawn is blank.

## The back and the side (2026-12-29)

Art: "фигурки героев тоже сделать в нескольких проекциях, спереди, сзади и сбоку, чтобы было прикольнее, как они ходят", then "везде, где они есть". `figurine-<origin>-<class>-back` and `-side`; the face keeps the plain name. Who is seen when: `FigurineTurn` (SwiftUI maps), `turnHero` in `LivingWorlds/core.js` (dungeons). Same model and settings.

Back (reference: the face):

| | warrior | rogue | mage | tank |
|---|---|---|---|---|
| human | `4e76c744-bb29-4ec6-bbec-d658ea115660` | `d2a36f7d-4274-4abe-9375-a41f2759bfc6` | `eec13b7a-ab37-437d-a558-055956feb874` | `17095c45-d1a5-400b-b0ab-77393e221660` |
| orc | `5f60cd9f-e0ad-4ae9-9915-f52093d92b1b` | `1029f46d-a455-49e3-9e71-f244a9af36df` | `6969efcb-49dc-410f-bfea-37900941cd68` | `2eab5174-817b-4dfc-b019-bea2e2c1cd47` |
| skeleton | `c750d043-a7e5-4adc-a478-f272da0e4f4c` | `327092d7-e80d-47f3-9958-8dfd9712e189` | `4b9daa0b-c610-46f9-91e9-2ab197fa1b39` | `aaa3e878-c15f-411a-a000-2e8e1b51a7cb` |
| demon | `42113b5b-4c2c-4717-82ec-6920343d6956` | `37adf0b0-b783-47d5-93f0-5da2924b7e10` | `a8cdfd27-5c48-4903-870c-457b45c065ab` | `e7fc107b-62d0-4fdf-864c-535314fe4d55` |
| dogfolk | `9658bef6-a429-4493-9ba5-47c50da810e3` | `ad0cd852-c927-4df7-9150-6202b6a731f2` | `4e807b80-5172-4594-8fa4-473e5e983ca3` | `99889755-a270-467b-a647-ef0cd96bd367` |

Side, looking right, mirrored for the way left (references: the back, then the face; `thinking_level: high`):

| | warrior | rogue | mage | tank |
|---|---|---|---|---|
| human | `85dfb9f8-9bc9-4f7f-8c1f-61a32c3cdc78` | `0f0fb7d6-de52-41aa-aedd-7e8be3e76fc0` | `f8c1d390-fc99-4ac1-a212-6b6867ae10e2` | `a0552e3b-d2fa-4f16-a0f5-91b31ad2163b` |
| orc | `eacddc3e-deeb-4a3f-a98a-20eb3b0c8f8e` | `878e5453-3ca6-48eb-85b9-7e668f12c958` | `2a2d7aa8-a734-4806-9b0e-552c775aec4c` | `2d8d58b3-335b-45ce-a8c7-1af17c07c012` |
| skeleton | `6e94cadd-e0f6-415b-93bf-0a6e29f0bf4b` | `74eac35b-2579-442e-9b78-bc8de8c95566` | `90cb411a-2657-4bcf-908d-900a2562f9c0` | `1fb91b53-2f77-4077-84bd-0a84eafe8319` |
| demon | `fb0c23ad-3b18-4021-8f54-c58e22728682` | `f86cb8d0-ce31-4966-a2d5-12d364cf9940` | `570cb366-fbd4-4528-8b67-ea847651eff3` | `89da9e0c-2379-459f-b32e-88621a6c1f80` |
| dogfolk | `52df2616-0e6e-42d1-a222-4ba1eb45b514` | `ef272a9e-99e5-4188-95b7-9d9083b9d673` | `d4c249a7-7ac6-4cc5-bb95-4bac96caf599` | `001bd615-aeac-4e2e-a213-3e05c78d372e` |

- **The torch changes sides on the picture from behind** (it stays in the same hand): x 0.21 of the canvas instead of 0.71. The prompt has to say so.
- **The side needs a new pose.** With the face alone as the reference it comes out half-turned again. What worked: the back as image 1, the face as image 2, "draw a new drawing with a NEW pose, like an Egyptian relief, nose, chest, knees and toes point to the right edge".
- **Tower shields turn brown from the side:** ask for the faded steel-blue planks. Tails and cloaks spread past the window: "no farther left than the edge of the base".
