# Class shields of the duel (2026-12-29)

Art: "different shield assets for different classes … and it has to be bigger". The guard die turns into
its owner's shield over the portrait; until now everyone had the blue heater `duel-shield`.

Style: the Prompt Template and the fixed light sentence of `ART_STYLE_GUIDE.md`; anchor: `duel-shield@3x`
("line weight, rendering and the finish of iron and enamel only"). Higgsfield `auto` (nano_banana_3), 2k,
first take each. The middle is a quiet field: the zone's emblem is set there in code.

| Asset | Subject | Key | Job | Width, share of the portrait |
|---|---|---|---|---|
| `duel-shield-warrior` | round oak war shield, spiked iron rim, blood-red enamel, claw scratches | `00FF00` | `b2d06b40` | 1.27 |
| `duel-shield-tank` | tower shield like a fortress gate: battlements, skull, chain, an arrow stub | `FF00FF` | `7542b386` | 1.02 (1.6 times as tall) |
| `duel-shield-mage` | ward of violet crystal in a ring of bone claws and silver | `00FF00` | `93e5458f` | 1.12 |
| `duel-shield-rogue` | crossed venomous daggers, small black buckler, torn shadow cloak | `FF00FF` | `9822f6bf` | 1.5 |

Cut: `python3 scripts/ingest_generated_sprite.py <raw> duel-shield-<class> --pt 142|188|160|172 --key <key> --margin 3`.
Measures in code: `GuardShieldArt` (`DiceStrikeFX.swift`). Pictures: `DUEL_PREVIEW=guards-one,guards-two`.

## Bare parts (2026-12-29)

Art: "in the defence show the real item he wears; if there is none, a bare leg, body or head by his race"; then
"the man's face has to be goofy, and there is the female sex too". 30 pictures in `BareParts`:
`bare-<race>[-female]-<head|chest|legs>`, one sheet of three per race and sex (gpt_image_2_6, 2k, line reference: the
warrior's emblem sheet `f01639d2`). Torsos are bound in linen; no blood, no cut ends. The model tends to paint
a dark halo instead of the key: such a sheet goes through one more edit, "change only the background".

| Sheet | Job used | Key |
|---|---|---|
| human | `0ad683a3` (the fool's face; torso and leg of `f47b9c59`) | `FF00FF` |
| orc | `660dfaf4` | `FF00FF` |
| skeleton | `edb67b51` | `FF00FF` |
| demon | `aed5f6d5` | `00FF00` |
| dogfolk | `a61ae1e3` | `FF00FF` |
| human, female | `801ca787` (background of `891ea8a2`) | `FF00FF` |
| orc, female | `6d1d74f4` (background of `717a65fc`) | `FF00FF` |
| skeleton, female | `3352ac4b` | `FF00FF` |
| demon, female | `8bf2dd44` | `00FF00` |
| dogfolk, female | `954354ba` | `FF00FF` |

Cut: `python3 scripts/dice_emblems.py <sheet> <key> bare-<race>[-female] head,chest,legs`.
