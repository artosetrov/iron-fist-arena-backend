# Race faces and class weapons (2026-12-28)

> **Status**: `canonical`. Replaces the crests of `RACE_ICONS_PROMPTS.md` and `CLASS_ICONS_PROMPTS.md`.

Art, 2026-12-28, with screenshots of the Origin and Class steps: "мне не нравятся значки расы и класса, они мелкие и не читабельные, нужно что-то понятное и прикольное". The old ones were coats of arms: a shield, two crossed weapons, a ribbon, chains and an emblem inside, all of it in 36 pt. The race files had 128 px, a third of what the screen needs.

**The rule: a race is a face, a class is one weapon.** One subject per icon, no shield behind, no crossed pairs, its own colour. The same split the wooden figurines use (`FIGURINES_PROMPTS.md`).

Assets: `Assets.xcassets/HeroIcons/race-face-<origin>` and `class-arms-<class>` (enum raw values), 120 pt at 1x/2x/3x, picked by `CharacterOrigin.iconAsset` and `CharacterClass.iconAsset`. Cut with `python3 scripts/hero_icon_assets.py <masters>`; masters are the raw PNGs named `race-<origin>.png` and `class-<class>.png`.

Model `nano_banana_3`, 1K, 1:1, `background: transparent` (no key). Full prompts are stored with their jobs.

