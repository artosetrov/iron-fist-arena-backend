# Pen-and-ink icon set — 2026-11-15

Every game-content icon in one style: the pen-and-ink set started in
[CURRENCY_ICONS_PROMPTS.md](CURRENCY_ICONS_PROMPTS.md). This pass redrew the 33
icons still in the old casual/cartoon style and added 13 new ones so the game can
stop showing SF Symbols for content (currencies, items, stats, effects, rewards,
buildings). UI chrome — close, back, chevrons, checkmarks, plus/minus, info,
stars, PvP rank badges — stays a system glyph on purpose.

## Generation

- Model `nano_banana_2_1`, 1:1, resolution `2k`, thinking `medium`, credits (not unlim). 2 credits each, 92 total.
- Two style anchors as `image_references`: `chest_godplate` (`1c5bda93-1f54-4c55-9261-c03d3d8fe087`) and the `icon-gold` job (`c4d94b97-54b3-4355-ba41-94e3d40ee643`).
- Chroma key opposite the subject's colours: magenta `FF00FF`, or green `00FF00` for pink/red/violet subjects.
- Higgsfield runs about 8 jobs at once; a 9th returns `429 rate_limit_reached`.

**Prompt** = prefix + subject + tail.

Prefix:

> Images 1 and 2 are STYLE ANCHORS from the same item icon set: match their pen-and-ink linework, outline weight, lighting and colouring exactly; do not copy their subjects. Pen and ink illustration of

Tail (`{KEY}` = `magenta (#FF00FF)` or `green (#00FF00)`):

> , bold black ink outlines on every element, a single game icon, big clear shapes that read at a tiny 16 pixel icon size, lit by one key light from the upper left, warm bone-coloured key, cool slate-grey shadows, no cast shadow on the ground, isolated on a flat bright {KEY} background, centred with margin, the subject filling about 80% of the frame, one subject only, comic book lineart style, crisp sharp black outlines, fantasy RPG rulebook illustration, not a painting, not concept art, not a 3D render, no blur, no glow, no fog, no text, letters, numbers or logos, no particles, no sparkles. The ENTIRE background is one flat, uniform, solid bright {KEY} colour edge to edge, no pattern, no stripes, no frame, no border.

## Ingest

`scripts/ingest_generated_sprite.py <raw> <name> --key <KEY> --pt 160 --margin 18 --lossless`, then pad to a square and write 160 / 320 / 480 px through imagequant (quality 70–95). `Contents.json` carries `"template-rendering-intent": "original"` so `.foregroundStyle` never tints the art. Each icon was checked on a dark sheet at 130 / 32 / 18 px.

## Icons

