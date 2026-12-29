#!/usr/bin/env python3
"""Cuts a sheet of armour pieces into dice emblems (docs/06_game_systems/DICE_SKINS.md, Emblems),
or of a race's bare head, body and leg for the guard shield (docs/08_prompts/CLASS_SHIELDS_PROMPTS.md).

usage: dice_emblems.py <sheet.png> <key hex> <class> <zone,zone…: the pieces, left to right>
       dice_emblems.py <sheet.png> <key hex> bare-<race> head,chest,legs

Every emblem gets the same opaque area, 36% of its square canvas (a tall one stops at the
canvas side), and is written to DiceEmblems (@1x/@2x/@3x) and to the deeds page (webp, 256).
Needs numpy, scipy, Pillow.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

from ingest_generated_sprite import bleed, key_out, to_image

RESOURCES = Path(__file__).resolve().parent.parent / "Hexbound/Hexbound/Resources"
SIDE, SHARE = 384, 0.36

sheet, key, hero, zones = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4].split(",")
ground = tuple(int(key[i:i + 2], 16) for i in (0, 2, 4))
raw = Image.open(sheet).convert("RGB")
# The model likes to paint a dark halo instead of the flat key: have the background redrawn.
corners = [raw.getpixel((x, y)) for x in (5, raw.width - 6) for y in (5, raw.height - 6)]
if any(max(abs(a - b) for a, b in zip(corner, ground)) > 60 for corner in corners):
    sys.exit(f"{sheet}: the background is not the flat key #{key}: {corners}")
rgba = bleed(key_out(raw, ground))
labels, count = ndimage.label(ndimage.binary_dilation(rgba[..., 3] > 0.3, iterations=6))
sizes = ndimage.sum(np.ones_like(labels), labels, range(1, count + 1))
kept = [i + 1 for i in np.argsort(sizes)[::-1][:len(zones)]]
kept.sort(key=lambda i: ndimage.find_objects(labels)[i - 1][1].start)
for label, zone in zip(kept, zones):
    piece = rgba.copy()
    piece[..., 3] = np.where(labels == label, piece[..., 3], 0)
    ys, xs = np.where(piece[..., 3] > 0.02)
    image = to_image(piece[ys.min():ys.max() + 1, xs.min():xs.max() + 1])
    area = (np.asarray(image)[..., 3] > 128).sum()
    scale = min((SHARE * SIDE * SIDE / area) ** 0.5, (SIDE - 4) / max(image.size))
    image = image.resize((round(image.width * scale), round(image.height * scale)), Image.LANCZOS)
    canvas = Image.new("RGBA", (SIDE, SIDE))
    canvas.paste(image, ((SIDE - image.width) // 2, (SIDE - image.height) // 2))
    bare = hero.startswith("bare-")
    name = f"{hero}-{zone}" if bare else f"dice-emblem-{hero}-{zone}"
    folder = RESOURCES / f"Assets.xcassets/{'BareParts' if bare else 'DiceEmblems'}/{name}.imageset"
    folder.mkdir(parents=True, exist_ok=True)
    (folder / "Contents.json").write_text(json.dumps({
        "images": [{"filename": f"{name}{suffix}.png", "idiom": "universal", "scale": f"{factor}x"}
                   for factor, suffix in ((1, ""), (2, "@2x"), (3, "@3x"))],
        "info": {"author": "xcode", "version": 1},
    }, indent=2) + "\n")
    for factor, suffix in ((3, "@3x"), (2, "@2x"), (1, "")):
        canvas.resize((128 * factor,) * 2, Image.LANCZOS).save(folder / f"{name}{suffix}.png", optimize=True)
    if not bare:
        canvas.resize((256, 256), Image.LANCZOS).save(RESOURCES / f"Deeds/a/{name}.webp", quality=86, method=6)
    print(name, image.size, f"{(np.asarray(canvas)[..., 3] > 128).mean():.0%}")
