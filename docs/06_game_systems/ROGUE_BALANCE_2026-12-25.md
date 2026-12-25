# The rogue and the mage in good gear — 2026-12-25

> Later the same day weapon traits came in and the magic ceiling moved to 52%: current numbers in `WEAPON_TRAITS.md`.

Measured on the dice engine: stat points 50/40/10, the best catalog gear of a rarity up to the hero's level in 12 slots (a two-handed weapon takes the relic slot), 40 bot rune draws a side, no talents, 800 duels a cell.

## Result
Win % of the row's pair, first against second:

| Level, gear | warrior–mage | tank–mage | warrior–rogue | tank–rogue | mage–rogue | warrior–tank |
|---|---|---|---|---|---|---|
| 10, rare | 61 | 65 | 61 | 59 | 40 | 52 |
| 10, epic | 50 | 50 | 66 | 71 | 61 | 51 |
| 16, rare | 58 | 57 | 59 | 58 | 41 | 52 |
| 16, epic | 47 | 41 | 41 | 38 | 36 | 56 |
| 22, rare | 53 | 46 | 54 | 52 | 36 | 53 |
| 22, epic | 55 | 46 | 54 | 45 | 39 | 60 |
| 30, epic | 49 | 48 | 52 | 51 | 41 | 52 |
| 30, legendary | 46 | 45 | 57 | 54 | 44 | 51 |
| 40, epic | 45 | 46 | 51 | 50 | 44 | 53 |
| 40, legendary | 53 | 51 | 51 | 51 | 48 | 50 |
| 50, epic | 44 | 45 | 49 | 48 | 43 | 51 |
| 50, legendary | 45 | 45 | 53 | 52 | 57 | 49 |

Mage before (rogue weapons in, nothing else): L40 legendary lost to warrior 72 / tank 70 / rogue 85, L50 legendary 72 / 72 / 66, L10 rare 70 / 74 / 69, L22 rare 68 / 63 / 76. Rogue before any change lost 92 / 94 / 80 at L10 epic and 85 / 86 / 66 at L30 legendary.

Class multipliers are untouched: with no gear the classes are close.

## Causes and changes
1. **The rogue had no weapon** between the L20 rare Feywisp Bow and the L44 Eclipse Fangs. Added: Gutter Kisses (L10 epic), Widowmakers (L22 epic), Nightreapers (L30 legendary), The Quiet Pair (L40 legendary).
2. **Low-level armour was made for strength.** Added for a rogue: Cutpurse Gloves, Rooftop Leggings (L10 epics). For a mage, INT with health: Inkstained Gloves (L7 rare), Battle Mage's Robe (L20 rare), Hedge Wizard's Robe (L10 epic), Cinderhand Gloves (L14 epic). Armour is open to every class, as in the whole catalog.
3. **The mage had no weapon between L22 and L35.** Added: Captive Comet (L30 legendary), one-handed, so the relic slot stays free.
4. **Resist ate the class strike.** A strike never loses more than 60% to armor or magic resist. The rogue's own ceiling is 52% (`combat.poison_max_resist_reduction`): both he and the warrior used to sit on the common one, so piercing 30% of armor gave nothing. The mage's is 48% (`combat.magic_max_resist_reduction`): universal legendaries carry so much WIS that a warrior's magic resist goes from 41 to 177, and a mage hit weaker in legendaries than in epics. It bites from about 92 magic resist. Dice fights only: the old auto-resolve is replayed on the phone from its own formula and is untouched.

Every new item has the stat total, price and drop weight of a piece already at that level. The tank sets, the two lower rogue sets and the lowest mage set were retuned with it (`BROOD_SETS.md`).

## Left as it is
- A rogue in full epics at L10-14 still loses about two of three to warrior and tank (was nine of ten).
- A rogue beats a mage more often than not up to L30.

Production: `20261225_rogue_weapons`, `20261225b_brood_stats`, `20261225c_mage_rogue_gear`, in any order, after the backend is live. New art is in the app bundle; older builds show an older item's picture.
