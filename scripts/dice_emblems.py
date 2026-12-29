#!/usr/bin/env python3
"""Cuts a sheet of armour pieces into dice emblems (docs/06_game_systems/DICE_SKINS.md, Emblems).

usage: dice_emblems.py <sheet.png> <key hex> <class> <zone,zone…: the pieces, left to right>

Every emblem gets the same opaque area, 36% of its square canvas (a tall one stops at the
canvas side), and is written to DiceEmblems (@1x/@2x/@3x) and to the deeds page (webp, 256).
Needs numpy, scipy, Pillow.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

from ingest_generated_sprite import bleed, key_out, to_image

RESOURCES = Path(__file__).resolve().parent.parent / "Hexbound/Hexbound/Resources"
SIDE, SHARE = 384, 0.36

sheet, key, hero, zones = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4].split(",")
rgba = bleed(key_out(Image.open(sheet), tuple(int(key[i:i + 2], 16) for i in (0, 2, 4))))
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
    name = f"dice-emblem-{hero}-{zone}"
    folder = RESOURCES / f"Assets.xcassets/DiceEmblems/{name}.imageset"
    for factor, suffix in ((3, "@3x"), (2, "@2x"), (1, "")):
        canvas.resize((128 * factor,) * 2, Image.LANCZOS).save(folder / f"{name}{suffix}.png", optimize=True)
    canvas.resize((256, 256), Image.LANCZOS).save(RESOURCES / f"Deeds/a/{name}.webp", quality=86, method=6)
    print(name, image.size, f"{(np.asarray(canvas)[..., 3] > 128).mean():.0%}")
