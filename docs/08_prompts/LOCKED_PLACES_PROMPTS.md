# Locked places — sealed buildings and dungeons, hanging signs (2026-12-21)

Art chose: buildings chained shut (variant A), dungeons behind a lowered
portcullis, and a hanging sign for every place's name, "keeping the projection
so they fit the map".

## How

Each sealed sprite is an **edit of the place's own sprite** (its @3x art on a
magenta square, 12% margin), so camera angle, projection, size and position in
the frame stay the same. The edit is keyed, cropped back to the original
sprite's rect and saved as `building-<id>-locked` (same point size as the
original, @1x/2x/3x). `SealedArt.name(for:)` picks it up; a place without one
falls back to the grey sprite and the padlock plate.

Model `nano_banana_3`, source sprite as `image_references`.

- **Building:** "Edit the reference image: keep this exact building with the same camera angle and three-quarter top-down projection, the same shape, proportions, colours and lighting, at the same position and size in the frame. Seal it shut: heavy black iron chains wrapped diagonally across its walls and over its door, a big rusted iron padlock hanging where the chains cross in front of the door, rough wooden planks nailed across its windows and door. Keep the flat solid magenta (#FF00FF) background. Same pen and ink style with bold black ink outlines, comic book lineart, fantasy RPG rulebook illustration. No glow, no fog, no particles, no text, letters or logos."
- **Dungeon:** same, with "Seal it: a heavy iron portcullis fully lowered across the entrance, thick black chains crossing over the portcullis and a big rusted iron padlock hanging at their centre", and "redrawn crisp at high resolution" (the open dungeon sprites are 128 px).
- **Sign (`hub-sign`, job `e1966cf1-1f44-45c1-80c6-dfd30002ead8`):** "A blank hanging signboard for a building label: a wide horizontal plank of dark weathered wood framed with riveted forged iron straps on its ends, hanging from two short black iron chains at its top corners, a small round iron boss with an empty socket on its left end, the face of the board empty and smooth. Front view." + the template. 56 pt tall, 3-slice with 23 pt caps (straps and chains), the name set in code. A locked board darkens, a padlock sits in the left boss, the requirement hangs under it on a `ForgedTag`.

Jobs: buildings `9cd373a8` (achievements), `28005978` (battlepass), `8ad155c9` (black-market), `bfb2e3cc` (dungeon rush), `47af03ca` (gold-mine), `f7aa514a` (guild-hall), `89e564f9` (ranks), `ad519b4b` (tavern); dungeons `d8efb8b0` (catacombs), `282c98f6` (volcanic-forge), `bd8c3d53` (fungal-grotto), `9378b788` (scorched-mines), `a76d150f` (frozen-abyss), `cb7e847b` (realm-of-light), `fb5fb40d` (shadow-depths), `aade98fc` (clockwork-citadel), `d2840637` (infernal-throne).

## Dungeon sprites redrawn in HD (2026-12-21)

The open dungeon sprites were 128 px at 1x only and read pixelated on the map
(Art). Each was redrawn from itself, same projection and framing: "Redraw the
reference image at high resolution: keep this exact dungeon entrance unchanged
— the same design, camera angle, three-quarter top-down projection, shape,
colours and lighting, at the same position and size in the frame — only render
it crisp and detailed with clean ink linework instead of pixels. Keep its
entrance open as it is." + the style tail. Now 200 pt @1x/2x/3x (600 px), as are
the sealed versions.

Jobs: catacombs `d6561061`, volcanic-forge `b3f245eb`, fungal-grotto `fb533648`, scorched-mines `2950c0cc`, frozen-abyss `272ce689`, realm-of-light `f0f9e022`, shadow-depths `20af8984`, clockwork-citadel `91375455`, infernal-throne `9bd18a0f`, training-camp `82a06c89`.
