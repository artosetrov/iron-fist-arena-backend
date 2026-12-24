# Boss flow and daily quests — backdrops (2026-12-20)

Art's picks from the canvas "Hexbound — кит v2 и экраны" (2026-12-20): the die sheet К1/К2, daily quests Д1 and
the whole boss flow Б1–Б6. Screens and cinematics: `Hexbound/CLAUDE.md` → Motion System → *Boss flow*;
canvas notes: project doc `claude/BOSS_FLOW_DICE_QUESTS_PROTOTYPE_2026-12-20.md`.

Model `nano_banana_3` (Higgsfield), 9:16, 2k → 1530×2720, the `SCREEN_BACKDROPS_PROMPTS.md` template (common tail),
anchors `175e7278-3494-4479-9fe5-d89702f31dd7` (`bg-hall-of-champions`) + the quest board below. Shipped as JPEG
imagesets, @3x 1530×2720, @2x 1020×1813, @1x 510×907, quality 76.

| Asset | Where | Job | Alternate |
|---|---|---|---|
| `bg-pit-training-camp` | Training Camp boss pit: the dungeon screen, the dossier, the intro, the shatter, the awakening (`BossPitBackdrop`) | `8d18613c-381a-4058-9a8f-129ad5f9e7c9` | `76f5342b-9ed5-4a8c-985c-821e9b08c36d` |
| `bg-pit-desecrated-catacombs` | Desecrated Catacombs boss pit (same screens) | `7a6f815b-aae4-4a1d-a17a-05c3b3b1845f` | `b6cb0e6c-9cc4-43ad-8b2e-9ac680602fe5` |
| `bg-pit-volcanic-forge` | Volcanic Forge boss pit (same screens) | `7c0c7d9d-1c72-4bec-b483-3c04878a1f30` | `ec854d2d-5aa7-4ef5-a70e-2dc16763faca` |
| `bg-pit-fungal-grotto` | Fungal Grotto boss pit (same screens) | `84bffc7a-5e59-4873-8884-56e5eb811f06` | `52b74d7b-2835-4feb-9aa8-81e70c684bd1` |
| `bg-pit-scorched-mines` | Scorched Mines boss pit (same screens) | `838f2ce5-9538-4336-9d5a-e22a2143c730` | `e93f598d-4717-4b90-9c80-10ee690f2250` |
| `bg-pit-frozen-abyss` | Frozen Abyss boss pit (same screens) | `b3715251-31b5-47c1-bfc6-e09a85ee7662` | `752dae9f-b424-42a8-9071-76e1508fc7b0` |
| `bg-pit-realm-of-light` | Realm of Light boss pit (same screens) | `62a3e60a-f8dd-4b28-a3de-0a8e8bd6c2ff` | `8100ff9d-493f-40bb-bd8d-d76e0763acc4` |
| `bg-pit-shadow-realm` | Shadow Realm boss pit (same screens) | `b4f533de-ccf3-4484-8bb9-94032ef54e92` | `a83b392f-a5d0-41ef-a75f-ef966ba8ad4d` |
| `bg-pit-clockwork-citadel` | Clockwork Citadel boss pit (same screens) | `ae26945a-41a1-42f1-a8c1-33d59f036c1e` | `1629eea2-2e12-4719-87a3-f51c89ec78ba` |
| `bg-pit-infernal-throne` | Infernal Throne boss pit (same screens) | `0ea4c851-b6e0-4cdd-93ce-fef5c85b682d` | `4a14e38b-0e3b-49bb-b219-6f33b35f9259` |
| `bg-pit-abyssal-depths` | Abyssal Depths boss pit (same screens) | `eeab07d4-d727-494a-a670-489a8e570b04` | `96ac4779-126c-4836-bf9d-0fe2e708245f` |
| `bg-quest-board` | Daily quests (`ScreenBackdrop`) | `555cc2d2-d4ec-4eeb-8087-1cbf3cc74624` | `73ac6d52-…` |

`bg-quest-board`: a room with the quest board, the template's tail, anchor `bg-hall-of-champions`; the full prompt is
stored with its job.

## Boss pit — `bg-pit-training-camp`

