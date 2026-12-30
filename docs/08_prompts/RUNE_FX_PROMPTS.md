# Rune spirits: what a rune looks like when it strikes or protects (2026-12-30)

Art: "there has to be an effect when a rune strikes or when a rune protects; look at what effects they have and make the assets". Until then a rune that fired was two words over a portrait.

**The language.** Each of the 36 runes has one spirit, `Assets.xcassets/RuneFX/rune-fx-<slug>`: the thing its name and its rule call up, one big object that reads at the size of a thumb. Colour and matter are its stone's (`RUNE_STONES_PROMPTS.md`). A blow a rune sets off opens in the rune's power, so four elements joined blood, fire, ice, poison and lightning: `fx-<shadow|arcane|stone|life>-{burst,great,bit-1…6,mark}` in `Assets.xcassets/FX`. Light, trail, shiver and shards are code: `Hexbound/Hexbound/Views/Combat/Dice/RuneSpiritFX.swift`.

- Model: Higgsfield `auto` (`nano_banana_3`), 4K, `thinking_level: high`, nine effects a sheet, 3 by 3. Magenta key; green where the power is violet or the thing has rings to see through.
- Image 1 = the class's sheet of stones (colour and matter only), Image 2 = the fire sheet `926cc95b…` of `NOTIFICATIONS_FX_ASSETS.md` (ink line, clear shapes); for the elements it is also the layout.
- No cross and no crown of thorns: both read as church signs. The first bramble closed into a crown and was drawn again.

| Sheet | Job | Key | In the app |
|---|---|---|---|
| Warrior | `1de69c78-a859-4e8a-8798-8b7de5311260` | FF00FF | wrath, blade, endurance, frenzy, bulwark, headsman, beast, oath (its mail kept magenta between the rings) |
| Assassin | `efd3ca6e-6213-4abb-b2e8-f71264b987c0` | FF00FF | dagger, bloodletting, evasion, smoke, shadowstrike, riposte, venom, vanish, reaper |
| Warlock | `7b353f19-8db2-49e1-9eaf-d552c3c70288` | 00FF00 | mana, mirror, flame, frost, meteor, time |
| Guardian | `2ebf7d7d-9dba-4195-b3ca-8e0abb20c3cc` | FF00FF | ram, stone, fortify, challenge, wall, unbreakable, bastion, earthshatter |
| Spark, Barrier | `aac03667-0e0f-4abc-98d0-2d1bcd65755a` | 00FF00 | drawn again: a flat cut top, a hole in the shell |
| Flow | `90c40a5b-ee1a-4dc8-ac13-5bd83512ec87` | 00FF00 | drawn again: the tentacle had a cut end, it is a whirlpool now |
| Mail | `b6771091-698b-49f4-873f-92d52398e1d5` | 00FF00 | drawn again, denser |
| Thorns | `c8291ac8-f098-4ef2-902b-d82c46ee6f4b` | FF00FF | drawn again |
| Shadow | `04bbe4e4-2842-41b2-b005-f738ea6cf13b` | 00FF00 | `fx-shadow-*` |
| Arcane | `149fe6b9-8c75-4dbe-a119-29038b3e068f` | 00FF00 | `fx-arcane-*` |
| Stone | `bb84938a-d6c4-47ee-a816-93f13535c596` | FF00FF | `fx-stone-*` |
| Life | `0dbaf9a4-425f-49fb-b920-98c3bc0ade7a` | FF00FF | `fx-life-*` |

Cut: `python3 scripts/rune_fx_assets.py <folder>` (names and order of the sheets are in the script; `… <folder> venom fx-stone` cuts only those). Pale lilac on magenta skips the haze step (`LILAC`), or it turns grey.

## The spirits

| Class | Strike | Protect | As the dice land |
|---|---|---|---|
| Warrior | Wrath: a screaming coal skull in flames. Blade: a giant's broken sword. Frenzy: two butcher's cleavers. Headsman: an axe with a skull. Beast: a wolf-boar's maw | Mail: a curtain of chain mail on nails. Endurance: a green heart in roots. Bulwark: three shields and spears. Oath: a golden fist with a sword | |
| Assassin | Dagger: a stiletto through splinters of a shield. Bloodletting: three leeches. Shadowstrike: a black arm with a crescent blade. Venom: a viper. Reaper: a bone scythe | Evasion: an empty whirling cloak. Smoke: a skull of smoke. Riposte: a gloved hand with a rapier. Vanish: an empty hood with one eye | |
| Warlock | Spark: a bolt. Flame: a burning hand. Meteor: a screaming rock | Barrier: a violet shell in bone claws. Mirror: a cracked mirror with an eye. Frost: ice and a dead man's hand | Mana: a leering moon that bites a star. Flow: a whirlpool with a maw. Time: a horned hourglass with a skull in the sand |
| Guardian | Ram: a bronze ram's head. Challenge: a toothed war horn. Earthshatter: a stone hammer, cracked with lightning | Stone: a sullen troll of a boulder. Thorns: brambles over a skull. Fortify: an anvil in living roots. Wall: a castle wall. Unbreakable: a gauntlet that crushes a sword. Bastion: a horned tower with a toothed gate | |

