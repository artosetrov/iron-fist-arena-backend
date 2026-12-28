# Rune stones: 36 gems (2026-12-28)

Art, on the lit faces: "now the rune gets lost, very dark, let's make the runes themselves cooler". These replace the stones of `DICE_RUNES_PROMPTS.md` §3; asset names are the same, `rune-<class>-<slug>`.

**The language.** Material = power (`DiceRunePower.swift`): ember coal and fire opal, blood ruby, acid green, moonstone (shadow), amethyst (arcane), ice, amber and topaz (stone), emerald with roots (life), electric blue (storm). Mount = rank: lesser is a raw crystal with no metal, path a cut gem in forged bronze, great a gem in black iron and gold with horns, claws and a small skull. The sigil is pale; on moonstone and ice it is dark. No cross on a shield: it reads as a religious sign.

- Model: Higgsfield `nano_banana_3`, 4K, 1:1, nine stones a sheet, 3 by 3. Magenta key, green for the warlock.
- Two steps: the sheet, then an edit that makes the sigils larger and thicker.

| Sheet | First | Final (shipped) |
|---|---|---|
| Warrior (anchor) | `f83f89a9-2411-474d-a74a-dbdf36d8c30e` | `174ef20f-574e-40fc-b808-0e101926d148` |
| Assassin | `b34be03a-d311-49c2-bb28-0c80a3c3e0e8` | `149b8230-b8f3-493f-8635-49b50ad74c73` |
| Warlock | `ce12df06-53ba-4a5c-8ede-26c603c8f28e` | `0f3b1f0c-7c42-49ce-9f2d-5788aae473d8` |
| Guardian | `d8cf69ca-54dc-47c7-9b8c-2cf4091e4c23` | `d967e276-474f-416f-bd99-961fac4489c8` |

Cut: `python3 scripts/rune_stones_assets.py <folder>` (order of the stones is in the script). The full prompts stand in the jobs; the frame shared by all four:

```
Pen and ink illustration, a NEW sheet of nine separate magic rune stones for the <class> of a grimdark fantasy RPG, in exactly the style, line weight, light, size and strict 3 by 3 layout of the attached approved sheet (it is the style reference: do not copy its sigils). Bright, saturated, precious and dangerous stones that read at the size of a fingernail: strong simple silhouette, one HUGE bold sigil on each, thick strokes, filled with pale hot almost white ink, covering most of the stone. <nine stones: material, mount, sigil> Sigils are simple pictures, not letters. Isolated on one flat uniform solid magenta (#FF00FF) background edge to edge, no labels, no text, crisp sharp black outlines, fantasy RPG rulebook illustration, not a painting, not a 3D render, no blur, no glow around the stones, no fog, no ground lines, no particles.
```