> Pen and ink illustration of a training camp boss pit at night seen from the arena floor, a round sunken sand arena with a low ring of rough grey stones and a weathered wooden palisade behind it, a heavy iron-banded wooden gate with hanging chains in the back wall, two tall iron braziers at the left and right edges with flat orange flames, tattered blood-red training banners on poles, a battered straw training dummy and a weapon rack with practice swords at the far side, old dented shields and broken spears near the walls, the sand floor in the middle wide, empty and flat with faint scuff marks and a few cracked flagstones so a large creature can stand there, a dark night sky with a flat crescent moon and silhouetted pine trees in the upper third, bold black ink outlines on every element, colored with muted earth tones of gray stone, brown oak, dark iron and bone with ember orange and blood red accents, lit by one key light from the upper left, warm bone-coloured key, cool slate-grey shadows, no cast shadow on the ground, full-bleed vertical scene for a mobile game screen background, same drawing style, line weight and palette as the reference images, the upper third darker and quiet, the middle and lower parts calm with big quiet shapes so interface panels can sit over them, comic book lineart style, crisp sharp black outlines, fantasy RPG rulebook illustration, not a painting, not concept art, not a 3D render, no blur, no glow, no fog, no text, letters or logos, no people, no particles

The boss stands on the middle of the sand: the screens put its feet at 0.62–0.66 of the screen height.

### Pits for the other ten dungeons (2026-12-20, Art: "да сделай")

Every dungeon now has its pit; `BossPit.asset(for:)` finds `bg-pit-<dungeon id with hyphens>`, and a dungeon added
later without one falls back to its boss's corner of the trail map (`BossLairBackdrop`).

Same model and size, two variants each, the pick is in the table above. References, in this order: the approved
Training Camp pit `8d18613c-381a-4058-9a8f-129ad5f9e7c9` (golden anchor: camera, framing, the empty middle floor)
and `bg-hall-of-champions` `175e7278-3494-4479-9fe5-d89702f31dd7` (style). Places and accents come from
`DUNGEON_TRAIL_MAPS_PROMPTS.md`; Abyssal Depths (seeded in `backend/prisma/seed-dungeons.ts`, no trail map yet) got its
own drowned-temple subject, made after the other nine. Picked on a phone frame (440×956 pt, `scaledToFill`, the room's scrim, a boss of
the dungeon with its feet at 0.64): every floor stays clear where the boss stands.

Each prompt is the opening below + the dungeon's subject + the tail. One change from the Training Camp prompt:
"same drawing style, line weight and palette as the reference images" → "same drawing style and line weight as the
reference images", so each dungeon keeps its own colours instead of the anchor's browns.

Opening:

> Reference image 1 is the approved boss pit of another dungeon: match its camera height, framing, depth and empty central floor, and its drawing style, but do not copy its place, props or colours. Reference image 2 is a style reference only.

