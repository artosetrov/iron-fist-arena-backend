# The beaten rival's coffin (2026-12-28)

Art on the bounty notice with the crossed-out rival on the arena victory card: "a tombstone there, or a coffin with him in it; the coffin closes, gets nailed shut and a cross appears, an Orthodox one". Canvas: "Hexbound: карта победы на арене", board "Гроб вместо листа". Code: `Views/Components/RivalCoffin.swift`; the card: `docs/07_ui_ux/REWARD_CARDS.md`, *The spoils card*.

| Asset (`Assets.xcassets/RewardArt/`) | What | Size |
|---|---|---|
| `reward-coffin-box` | the open coffin, whole | 164 × 265 pt |
| `reward-coffin-rim` | the same picture, the hollow cut out: it lies over the rival | 164 × 265 pt |
| `reward-coffin-lid` | the lid, in the coffin's own frame | 164 × 265 pt |
| `reward-coffin-shroud` | the shroud from the chest down; hides where the portrait is cut | 108 × 275 pt |
| `reward-coffin-cross` | the eight-pointed Orthodox cross | 92 × 168 pt |
| `reward-coffin-nail` | a nail's head, straight on | 14 × 14 pt |
| `reward-coffin-board` | the blank grave board | 190 × 61 pt |

From the game already: the hammer `fx-forge-hammer`, `fx-dust-1…3`, `fx-sparks`, every sound. Nothing painted is text: the name and the line are set in code.

## The sheets

Higgsfield `nano_banana_3`, `4k`, `thinking_level: high`, key green `#00FF00`.

| Sheet | Job | Aspect | Anchors | Used from it |
|---|---|---|---|---|
| iron | `fa20323d-3ef3-4484-85bc-b890d5c015e3` | 3:2 | the spoils sheet `17e29cba-254e-4542-a0c5-9ece799f2f0a` | cross, nail, board |
| shroud | `a2e45596-4209-43bf-9cb1-952ba3f28454` | 3:2 | iron | shroud |
| box | `2f0077b5-090e-4065-83c2-ad7008c6d946` | 4:3 | a layout picture, then iron | coffin, lid |

- The first coffin (iron) was too narrow: a face in it was the size of a nail. Asked in words for a wider one, the model copied the narrow one (shroud). What worked: the cut coffin and lid stretched to 0.62 wide by hand and sent as Image 1, "the LAYOUT … mechanically stretched wider, so its lines are smeared. Redraw both objects cleanly in exactly the same positions".
- Not used: `12a0d2af-88e2-4c8a-9b57-a570cc5b5f07`, the other variant of iron.
- **The cross.** Three bars, the low one slanted, its end on the viewer's left higher. The model had it right both times. Never mirror this sprite. As painted (dark iron) it drowned in the planks at 75 pt; the script lifts the iron to pale steel and the brass edge to gold (`polished`).

## Prompts

The house template (`ART_STYLE_GUIDE.md`) with its light sentence closes each of them; what is particular:

- **iron**: "… every object seen perfectly flat and straight on from the front, no perspective, no tilt … one OPEN crude wooden coffin standing upright, without its lid … thick rough-sawn dark weathered planks … torn, stained, dirty bone-coloured burial cloth pinned along the rim, the middle of the hollow plain and dark and completely EMPTY … the LID of that same coffin … no nails in it, no cross on it … one eight-pointed Russian Orthodox cross, straight on and perfectly upright, hand-forged from blackened iron with worn tarnished brass edging and small rivets, exactly one vertical post and exactly three crossbars: a short horizontal bar near the top, a long horizontal main bar a little below it, and near the foot one short SLANTED bar whose LEFT end is higher and whose RIGHT end is lower; no figure on it, no letters, no circle, no halo, no other bars … one short wide weathered pale grey-brown grave board … one square hammered black iron nail head seen straight from the front."
- **shroud**: "… a dead body's lower half wrapped tight in a dirty bone-coloured burial shroud, seen straight from the front, a mummy-like bundle from the chest down to the feet and NOTHING above the chest: the top edge of the bundle is a wide loose folded-over hem of the cloth, slightly curved like a blanket pulled up to the armpits … tied round with three turns of coarse brown rope … no head, no neck, no face, no hands, no skin visible."
- **box**: "Image 1 is the LAYOUT … do NOT make them narrower. Image 2 is the STYLE ANCHOR … six rough-sawn dark weathered vertical planks of natural width, two plain cross battens, one iron hinge strap low on the left edge, dried blood smears near the right edge."

## Cutting

```bash
python3 scripts/arena_coffin_assets.py <box.png> <shroud.png> <iron.png>
```

Key residue on these sheets: 0 px on every piece. The hollow is found by a watershed that starts from a rough line (`HOLLOW`, read off the box sheet): a new box sheet needs a new line. A new coffin also means new numbers in `RivalCoffinLayout` (where the nails go, what lies inside).