| # | Asset | Kind | Key | Higgsfield job | Subject |
|---|---|---|---|---|---|
| 1 | `icon-arena` | redraw | `FF00FF` | `079a52e9-9474-47c1-9e3c-5242183ade13` | _prompt kept in the Higgsfield job_ |
| 2 | `icon-shop` | redraw | `00FF00` | `783e0d53-87bb-4d45-9a39-45fb778a5043` | _prompt kept in the Higgsfield job_ |
| 3 | `icon-tavern` | redraw | `FF00FF` | `da094aec-993d-4b9b-afb0-8449b975361f` | _prompt kept in the Higgsfield job_ |
| 4 | `icon-dungeons` | redraw | `FF00FF` | `4c23f635-5b8f-4669-840b-c496cf1272dc` | _prompt kept in the Higgsfield job_ |
| 5 | `icon-chest` | redraw | `FF00FF` | `65f746ae-143f-4eb8-bf19-1950641adeda` | _prompt kept in the Higgsfield job_ |
| 6 | `icon-pvp-rating` | redraw | `00FF00` | `e7207fa5-5ad5-4adc-94ae-6f0ad3263d58` | _prompt kept in the Higgsfield job_ |
| 7 | `icon-wins` | redraw | `FF00FF` | `7141abc5-37e2-4dd2-b532-ed3cf002bb9c` | _prompt kept in the Higgsfield job_ |
| 8 | `icon-leaderboard` | redraw | `FF00FF` | `9cf3bad5-70b2-46e1-b31e-d4ab4229f53f` | _prompt kept in the Higgsfield job_ |
| 9 | `icon-agility` | redraw | `FF00FF` | `0e7561bf-1bf8-448c-9133-2f83d1c33179` | _prompt kept in the Higgsfield job_ |
| 10 | `icon-amulet` | redraw | `FF00FF` | `129da40e-a778-4768-9aa3-ba74153eb34f` | _prompt kept in the Higgsfield job_ |
| 11 | `icon-balance` | redraw | `FF00FF` | `2440dcdd-6eb0-4272-9ccc-c49401757a5d` | _prompt kept in the Higgsfield job_ |
| 12 | `icon-belt` | redraw | `00FF00` | `a6a701bf-a673-4ebc-873d-4b6d047f8c5f` | _prompt kept in the Higgsfield job_ |
| 13 | `icon-boots` | redraw | `00FF00` | `efd24445-a9dd-40b3-863d-58f65fad5017` | _prompt kept in the Higgsfield job_ |
| 14 | `icon-charisma` | redraw | `FF00FF` | `9a5f01c4-a830-4c8c-bde8-41559a2a9faf` | _prompt kept in the Higgsfield job_ |
| 15 | `icon-endurance` | redraw | `FF00FF` | `aef0170d-2266-4610-8844-411899ef0185` | _prompt kept in the Higgsfield job_ |
| 16 | `icon-gloves` | redraw | `00FF00` | `c85767a1-35c5-497b-9455-08b5bacc030c` | _prompt kept in the Higgsfield job_ |
| 17 | `icon-gold-mine` | redraw | `FF00FF` | `0b4de74f-0936-4300-8ddf-a6db00c91f66` | _prompt kept in the Higgsfield job_ |
| 18 | `icon-helmet` | redraw | `00FF00` | `da7cacb1-95a8-43f6-bc09-376a55738353` | _prompt kept in the Higgsfield job_ |
| 19 | `icon-intelligence` | redraw | `00FF00` | `5f12e585-f1bb-4629-a4a3-846de5dcd898` | _prompt kept in the Higgsfield job_ |
| 20 | `icon-legs` | redraw | `FF00FF` | `44eac477-ef5d-4258-b947-fd0d9e356d82` | a pair of dark steel leg greaves standing side by side, rounded knee guards with rivets, leather straps at the back, dents and scratches with crosshatched shading |
| 21 | `icon-luck` | redraw | `FF00FF` | `b53e7915-4dee-42c2-ac1c-8f2dc1d1a556` | one old worn bronze coin standing upright at a slight 3/4 angle, a deep green four-leaf clover pressed into the middle of its face, a raised rim with nicks, crosshatched shading on the bronze |
| 22 | `icon-losses` | redraw | `00FF00` | `9e2bfd7c-c194-4c1e-a680-c12adaa85746` | one broken heater shield split down the middle by a jagged crack, the two halves slightly apart, dark crimson painted face with chipped paint and a dented iron rim, crosshatched shading |
| 23 | `icon-relic` | redraw | `00FF00` | `9cbea205-8a6f-4c18-9085-538c4f4aa276` | one crystal orb of deep violet glass with a pale swirl of mist drawn inside it, held in a dark bronze stand shaped like three curled claws, crosshatched shading on the bronze, thin highlight on the glass |
| 24 | `icon-ring` | redraw | `00FF00` | `5383c101-5517-4dfc-a322-c276fecaecb3` | one heavy gold signet ring seen at a 3/4 angle, a large faceted blood-red ruby set on top in a raised claw setting, engraved band, polished yellow gold (#FFD700) with amber (#D4A537) mid-tones and dark bronze crosshatched shading |
| 25 | `icon-settings` | redraw | `FF00FF` | `15eb3f04-b924-4e22-9310-97ef9127afc7` | one heavy bronze cogwheel seen almost face-on, thick square teeth, a dark iron hub with four rivets, small teal runes engraved in a ring around the hub, worn edges with crosshatched shading |
| 26 | `icon-shell-game` | redraw | `FF00FF` | `65f88bc7-81bf-4165-a6d3-f19426488f22` | three small upturned brown clay cups in a row on a short wooden plank, the middle cup tipped slightly to reveal a small bone-white ball underneath, chips on the clay rims, crosshatched shading |
| 27 | `icon-stamina-timer` | redraw | `FF00FF` | `ad71d80f-da3d-4bc2-aaeb-299dbef443f3` | one hourglass with a dark carved wooden frame and three turned posts, the glass bulbs holding bright teal sand, most of it in the lower bulb and a thin stream falling, crosshatched shading on the wood |
| 28 | `icon-strength` | redraw | `00FF00` | `45a24496-3620-4f19-aa45-29b53aed3753` | one muscular bare arm bent at the elbow and flexing, fist clenched upward, a brown leather bracer with iron studs around the forearm, tanned skin with crosshatched muscle shading |
| 29 | `icon-switch-char` | redraw | `FF00FF` | `f6fad1ce-f650-4694-9d58-9eb13c7c6943` | a small steel knight helmet with a visor on the left and a pointed deep blue wizard hat on the right, two thick curved bronze arrows forming a circle around them, one arrow arcing over the top to the right and one arcing underneath to the left, crosshatched shading |
| 30 | `icon-training` | redraw | `00FF00` | `2aa35e78-4478-42a4-b342-2b78b63fec1a` | one straw training dummy on a wooden post with a crossbar for arms, a burlap sack head tied with rope, a red-and-white painted round target on its chest with two arrows stuck in it, straw poking out at the ends, crosshatched shading |
| 31 | `icon-vitality` | redraw | `00FF00` | `82c479b6-a44b-46a7-9eb3-5b11f8ba10e7` | one heart-shaped faceted crystal of deep blood red, set in a thin ornate gold frame with small claws holding it, bright bone-white facet highlights on the upper left, dark crimson crosshatched shading on the lower right |
| 32 | `icon-weapon-offhand` | redraw | `FF00FF` | `1b91fee3-10f3-4cc5-a596-18168f229a89` | one round wooden buckler shield seen almost face-on, vertical brown oak planks, a riveted dark iron rim and a domed iron boss in the centre, scratches and nicks in the wood with crosshatched shading |
| 33 | `icon-wisdom` | redraw | `FF00FF` | `72b69f7d-658a-457d-85ce-8076f79e94af` | one open ancient book seen from slightly above, thick yellowed parchment pages fanning open, a few abstract pale blue rune marks drawn on the pages, worn dark brown leather cover with brass corner caps, a red ribbon bookmark hanging down, crosshatched shading |
| 34 | `icon-flame` | new | `00FF00` | `1a999c5d-4f69-43ec-b82a-1c7fe372a072` | one tall flame shaped like a teardrop, made of curling fire tongues in bright yellow at the core, orange in the middle and deep red at the edges, rising from a small heap of dark coals, solid flat-coloured shapes with black ink outlines around every tongue of fire |
| 35 | `icon-magic` | new | `00FF00` | `18d43931-90fc-478a-99e7-4d6ca7abdf1a` | one eight-pointed star made of long faceted pale violet crystal shards radiating from a round violet gem in the centre, four long points and four short points, sharp facets with bone-white highlights and deep purple crosshatched shading |
| 36 | `icon-sword` | new | `FF00FF` | `fe306996-1e6e-44c6-bba1-d424c654131a` | one straight steel longsword placed diagonally from lower left to upper right, a bright polished blade with a central fuller, a bronze crossguard, a brown leather-wrapped grip and a round bronze pommel, crosshatched shading on the steel |
| 37 | `icon-shield` | new | `FF00FF` | `bfc4e2dd-7f7b-4674-8e12-8485fa05be6f` | one steel heater shield seen face-on, a raised central ridge running top to bottom, a thick bronze rim with rivets, polished grey steel with crosshatched shading and a few dents |
| 38 | `icon-potion` | new | `00FF00` | `ae2ad2e8-0acc-4370-9974-e674d4f030ff` | one round-bottomed glass potion flask with a short neck and a cork stopper, filled with bright red liquid, a small parchment tag tied to the neck with string, a bone-white highlight on the glass, crosshatched shading |
| 39 | `icon-poison` | new | `FF00FF` | `a32fdaed-e4c1-4144-bf32-dbb56a0ed092` | one tall narrow glass vial filled with bright toxic green liquid, a small bone-white skull carved as its stopper, a thin drip of green running down the outside of the glass, bone-white highlight on the glass, crosshatched shading |
| 40 | `icon-bolt` | new | `FF00FF` | `a16049b1-2684-4672-a44d-42453f55e9c2` | one thick jagged lightning bolt as a solid zigzag shape running from upper right to lower left, bright pale yellow and bone-white on the lit side, darker amber on the shadow side, sharp angular edges, solid flat-coloured shape with a heavy black ink outline |
| 41 | `icon-map` | new | `FF00FF` | `9f028eae-19f5-4ded-9a46-7d3ed7123d41` | one old parchment treasure map unrolled with curled edges, a dotted brown path winding across simple drawn hills and trees to a bold red X, a small dagger stuck through one corner, yellowed paper with crosshatched shading in the creases |
| 42 | `icon-guild` | new | `00FF00` | `d05d16ef-533d-421b-b25d-0e758831bcfd` | one hanging heraldic banner of deep crimson cloth on a dark wooden crossbar with bronze finials, the bottom cut into a swallowtail, a gold emblem of a crossed sword and shield sewn in the middle, cloth folds with crosshatched shading |
| 43 | `icon-medal` | new | `FF00FF` | `b23c2ad8-54d8-4038-9cb5-8431654ab473` | one gold medal shaped like a sunburst with short pointed rays, a round red ruby set in the centre, hanging from a short folded deep blue ribbon at the top, polished yellow gold (#FFD700) with amber (#D4A537) mid-tones and dark bronze crosshatched shading |
| 44 | `icon-frost` | new | `FF00FF` | `a9d68c2e-8e07-4d1a-ab3f-6f9416240dbb` | one large six-armed snowflake made of thick faceted pale blue ice crystal, each arm with two short side branches, a hexagonal centre, bone-white highlights on the facets and deeper icy blue crosshatched shading |
| 45 | `icon-crit` | new | `00FF00` | `a25a2974-fa94-4f49-9d71-3741bb840391` | one round archery target made of woven straw with painted rings of red and bone-white, a single black-fletched arrow struck dead centre in the bullseye at an angle, small cracks radiating from the hit, crosshatched shading |
| 46 | `icon-backpack` | new | `00FF00` | `b81bc5a8-f46f-4176-9ac1-93aea431983d` | one adventurer's brown leather backpack seen from the front, a flap closed with two bronze buckles, a rolled grey bedroll strapped on top, a small tin cup hanging from a side strap, stitched seams and worn leather with crosshatched shading |

## In code

`Theme/GameIcon.swift`:

- `GameIcon.painted` maps each content SF Symbol to its painted asset (`bolt.fill` → `icon-bolt`, `crown.fill` → `icon-fortune-x3`, `shippingbox` → `reward-loot`, …).
- `GameIcon.stamina`, `.poison` and `.shard` cover meanings one symbol cannot carry: `bolt.fill` is both stamina and a lightning strike.
- `GameGlyph(_:)` is a drop-in for `Image(systemName:)`. It draws the painted asset when the catalogue has one and the symbol otherwise. Size it with `.font(...)` as before, or call `.resizable()` and give it a frame. Asset names (`icon-…`, `hud-…`, `reward-…`) are accepted too.

New content glyphs go through `GameGlyph`. A symbol with no painted art yet still renders as the SF Symbol until it gets an entry in `GameIcon.painted`.