Tail (after the subject's palette):

> lit by one key light from the upper left, warm bone-coloured key, cool slate-grey shadows, no cast shadow on the ground, full-bleed vertical scene for a mobile game screen background, same drawing style and line weight as the reference images, the upper third darker and quiet, the middle and lower parts calm with big quiet shapes so interface panels can sit over them, comic book lineart style, crisp sharp black outlines, fantasy RPG rulebook illustration, not a painting, not concept art, not a 3D render, no blur, no glow, no fog, no text, letters or logos, no people, no particles

Subjects (each ends with its palette and accents, then the tail):

**desecrated_catacombs**

> Pen and ink illustration of the Desecrated Catacombs boss pit, a vast burial hall deep beneath an abandoned cathedral, seen from the crypt floor, a round sunken floor of grey flagstones with a low ring of cracked tomb slabs, rough rock walls with rows of skull niches behind it, a heavy rusted iron crypt gate with hanging chains in the back wall under a cobweb-draped stone arch, two tall iron candelabras at the left and right edges with flat violet candle flames, stone sarcophagi with cracked lids, burial urns and a collapsed column at the far side, scattered old bones and rusted swords near the walls, the flagstone floor in the middle wide, empty and flat with faint cracks so a large creature can stand there, a dark vaulted stone ceiling with hanging roots and chains in the upper third, bold black ink outlines on every element, colored with muted grey stone, bone white, charcoal and dark iron with sickly violet accents, …

**volcanic_forge**

> Pen and ink illustration of the Volcanic Forge boss pit, an abandoned dwarven forge-hall in the heart of a volcano, seen from the forge floor, a round arena of riveted iron plates and cooled black basalt with a low ring of rough basalt blocks, a channel of flat orange molten lava running along the back wall, a heavy bronze forge gate with hanging chains in the back wall, two huge iron crucibles on chains at the left and right edges with flat orange molten metal, colossal broken anvils, a giant forge hammer, tongs and bellows at the far side, slag heaps and cooling ingots near the walls, the iron floor in the middle wide, empty and flat with faint rivets so a large creature can stand there, a dark cavern ceiling with hanging chains in the upper third, bold black ink outlines on every element, colored with muted black basalt, charcoal, rust brown and dark iron with molten orange accents, …

**fungal_grotto**

> Pen and ink illustration of the Fungal Grotto boss pit, a sunken cavern swallowed by giant fungi, seen from the cave floor, a round hollow of flat rock under soft moss with a low ring of huge spotted toadstools and tangled roots, the giant rotten roots of a colossal tree wrapped in shelf fungi arching over the back wall, two towering mushrooms with wide spotted caps at the left and right edges, spore puffballs, rotten logs and bones overgrown with moss at the far side, still green pools and hanging moss curtains near the walls, the mossy floor in the middle wide, empty and flat with a few flat stones so a large creature can stand there, a dark cave ceiling hidden behind enormous mushroom caps and hanging roots in the upper third, bold black ink outlines on every element, colored with muted dark olive, earthy brown, charcoal and bone white with sickly pale green accents, …

**scorched_mines**

> Pen and ink illustration of the Scorched Mines boss pit, a deep goblin gold mine where the shafts broke into magma, seen from the mine floor, a round cavern floor of flat rock with a low ring of toppled ore carts, rubble and heaps of gold ore, a wall of cracked rock with seams of flat red-orange magma behind it, a timber mine portal braced with heavy beams in the back wall with mine rails curving into it, two tall timber props at the left and right edges with iron lanterns with flat orange flames, broken winches, buckets and pickaxes stuck in the rock at the far side, gold ore veins and scaffolding near the walls, the rock floor in the middle wide, empty and flat with faint rail marks so a large creature can stand there, a dark rock ceiling with timber beams, ropes and hanging chains in the upper third, bold black ink outlines on every element, colored with muted soot black, charcoal, rust brown and weathered timber with ember red-orange and gold accents, …

**frozen_abyss**

> Pen and ink illustration of the Frozen Abyss boss pit, an ice cavern at the bottom of a glacier, seen from the ice floor, a round plateau of packed snow and frosted stone with a low ring of jagged ice crystals, a frozen waterfall and a cracked frozen throne against the back wall, two huge pale ice crystal spires at the left and right edges, frozen bones, a sword and a shield trapped in clear ice at the far side, snow drifts, wind-carved rocks and frost-covered tattered banners near the walls, the snow floor in the middle wide, empty and flat with faint cracks so a large creature can stand there, a dark ice ceiling with huge hanging icicles in the upper third, bold black ink outlines on every element, colored with muted slate grey, ice white, cold blue and charcoal with pale cyan accents, …

**realm_of_light**

> Pen and ink illustration of the Realm of Light boss pit, a ruined sun-temple of a fallen radiant order high above the clouds, seen from the temple floor, a round sanctum of cracked white marble paving with a faded golden sun mosaic and a low ring of broken marble steps, tall broken colonnades behind it, a huge cracked crystal prism on a golden altar in the back under a ruined marble archway with a broken golden sun disc, two golden braziers on tall stands at the left and right edges with flat pale yellow flames, toppled bells and statues of faceless saints at the far side, crystal shards, ivy and faded gold banners near the columns, the marble floor in the middle wide, empty and flat with faint cracks so a large creature can stand there, a dim golden-grey sky behind heavy clouds in the upper third, bold black ink outlines on every element, colored with muted bone white marble, pale stone, muted gold and grey with pale gold accents, …

**shadow_realm**

> Pen and ink illustration of the Shadow Realm boss pit, the largest island of black rock floating in an endless void, seen from the island floor, a round arena of cracked black obsidian paving with a low ring of broken stones, a ring of tall jagged obsidian shards around a torn rift drawn as flat dark violet shapes in the back, heavy chains anchoring the island running off the edges, two shattered black pillars at the left and right edges with dark violet crystal growths, dead black trees and floating rock fragments at the far side, crumbling bridge stumps near the edges, the obsidian floor in the middle wide, empty and flat with faint cracks so a large creature can stand there, an endless dark void with faint violet stars in the upper third, bold black ink outlines on every element, colored with muted black, charcoal, cold grey and dark violet with dim violet accents, …

**clockwork_citadel**

> Pen and ink illustration of the Clockwork Citadel boss pit, the core of a vast brass-and-iron fortress-machine, seen from the platform floor, a round platform of riveted iron plates and brass floor grating with a low brass railing, colossal interlocking gears and pistons behind it, a huge cracked clock face without numerals in the back wall, two tall steam pipe columns with valves at the left and right edges, chains and pulleys, broken automaton parts and crates of cogs at the far side, conveyor belts and vents near the walls, the iron floor in the middle wide, empty and flat with faint rivets so a large creature can stand there, a dark ceiling of girders, chains and hanging gears in the upper third, bold black ink outlines on every element, colored with muted tarnished brass, dark iron, charcoal and smoky grey with warm brass gold accents, …

**infernal_throne**

> Pen and ink illustration of the Infernal Throne boss pit, the burning hell-citadel of an archfiend, seen from the arena floor, a round arena of cracked black stone and blood-red flagstones with a low ring of obsidian spikes, a towering black stone dais with a huge empty horned throne of bones and iron against the back wall, chained pillars with horned skulls, two fire pits at the left and right edges with flat crimson-orange flames, iron cages and spiked chains at the far side, brimstone vents and faceless demonic statues near the walls, the stone floor in the middle wide, empty and flat with faint cracks so a large creature can stand there, a dark smoky sky tinted red in the upper third, bold black ink outlines on every element, colored with muted black stone, charcoal, dried-blood red and dark iron with hellfire crimson-orange accents, …
**abyssal_depths**

> Pen and ink illustration of the Abyssal Depths boss pit, a drowned temple on the ocean floor beneath the world, seen from the sunken floor, a round arena of cracked flagstones crusted with barnacles and patches of coral with a low ring of sea-worn stones, a sunken temple wall with a heavy barnacled iron gate hung with rusted anchor chains in the back, two tall coral-crusted iron braziers at the left and right edges with flat pale teal flames, the broken hull of a sunken ship and a toppled figurehead at the far side, giant clam shells, kelp, old anchors and a rusted treasure chest near the walls, the flagstone floor in the middle wide, empty and flat with faint cracks and a little sand so a large creature can stand there, a dark deep-water gloom with long hanging kelp and the shadowed keel of a sunken ship overhead in the upper third, bold black ink outlines on every element, colored with muted deep teal, slate blue, charcoal and bone white with sea green and pale coral accents, …

## The awakening (2026-12-24)

Art's pick: the short cut of the prototype "Rusty Golem: пробуждение" (project doc
`claude/BOSS_AWAKENING_HORROR_PROTOTYPE_2026-12-24.md`). `nano_banana_3`, 2k. The first job's reference is
`boss-rusty-golem-full@3x`; the other two were anchored to that job.