## The prompt

The frame is the same for all four sheets; the nine cells of the warrior's stand here as the example, the others in their jobs.

```
Pen and ink illustration, a sheet of nine separate battle effects of a grimdark fantasy dice RPG in a strict 3 by 3 grid with wide empty gutters. Each one is the spirit that breaks out of a magic rune stone when the stone strikes or protects: ONE big simple object with a strong silhouette, centred in its own cell, filling about 80 percent of the cell, never touching its neighbours. Image 1 is the approved sheet of the nine stones in the same order: take from it ONLY the colour and the matter of the stone in the same cell and the weight of the ink line; do NOT draw the stones, their metal mounts or the flat white symbols. Image 2 is an approved effect sheet of the same game: match its inked outlines, its big clear shapes and its pale hot inner colour. Row 1: (1) fire-opal orange and black coal: a screaming skull of cracked coal seen straight from the front, its jaw torn wide open, thick orange flames growing from its crown like hair, pale hot fire in the eye sockets and in the cracks. (2) ruby red: the broken-off blade of a giant's sword standing upright, point up, huge, wide and badly notched, its short tang wrapped in a dirty rag, no crossguard, a pale hot edge, heavy drops of blood running down it. (3) amber and old bronze: a heavy ragged sheet of chain mail hanging like a curtain from two bent iron nails, thick big interlocked rings, a torn lower edge with broken rings. Row 2: (4) emerald green: a big wet living heart with cut vessels, stitched up with coarse black thread and gripped by knotty thorny roots. (5) ruby red: a butcher's cleaver standing upright, its broad chipped blade at the top with the cutting edge facing RIGHT, a short yellow bone handle at the bottom, blood dripping from the edge. (6) amber and bronze: three battered shields locked edge over edge into one wall, the middle one in front, five spear points sticking up behind them, plain faces with dents and deep cuts. Row 3: (7) ruby red: an executioner's axe standing upright, an enormous crescent blade at the top with the cutting edge facing RIGHT, a long black haft wrapped in leather, a small skull at the socket, drops of blood. (8) ruby red and black: the head of a rabid beast, half wolf and half boar, seen straight from the front, jaws torn wide open towards the viewer, long crooked yellow fangs, a wet dark red tongue, matted blood-red fur, small mad pale eyes. (9) gold amber and black iron: a golden armoured fist raised upright, gripping a broad sword whose blade points straight up, a broken chain and a torn ribbon with a wax seal hanging from the wrist, a few drops of blood on the gauntlet. Foul, cruel and a little ridiculous, nothing clean, nothing pretty. Big quiet shapes with detail only at the focal point, every object readable at the size of a thumb. Bold black ink outlines on every element, lit by one key light from the upper left, warm bone-coloured key, cool slate-grey shadows, no cast shadow on the ground, isolated on a flat magenta background, centred with margin, comic book lineart style, crisp sharp black outlines, fantasy RPG rulebook illustration, not a painting, not concept art, not a 3D render, no blur, no glow, no fog, no text, letters or logos, no particles. The ENTIRE background is one flat, uniform, solid magenta (#FF00FF), edge to edge, no pattern, no stripes, no frame, no border, no grid lines.
```

What flies must stand upright with its point or blade up: code turns it to the target.

## A new rune

1. Its stone, its power in `DiceRuneSign`.
2. Its spirit here, cut into `rune-fx-<slug>` (add it to the script's sheets).
3. Its line in `RuneSpirit` (`RuneSpiritFX.swift`): how it moves, how big, what is heard. Without it the rune says its name in words, as sets and traits do.
4. Its blow in `DuelPreviewView.runeBlows`, and look at it: `duel-pictures.yml`, scenes `spirits-one,spirits-two`.

CI holds 1 to 3 together: `python3 scripts/howto_runes.py --check`.
