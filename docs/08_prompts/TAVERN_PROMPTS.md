# The living tavern: pictures and how they were made

The tavern of the prototype "Таверна" v3 (Art, 2026-12-27), in the game since PR #356. Every picture is a Higgsfield `nano_banana_3` inpaint of an approved painting. The style bible and the fixed light sentence of `ART_STYLE_GUIDE.md` rode on every call. Masters → `python3 scripts/tavern_assets.py <dir>` writes `Assets.xcassets/Tavern` and `Views/Minigames/TavernArt.swift`.

## The hall (4672 × 3504)
- Base A: `7a3b5ae6-650c-4374-aa26-b498b7ce42b0`.
- Osric's leg: `7bba901b`, set in at (3420, 2420), frame 800.
- The candle on the bar: `e0cc21a3`.
- The Thief and the Rat: `32f12332`, frame (520, 1900), 900 × 2.
- Mort, his box and the helm: `0d42bcb2`, frame (0, 2000), 1000 × 2.
- The portrait and the tapestry: `354f5e7d`, frame (0, 100), 1100 × 2.
- The chalk hand: `07b4b910`, frame (1300, 330), 820 × 2.
- Blinks:
  - Gretta `401b5f53`
  - Thorgul `cf5d3485`
  - Osric `18d9f9b3`
  - the Thief `4ceb5e41`
  - Mort `c85b8171`
- Clean plates under the pieces that move:
  - Grotmund's arm `5b2d0f90`
  - Osric's mug `af81c1f9`

## The rented rooms (1530 × 2720)
- Rooms:
  - the garret `c811874b` (on `9d34c1d7`)
  - the room `cc8ef9aa`
  - the large room `8adc35a2`
  - the upper chambers `40d2d750`
- **The mannequin stands in the back corner by the wall** (Art, 2026-12-27: "у стены в углу, не посередине комнаты"). First each room was painted with no mannequin: the clean plates, mask = the old mannequin's silhouette.
  - room 1 `5be2318a`
  - room 2 `e97d39ae`
  - room 3 `40e77ca6`
  - room 4 `3edc4825`; the weapon rack went with it
- Then the mannequin was painted into the corner once per armour set. The reference was each set on the mannequin, cut from the old first room.
  - Room 1 (by the stool with the candle): sand `4c24d6b9` (the first try `65a3e3d7` came out headless), city `db196d93`, rot `22c5d67b`, frost `4cbd0e98`, eclipse `2c4f03fa`.
  - Room 2 (right of the weapons on the left wall): `e674ec04`, `cd24fc15`, `246fa34f`, `9bc53bb1`, `15e34e48`.
  - Room 3 (between the shield and the bench): `9ba8ab9b`, `728e0551`, `e8f6f8bd`, `ded15c7a`, `85616b53`.
  - Room 4 (right of the fireplace): `c7780ff2`, `ed4100bb`, `2807cfac`, `2f11b6c3`, `78856a6d`.
- In the app a room is its clean plate with the set's mannequin laid on as a patch (`tavern-mannequin-<tier>-<set>`), so 4 rooms cost 4 full pictures, not 20.

Prompt of the corner mannequin, after the bible's subject line: *"Edit only the white area of the mask. Paint one wooden tailor's mannequin on a three-legged wooden stand standing in the back left corner of the room, right against the grey stone back wall, … its stand's feet on the floorboards at the foot of the wall; it stands further back than the bed, so it is smaller. It wears exactly the armour of the mannequin in the second reference image: … Keep … exactly as they are."*

## The trophy wall (1752 × 2336)
- Empty board: `3c87441d`.
- Full board: `d611a9a2`.
- Each keeper slain uncovers his plaque of the full board (`tavern-trophy-1…11`).

## Light
None of it is painted. A cool dark is multiplied over the painting with the warm sources screened into it, and there are small glows at the flames (`TavernLightLayer`; the hall's and each room's sources in `TavernScene` / `TavernRoom`). The left corner of the hall (stairs, portrait, tapestry, chalk hand) has fill light with no painted source; a wall lamp there is still to be drawn.