| Asset | Job | What |
|---|---|---|
| `fx-boss-eyes` | `4c732163-d055-4c67-bd59-1e7515d7f247` | the eyes out of a close-up of the Rusty Golem's roaring head, used for every boss |
| `fx-boss-gore` | `0fe632ca-1467-491e-890a-71adea8b9f6c` | oil, molten wax and fire bursting at the viewer, hollow core |
| `fx-boss-crater` | `6782010f-6f02-44ff-b6e3-9bdab77a9881` | the ground broken under the boss, fire in the fissures |
| `fx-boss-seal`, `fx-boss-seal-broken` | upscale `84bcbc97-4e35-462c-a3fe-cc7ee90ba8ca` | `rush2-map-seal` and `gate-seal-broken`, 95 pt and soft at this size |
| `fx-boss-link` | — | one link of `crest-chain` |

Exceptions to ART_STYLE_GUIDE: keyed out of green (magenta would eat the reds), the prompts did not carry the style
bible verbatim, and the fire inside the burst and the fissures is painted. Glow, shake and motion are code.

    python3 scripts/boss_awakening_cut.py <masters> <pieces>
    python3 scripts/fx_assets.py <pieces> --only awakening

The same day `gate-seal-broken` lost the magenta left in its middle (re-exported from the upscale).

## Sprites the cinematics reuse (no new art)

`fx-slash`, `fx-crack-great` (cut to the boss's own outline in code), `fx-chip-1…4`,
`fx-dust-1…3`, `fx-ring`, `fx-sparks`, `rush2-stamp-slain` (the Descent's approved worded stamp), `card-frame-1`
(the dossier's card), `hero-level-seal`.
