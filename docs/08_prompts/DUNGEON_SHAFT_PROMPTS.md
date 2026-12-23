# Dungeon shaft — the way down (2026-12-23)

Art for `DungeonShaftView`: every dungeon as a level of one cross-section of the underworld. Canvas:
https://claude.ai/artifact/KM6WKTwBgMzkEtAWPDzhwF. Approved by Art 2026-12-23.

Model `nano_banana_3` (Higgsfield), 4:5, 2k (1817 × 2272). Shipped as JPEG imagesets in `Assets.xcassets/DungeonShaft`,
500 × 625 / 1000 × 1250 / 1500 × 1875, quality 80. Full prompts are stored with their jobs.

| Asset | Job |
|---|---|
| `shaft-training-camp` | `58f26776-41b5-43a9-b008-0905fee674ea` |
| `shaft-desecrated-catacombs` | `d506df4b-bbd0-42b5-ac1f-2e7529aeab24` |
| `shaft-volcanic-forge` | `5d6c2718-0a78-4231-bf5d-89a16ffb2dbe` |
| `shaft-fungal-grotto` | `cd0290bb-f15d-447a-8969-396aa7325a6c` |
| `shaft-scorched-mines` | `322df4e3-c705-4d53-a4a5-1cf25546c0e2` |
| `shaft-frozen-abyss` | `90a9a543-3bb6-4eca-8843-68ddb1a61694` |
| `shaft-realm-of-light` | `92624537-77fb-4551-9fb8-fe0ef2448f99` |
| `shaft-shadow-realm` | `d8d3b06b-af82-4fe5-86ab-adb5a40c7ef9` |
| `shaft-clockwork-citadel` | `8576ce74-1f59-4f26-aa45-0e4409d7db25` |
| `shaft-abyssal-depths` | `561204e0-4899-4ab8-8518-183ddaa958e2` |
| `shaft-infernal-throne` | `e9fa94d1-e429-4794-b3a3-4aee9ff4cbd9` |
| `shaft-dragon-lair` (edit of `452629d9-194b-49db-be5d-e01d3dad18a3`: cube dice, no numerals) | `b2c18020-1b0c-41d3-888e-d0395a76d170` |
| `shaft-cage` (lift, magenta key) | `72802518-ba09-4799-971a-e90d3cf84a4d` |
| `shaft-chain` (one repeat of a straight chain, magenta key) | `4c337c67-9039-4aa7-89ef-6c9554bd3ac2` |

## A new level

Reference: the Catacombs scene `d506df4b-bbd0-42b5-ac1f-2e7529aeab24`, the anchor for the cavern's size, camera and rock.

> Match the reference image exactly in layout, camera, cavern size, black rock surround and drawing style: a vertical cutaway cross-section deep underground, one huge cavern hollowed out of nearly black rock, seen straight from the side. Replace the place completely, copy none of its props or colours. New place: <the gate, what stands on both sides, a wide empty flat ledge at the bottom>. The black rock around the cavern shows <what is buried there>. Muted <colours> with <accent> accents. Pen and ink illustration, bold black ink outlines, comic book lineart style, crisp, fantasy RPG rulebook illustration, not a painting, not a 3D render, no blur, no glow, no fog, no text, no logos, no people, no border

Then add its entry to `DungeonShaftScene.all`: the light colour, where the fires are, and `sealY` / `floorY` if the
gate or the ledge sits elsewhere.