| Asset | What | Higgsfield job |
|---|---|---|
| `race-face-human` | tavern brawler: ginger, bandaged, one eye swollen shut, rotten grin | `a8b8d0a6-7988-4c3e-9d1a-7aae4b24d3bb` |
| `race-face-orc` | green, underbite, two tusks, topknot | `5c5941d4-dfe0-4844-b806-cf98da4b6a36` |
| `race-face-skeleton` | grinning skull, one eyeball, a nail in the crown | `8bd3afe2-9365-405c-8f41-4c28c1ceabcc` |
| `race-face-demon` | broad red mug, grin across the whole face, ram horns coiled at the temples | `3f369764-0b0c-482b-adfb-70d533a92569` (edit of `eb8924c7-e7b1-4237-8989-e6f61a5faf5a`: horns coiled in) |
| `race-face-dogfolk` | grey wolf, torn ear, tongue out | `cbe33610-62fa-4480-b458-55da3a87ad29` |
| `class-arms-warrior` | double axe in blood, dull iron | `0b8e7ebc-3636-480f-a95d-c9348e5ecc21` (edit of `a2074023-f110-4bac-bfc0-9e44aadfc5b5`: darker steel) |
| `class-arms-rogue` | curved dagger dripping green poison | `952ded54-b23c-4b47-b855-793537f0df6a` (edit of `75c9e156-942b-4fd7-bc81-4d4ce987a8c1`: a fatter blade) |
| `class-arms-mage` | wooden claw holding a violet crystal with an eye | `1dd48fc6-9af3-4ee8-aae7-f8643d7fd852` (edit of `9e233b89-edfd-46ff-b0ac-0fa2f5b0d6f6`: the staff ends inside the picture) |
| `class-arms-tank` | bright blue heater shield, steel rim, a big scowling face | `1a468a46-ca91-4df8-b291-0fba6667bbcd` (edit of `368b5839-7950-426a-a00b-a7fbe16c615a`: brighter field, bigger face) |
| `icon-fights` | the sign of a fight: two crossed swords (Challenge, letters, win rate, the hub's calls) | `ac0c540c-7337-4b5e-8ef2-6d1fbd666367` |

`icon-fights` was the Warrior's crest doing a second job. A class sign and a fight sign are two pictures now: never use one for the other.

Style anchors: the merchant `7f4cda43-1682-48ee-8194-b710fdbf0f95` and `icon-helmet` `da7cacb1-95a8-43f6-bc09-376a55738353` for the faces; the human and the demon also carry the premium avatars `37a76682-040a-4cf4-a26e-7ec1118aba3d`; `icon-sword` `fe306996-1e6e-44c6-bba1-d424c654131a` and `icon-helmet` for the weapons.

Subject line on top of the style bible: "HEAD ONLY, no shoulders, no body, no clothes, the neck ends right under the jaw", "exaggerated caricature features, few big clear shapes that read at a tiny 20 pixel icon size, a very thick black outer contour".

Second pass, the same day. Art: "топор очень выделяется, а щит не заметен", "человек не в нашем стиле игры и демон маленький".
- **A face needs the avatars as its style reference**, with "grotesque ugly-funny caricature, bulging bloodshot eyes, rotten teeth, warts, NOT handsome, not a comic-book hero". With the merchant and the helmet alone the human came out a handsome western-comic hero.
- **Horns and ears count into the square.** Wide ones shrink the face: coil them at the temples.
- **The set is weighed side by side.** The axe went to dull iron, the shield to a bright field; `FILL` and `LIGHT` in the script finish the balance.

Not used: a human with brown hair and a stitched cheek (`bcf03099-96e8-4f8f-859d-f39943cf5ddb`, in style, a spare); a lion shield in steel and gold (`ed4426ea-0acb-4f8c-b0b3-2a996869b27b`, grey at 18 pt); a square iron slab with a face for the Guardian (`3ad02371-e13f-4fd8-ad68-17581f24afd8`, at 18 pt a grey blot, not a shield); a hand with violet fire (`11cef36d-1e3f-416d-9efd-8518bbe8e582`) and a horned skull lantern (`9a5de3cf-9768-4881-90c6-78e8616359e5`, next to the Skeleton race it reads as a race) for the Warlock.

## Where they stand
Through `iconAsset`: the creation tiles, the hero card in the forge, the race and class cards the dragon deals (`FateTraitCard`), the born hero, hero select, the arena and its history, friends and the guild's wax seals, the profile. By name: the Battle Pass look reward (`race-face-human`). The admin has its own copy in `admin/public/art/icons.webp` (names in `sprite.tsx`, `CLASS_RU` in `ru.ts`): repack it when an icon changes. Figma's export folder: `figma-assets/04_Icons`.

## In the tile (`ForgeChoiceTile`)
The art is 1.06 of the plate's height and stands on its bottom rim, so about 9 pt climb over the top, inside the row's own gap. Chosen: full light, gold corners. Not chosen: 0.88 of the size, `forgeTileShade`, still readable (before: 60% opacity and half the colour).

Check a new one at 18, 24 and 66 pt before it goes in: it also stands in the hero card's stud, the arena list and the guild's wax seal.

## The bot's eye (`icon-bot-eye`, 2026-12-29)
Art: "instead of the word an icon from the lore, He Who Remembers himself plays for him"; of three drawings he took the eye in torn lids and asked for a pupil. It stands where a rival is a bot (`RivalEyeIcon` in `ForgedKit.swift`).

Job `b88b35fa-9749-4cd4-93bd-748b20a05dbe` (nano_banana_3), an edit of `74d1e2b4-e887-482c-9811-46cfcfbd934d` on flat green, style reference `race-face-skeleton`. Cut: `scripts/bot_eye_asset.py`. The pupil is large and plain on purpose: a small one with a pale ring (`ed95703f-a96f-4d9c-bbe6-85fa77ecb602`) turns into a highlight at 16 pt. Not taken: a torn-out eyeball (`06de14d7-fc7a-4e07-9b8c-714602fcf806`) and a crowned one (`3dd678a3-43bc-49ee-9fe3-23ebabdc23c3`), both a blue ball when small.

**The living player's eye** (`icon-living-eye`; Art, the same day: "if it is a real player he must have an icon too"). Job `11a237a5-674f-4b20-bfdc-db5e5cee65d3`, an edit of the bot's eye: living skin, white, an orange iris, no blood. Cut: `python3 scripts/bot_eye_asset.py <master.png> living`. Not taken: the same with the grey lids (`680d980e-e50b-4771-9bd5-6f233288dea9`), closer to the bot's when small.

**Shut** (`icon-shut-eye`; Art: "the open and the shut eye can be used as online or not"). Job `d0cb9ab9-7a3f-4854-8958-b939308b73cf`, an edit of the open one, thick lashes. Cut with `shut`. Not taken: thin lashes (`d224f7cc-1bc8-4fbb-8de6-25792e20fca5`), a plain ball of skin when small.
