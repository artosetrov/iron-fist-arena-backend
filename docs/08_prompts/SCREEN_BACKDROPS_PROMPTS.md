# Screen backdrops and the gold back arrow (2026-12-19)

Painted rooms behind whole screens (`ScreenBackdrop`, `Views/Components/ScreenLayout.swift`) and the
painted back arrow (`ForgedBackArrow`, `.forgedBack`). Asked for by Art on 2026-12-19: "фоны для большей
атмосферы" for the redesigned leaderboard, messages, hero status and appearance screens, and a back arrow
that reads ("стрелку назад плохо видно… убрать фон под ассетом… сделать жёлтой в стиле игры").

Model `nano_banana_3` (Higgsfield), ART_STYLE_GUIDE template. Backdrops follow the `bg-black-market`
precedent: 9:16, full-bleed scene instead of "isolated on a flat magenta background, centred with margin,
one subject only", a darker quieter upper third for the title, style anchors `bg-black-market` and `bg-shop`.

## Backdrops (9:16, 2k → 1530×2720)

Shipped as JPEG imagesets, @3x 1530×2720, @2x 1020×1813, @1x 510×907, quality 76.

| Asset | Screen | Job |
|---|---|---|
| `bg-hall-of-champions` | Leaderboard | `175e7278-3494-4479-9fe5-d89702f31dd7` |
| `bg-raven-post` | A conversation (Guild Hall → Scrolls → thread) until 2026-12-26; not referenced since | `77cd6487-4f13-47f3-931e-7a70baece2c5` |
| `bg-pigeon-loft` | Messages and a conversation (2026-12-26) | `4a1984c0-819d-4a7e-b8c3-8827b31edf37` — see `DAILY_TRIBUTE_PIGEON_POST_ART_2026-12-26.md` |
| `bg-tribute-vault` | Daily Tribute (2026-12-26, not a `ScreenBackdrop`: `DescentBackdrop`, night grade) | `d442586b-4dba-434a-94d9-9a4b06e6c9f1` — the same doc |
| `bg-armory` | Hero (every tab) | `065e828d-4656-47c7-93b9-4db52293c70b` |
| `bg-wardrobe` | Appearance | `4ba6c348-dab5-4f41-90bc-a7b40725aba3` |
| `bg-quest-board` | Daily quests (2026-12-20) | `555cc2d2-d4ec-4eeb-8087-1cbf3cc74624` — see `BOSS_FLOW_PROMPTS.md` |
| `bg-pit-training-camp` | Training Camp boss pit (2026-12-20, not a `ScreenBackdrop`: `BossPitBackdrop`) | `8d18613c-381a-4058-9a8f-129ad5f9e7c9` — prompt in `BOSS_FLOW_PROMPTS.md` |
| `bg-pit-<dungeon>` ×10 | The other ten dungeons' boss pits (2026-12-20, `BossPitBackdrop`) | jobs and prompts in `BOSS_FLOW_PROMPTS.md` |

Common tail of every backdrop prompt:

> …bold black ink outlines on every element, colored with muted earth tones of gray stone, brown oak, dark iron and bone with [ACCENT] accents, lit by one key light from the upper left, warm bone-coloured key, cool slate-grey shadows, no cast shadow on the ground, full-bleed vertical scene for a mobile game screen background, same drawing style, line weight and palette as the reference images, the upper third darker and quiet, the middle and lower parts calm with big quiet shapes so interface panels can sit over them, comic book lineart style, crisp sharp black outlines, fantasy RPG rulebook illustration, not a painting, not concept art, not a 3D render, no blur, no glow, no fog, no text, letters or logos, no people, no particles

Subjects:

- **Hall of champions** (accent gold): a long vaulted stone hall seen from its entrance, tall faded banners in bronze, silver, gold and pale blue between thick pillars, a raised three-step dais with three empty pedestals and an empty iron champion's seat, blank stone plaques, trophy shelves with dented helmets, goblets and crossed swords, iron braziers with flat orange flames, small skulls and chains.
- **Raven post** (accent crimson wax red): a castle-tower scriptorium, a heavy oak desk across the lower part with candle stubs (flat yellow flames), rolled parchments tied with string, an inkwell and quill, red wax seals and a brass stamp, an open ledger with blank pages, a wall of pigeonholes full of rolled letters, a black raven on a carved post, a narrow barred window with a flat crescent moon, cobwebs, a skull paperweight.
- **Armory** (accents rust orange and gold): weapon racks with swords, axes and spears, an armor stand with a dented breastplate and horned helm, a straw training dummy with slash marks, a war table with a parchment map and a few bone dice, battered round shields, straw on the stone floor.
- **Wardrobe** (accent amethyst purple): a tall standing mirror in a tarnished gilded frame with dark empty glass, wooden mannequins in a hooded cloak and a jeweled robe, open iron-banded chests overflowing with garments, masks, helmets and feathered hats on hooks, a folding screen with faded panels, candles in iron holders.

Scrim in code (`ScreenBackdrop.Scrim`): `bgPrimary` at 0.74 / 0.34 / 0.40 / 0.70 / 0.86 / 0.94 down the screen (`.standard`), 0.76 / 0.42 / 0.56 / 0.74 / 0.88 / 0.95 (`.text`, a thread of messages), 0.76 / 0.40 / 0.30 / 0.40 / 0.74 / 0.92 (`.open`, the mail's short list over the pigeon loft), plus `DescentVignette(strength: 0.6)`.

## Gold back arrow — `ui-back-gold`

Job `8b0a35c9-f8f7-491b-9075-a1bd6d43d247` (1:1, 1k; picked over the spearhead variant `3c57e0e7-c509-4d99-89eb-97073b26a493`, which reads thin at 34 pt). Anchors: `fk-icon-gold`, `hero-level-seal` (on magenta, upscaled to 512).

> Pen and ink illustration of a single game interface back arrow pointing to the left, a chunky forged gold arrow with a broad triangular arrowhead and a short thick straight shaft, bevelled metal edges and a lightly hammered surface, bold black ink outlines on every element, colored with warm polished gold and dark bronze tones and bright yellow gold accents, a thin dark bronze bevel line running inside the outline, the same gold metal and line weight as the reference images, lit by one key light from the upper left, warm bone-coloured key, cool slate-grey shadows, no cast shadow on the ground, isolated on a flat magenta background, centred with margin, one subject only, comic book lineart style, crisp sharp black outlines, fantasy RPG rulebook illustration, not a painting, not concept art, not a 3D render, no blur, no glow, no fog, no text, letters or logos, no particles, no plate, no frame, no circle behind it

Ingest: `python3 scripts/ingest_generated_sprite.py <raw.png> ui-back-gold --pt 34 --margin 6` → 34×30 pt.

## Message parchment — `scroll-parchment`

Your own letters in a conversation sit on it (9-slice, `resizable(capInsets: 14 pt)`, `.stretch`). Job
`7359f5ca-4e47-4150-8417-42bfc930a1dc` (4:3, 1k), anchor `bg-black-market`.

> Pen and ink illustration of a single blank rectangular sheet of old parchment seen flat from the front, filling most of the frame, straight overall edges with small irregular nicks and gentle tears along all four sides, softly rounded corners, a thin brown inked border line running parallel to the edge just inside it, plain empty writing surface in the middle with faint even paper grain and a few light stains near the edges only, bold black ink outlines on every element, colored with warm beige and pale tan parchment tones and soft sepia brown accents, lit by one key light from the upper left, warm bone-coloured key, cool slate-grey shadows, no cast shadow on the ground, isolated on a flat magenta background, centred with margin, one subject only, comic book lineart style, crisp sharp black outlines, fantasy RPG rulebook illustration, not a painting, not concept art, not a 3D render, no blur, no glow, no fog, no text, letters or logos, no particles, no rolled ends, no seal, no ribbon

Ingest: `python3 scripts/ingest_generated_sprite.py <raw.png> scroll-parchment --pt 120 --margin 2` → 120×86 pt.
