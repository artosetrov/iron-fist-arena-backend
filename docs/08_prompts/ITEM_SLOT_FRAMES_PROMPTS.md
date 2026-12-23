# Item slot frames — prompts and pipeline (2026-12-18)

Painted item slots (Art, with a screenshot of Hero → Inventory: "кастом рамки для предметов в инвенторе и магазе, нужно разработать все
состояния для всех предметов … герой в центре должен быть в рамке, которая выбрана или куплена в магазине"; then: "учти что полоской там
ещё показывается прочность предмета и есть состояния его апгрейда").

Canvas (frames, every state on every rarity, the Hero screen, the frame try-on): https://claude.ai/artifact/DiQfTKSUgYUMN5DLGzB5xZ, row 3
Code: `Views/Inventory/ItemSlotFrame.swift` (the pieces), `Views/Inventory/ItemCardView.swift` (the slot), `Views/Components/HeroDollPortrait.swift`
(the hero in his frame) · assets: `Assets.xcassets/ItemSlots/` · exporter: `scripts/item_slot_assets.py` → `Theme/ItemSlotMetrics.swift`
· prompt texts and cutting: `scripts/ui-kit/prompts_items.py`, `item_cut.py`, `collect_item_masters.py`.

## What is painted

| Piece | Asset | Code adds |
|---|---|---|
| Frame, one per rarity + the empty socket | `slot-frame-<common\|uncommon\|rare\|epic\|legendary\|empty>` | the rarity light on the bed |
| Leather bed under the opening | `slot-bed` | — |
| Worn | `slot-tag-worn` (gold shield) | the letter E |
| Better / worse than worn, can't wear, broken | `slot-mark-<better\|worse\|locked\|broken>` | red veil and dim art when locked; grey art and `slot-crack` when broken |
| Upgrade | `slot-tab-level` (+1…+5, iron), `slot-tab-level-hot` (+6…+10, ember) | "+N"; a light runs over +10 |
| Stack, two-handed | `slot-tab-count` | "x10", "2H" |
| Price, offer label | `slot-shelf` | `CurrencyDisplay(.mini)`; red when the hero can't pay |
| Sale | `slot-tag-sale` | "−30%", the struck old price above the new one |
| Battle pass: taken / ready | `slot-seal-claimed`, `slot-corner-<tl\|tr\|bl\|br>` | — |
| Empty doll socket's plus | `slot-plus` | — |
| The hero's level | `hero-level-seal` (the duel sheet's blank gold seal) | the number |

Durability is code: a bar along the bottom of the opening (green above 60 %, orange 30–60 %, red below 30 % — `DarkFantasyTheme.durabilityColor`).
The frames follow the item-card frames' materials (`ITEM_CARD_FRAMES_PROMPTS.md`): oak and black iron, bronze and emerald, silver and
sapphire, dark gold with amethyst and horn tips, gold with amber, wings and a laurel. The enamel channel carries the rarity colour, so
rarity reads at 48 pt.

## Pipeline

1. Higgsfield `nano_banana_3`, 3:2, 4k, `thinking_level: high`, PNG, the ART_STYLE_GUIDE template verbatim (`prompts.tail()`), key `#FF00FF`.
   References: **Image 1** the approved iron ribbon (job `69dd6457-e75f-47c8-a42f-8a51b76c3dc9`), **Image 2** the approved A button sheet
   (`86ed312a-b4bd-44ea-8bc1-0fe6c7a3bea6`), **Image 3** the colour plates (`9bf0d35c-862d-4a4a-8747-f29b12141ca2`).
2. Never write the word "rune" in a prompt — the model paints real runes.
3. `scripts/ui-kit/item_cut.py`: key, then cut. **Purple does not survive a magenta key**, and these frames are hollow, so `rekey.py` (solid
   plates only) is not enough: `restore_violet()` treats as background only the empty areas that touch the sheet's edge or are as large
   as an opening, and puts the raw paint back deeper than 26 px inside every piece.
4. Frames are aligned by their OPENING, not their outline — horns and wings hang past the square. `item_meta.json` keeps each frame's
   opening and body (the square without the crest); measured: the band is 16.6 % of the side, the opening 66.8 %.
5. `collect_item_masters.py` → `masters_items/` + `item_slots.json`, then from the repo root
   `python3 scripts/item_slot_assets.py <working folder>/masters_items` (needs `pip install imagequant`): 25 imagesets, @1x/@2x/@3x,
   palette-quantised (about 0.8 MB), and `ItemSlotMetrics.swift` (never edit it by hand).

## Jobs

All three sheets passed on the first roll.

| Sheet | Job |
|---|---|
| Six frames (five rarities + the empty socket) | `daa5c21c-510c-44bc-826d-c95414bfaab1` |
| Tabs: worn tag, level tab, hot level tab, count tab, sale tag, price shelf, slot bed | `449f9615-d27b-48ce-93a6-6130c19b72e5` |
| Marks: better, worse, locked, broken, claimed seal, selection corners | `961ea2ff-2352-4d73-a0ef-9cd1a5d90158` |

## Not checked on a device

The slot and the hero's frame compiled in CI and their layout numbers were drawn out with the exported assets, but as of 2026-12-18
nobody has looked at them on a phone. Watch for: the art's size against the lip on small tiles (72 pt loot tiles), the two-line sale
shelf on a three-column shop tile, the level tab over the durability bar, a frame with a long foot (Gilded Laurel) under the class line.

## Place seals for the leaderboard podium (2026-12-19)

`ladder-seal-silver` (2nd) and `ladder-seal-bronze` (3rd), next to `hero-level-seal` (1st) in `ItemSlots/`. Made as edits of
`hero-level-seal` (upscaled onto magenta as the only reference) so the three share one outline: ART_STYLE_GUIDE template, subject
"the same round forged seal medallion as the reference image, keeping exactly its shape, rim, bevels, rivets and empty smooth centre,
re-coloured in polished silver" (cool steel grey and white silver, pale blue-grey accents) / "in worn bronze" (warm copper brown and
dark bronze, rust orange accents), "an empty plain centre with no number". Model `nano_banana_3`, 1:1, 1k.

| Seal | Job |
|---|---|
| silver | `89849103-a72d-4fec-af70-e3aeeff8b407` |
| bronze | `39008330-fe66-4290-86cc-de751dd8a9c8` |

Ingest: `python3 scripts/ingest_generated_sprite.py <raw.png> ladder-seal-<metal> --pt 46 --margin 3`, then moved into `ItemSlots/`.
The place number is code (`LadderPlaceSeal`): Oswald, `heroSealInk` / `ladderSealInkSilver` / `ladderSealInkBronze`.
