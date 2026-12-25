# The rogue in good gear — 2026-12-25

Measured on the dice engine: stat points 50/40/10, the best catalog gear of a rarity up to the hero's level in 12 slots, 40 bot rune draws a side, no talents, 1,000 duels a cell. Win % of a rogue against warrior / tank / mage:

| Level, gear | Before | After |
|---|---|---|
| 10, rare | 40 / 42 / 68 | the same |
| 10, epic | 8 / 6 / 20 | 18 / 14 / 36 |
| 30, rare | 51 / 44 / 70 | the same |
| 30, epic | 26 / 25 / 38 | 46 / 45 / 47 |
| 30, legendary | 15 / 14 / 34 | 36 / 35 / 62 |
| 40, epic | 31 / 29 / 39 | 49 / 47 / 47 |
| 40, legendary | 17 / 15 / 40 | 43 / 42 / 75 |
| 50, epic | 34 / 32 / 38 | 51 / 49 / 47 |
| 50, legendary | 33 / 31 / 50 | 45 / 44 / 67 |

A naked rogue and a rogue in rares were fine and did not move, so the class multiplier (AGI x1.5) stays.

## Two causes
1. **No weapon.** Between the L20 rare Feywisp Bow (26 points) and the L44 Eclipse Fangs (98) there was nothing with his name on it. A warrior gets an epic at 10 and 22 and legendaries at 15, 30 and 40. Added: Gutter Kisses (L10 epic), Widowmakers (L22 epic), Nightreapers (L30 legendary), The Quiet Pair (L40 legendary), with the stat total, price and drop weight of the warrior weapon of that level.
2. **Armor piercing that stopped working.** Poison ignores 30% of armor, but any strike has a ceiling: armor never absorbs more than 60%. Above about 215 armor both the rogue and the warrior sat on it. The rogue's own ceiling is now 54% (`combat.poison_max_resist_reduction`, dice fights only; the old auto-resolve is replayed on the phone from its own formula and is untouched).

The two lower rogue sets and the three tank sets were retuned with it (`BROOD_SETS.md`).

## Left as it is
- Epic gear at L10: the rogue still loses (18 / 14 / 36). The other epics of that level are strength pieces. Full epics at level 10 are rare.
- Legendary gear at L50: the mage is now the weak one (warrior wins 71%, tank 72%, rogue 67%). It lost to warrior and tank just as much before.

Production: migrations `20261225_rogue_weapons` and `20261225b_brood_stats`, no order between them, after the backend is live. New art is in the app bundle; older builds show Venom Fang's picture.
