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
- A new race or class needs its figurines, or the pawn is blank.
