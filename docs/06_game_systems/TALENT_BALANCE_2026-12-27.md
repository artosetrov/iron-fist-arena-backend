# Talents and class balance — 2026-12-27

> Later the same day: Sanctified, Retribution and a rogue's Ward, `WARRIOR_ROGUE_VS_BOSSES_2026-12-27.md`.

Without talents the four classes were close. With talents on they were not: nobody had measured the trees in real gear.

Method: `backend/tests/helpers/talent-sim.ts`. Real dice engine, stat points 50/40/10, the best catalog gear of a rarity up to the hero's level, weapon traits and slot effects, level − 1 skill points, only the runes the hero's own talents grant. Three builds a class (each path's keystone and ultimate first, the rest greedy), every build against every build of the other classes, computer play on both sides.

## Result
Mean win % of a class over the other three (before: 200 duels a pair; after: 1,000):

| Level, gear | warrior | tank | rogue | mage |
|---|---|---|---|---|
| 12, rare | 51 → 55 | 57 → 50 | 46 → 47 | 46 → 46 |
| 16, epic | 36 → 43 | 62 → 51 | 53 → 58 | 44 → 49 |
| 22, epic | 38 → 49 | 65 → 51 | 41 → 45 | 55 → 56 |
| 30, epic | 35 → 49 | 60 → 48 | 44 → 48 | 60 → 56 |
| 40, legendary | 41 → 53 | 79 → 50 | 42 → 53 | 40 → 46 |
| 50, legendary | 46 → 54 | 75 → 48 | 37 → 49 | 45 → 52 |
| **mean** | **41 → 51** | **66 → 50** | **44 → 50** | **48 → 51** |

Inside the mage, Arcanist won 21–33% against Cryomancer up to L22; now 44–51%.

## Causes and changes
1. **Tank: life steal and damage reduction multiplied each other.** 50% life steal behind a 35% cut. Life steal is less than half of what it was; the points above the reduction cap became Max HP.
2. **Six nodes gave cooldown reduction**, which dice fights do not have: Resonance, Chronomancy, Manaflow, Timewarp (the whole Arcanist crown), Shadows, Decapitate. They give damage or Max HP.
3. **Champion's Resolve gave armor**, wasted at high level where armor is already at its ceiling. Now Max HP.
4. Berserker, Assassin and the late rogue were raised; Frostbite and Glacial lowered.

Per rank for three-rank nodes:

| Node | Was | Now |
|---|---|---|
| `mage.found.resonance` | 2% cooldowns | 3% Max HP |
| `mage.arc.chronomancy` | 3% cooldowns | 5% damage |
| `mage.key.manaflow` | 10% cooldowns | 15% damage |
| `mage.ult.timewarp` | 10% cooldowns | 15% damage |
| `mage.key.frostbite` | 25% damage | 18% damage |
| `mage.cryo.glacial` | 10% damage reduction | 8% damage reduction |
| `warrior.exec.decapitate` | 5% cooldowns | 5% damage |
| `warrior.ult.champion` | 20% armor | 10% Max HP |
| `warrior.key.frenzy` | 7% damage | 15% damage |
| `rogue.found.shadows` | 2% cooldowns | 4% Max HP |
| `rogue.found.agility` | 1% dodge | 2% dodge |
| `rogue.asn.deep_cut` | 4% crit | 6% crit |
| `rogue.ult.vanish` | 15% damage | 25% damage |
| `rogue.key.shadowstrike` | 15% damage | 20% damage |
| `tank.ward.absolution` | 10% life steal | 4% life steal |
| `tank.jug.unbreakable` | 10% life steal | 5% life steal |
| `tank.ult.fortress` | 25% Max HP | 12% Max HP |
| `tank.ult.earthshatter` | 30% damage | 22% damage |
| `warrior.berserk.rage` | 4% damage | 5% damage |
| `warrior.berserk.momentum` | 3% crit | 4% crit |
| `rogue.asn.bleed` | 4% damage | 5% damage |
| `tank.key.unstoppable` | 15% damage reduction | 12% Max HP |
| `tank.jug.immovable` | 10% damage reduction | 8% damage reduction |
| `warrior.crus.fortitude` | 5% Max HP | 6% Max HP |
| `tank.key.aegis_wall` | 15% damage reduction | 12% damage reduction |

## Left as it is
- L16 epics: a warrior who rushes Berserker or Crusader wins 37–39%, the rogue is at 58%. Without talents the rogue already leads there: it is the gear.
- L40: Warden is ahead of the other two tank paths (62–65%).
- At 49 points the paths of a class end up as nearly the same tree: rank 1 costs 1 point and rank 3 costs 3 for the same gain.
- Dungeon bosses and beasts were not measured with the new values. A tank heals less there too.

Production: `20261227b_talent_balance`, **before** the deploy (the deploy opens a new tree cache). Guard: `backend/tests/lib/talent-balance.test.ts`.
