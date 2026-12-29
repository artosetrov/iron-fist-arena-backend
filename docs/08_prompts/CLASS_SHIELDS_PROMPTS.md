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
