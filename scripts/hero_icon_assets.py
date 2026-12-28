#!/usr/bin/env python3
"""
Cut the race faces and the class weapons (hero creation tiles, hero cards,
round studs, lists) into Assets.xcassets/HeroIcons.

Masters are the raw Higgsfield PNGs (transparent, 1024 x 1024) named
race-<origin>.png, class-<class>.png (enum raw values) and fights.png; job ids:
docs/08_prompts/HERO_ICONS_PROMPTS.md. Every icon is trimmed to its ink and
fitted into the same square, so a face and a sword weigh the same in a tile.

    pip install numpy pillow imagequant
    python3 scripts/hero_icon_assets.py <masters dir>
"""
import json, os, sys
import numpy as np
from PIL import Image
import imagequant

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
                   "Hexbound", "Hexbound", "Resources", "Assets.xcassets", "HeroIcons")
NAMES = {f"race-face-{o}": f"race-{o}" for o in "human orc skeleton demon dogfolk".split()}
NAMES |= {f"class-arms-{c}": f"class-{c}" for c in "warrior rogue mage tank".split()}
NAMES |= {"icon-fights": "fights"}     # the sign of a fight: it was the Warrior's crest

POINTS = 120        # the largest it is drawn is about 90 pt
MARGIN = 0.015      # of the square, each side
# Four weapons side by side must weigh the same (Art, 2026-12-28: the axe stood
# out, the shield was lost). A shield covers twice the square a dagger does.
FILL = {"class-arms-tank": 0.92}
LIGHT = {"class-arms-warrior": 1.2}


def cut(path, side, fill=1.0, light=1.0):
    image = np.asarray(Image.open(path).convert("RGBA")).astype(np.float32)
    image[image[..., 3] < 10] = 0                 # stray dust far from the drawing
    solid = np.argwhere(image[..., 3] > 40)
    (top, left), (bottom, right) = solid.min(0), solid.max(0) + 1
    if min(top, left) == 0 or bottom == image.shape[0] or right == image.shape[1]:
        sys.exit(f"{path}: the drawing is cut by the edge of the master")
    image[..., :3] = np.minimum(image[..., :3] * light, 255)
    image[..., :3] *= image[..., 3:] / 255        # no light fringe when it shrinks
    half = max(bottom - top, right - left) / 2 / (1 - 2 * MARGIN) / fill
    pad = int(half) + 2                           # room for the square past the master's edge
    image = np.pad(image, ((pad, pad), (pad, pad), (0, 0)))
    x, y = (left + right) / 2 + pad, (top + bottom) / 2 + pad
    box = (x - half, y - half, x + half, y + half)
    planes = [Image.fromarray(image[..., i]).resize((side, side), Image.LANCZOS, box=box) for i in range(4)]
    small = np.clip(np.dstack([np.asarray(p) for p in planes]), 0, 255)
    alpha = small[..., 3:]
    small[..., :3] = np.where(alpha > 0, small[..., :3] * 255 / np.maximum(alpha, 1), 0)
    return Image.fromarray(np.clip(small, 0, 255).round().astype(np.uint8), "RGBA")


def write(path, value):
    with open(path, "w") as file:
        json.dump(value, file, indent=2)
        file.write("\n")


def main(masters):
    info = {"author": "xcode", "version": 1}
    os.makedirs(OUT, exist_ok=True)
    write(os.path.join(OUT, "Contents.json"), {"info": info})
    for name, master in NAMES.items():
        folder = os.path.join(OUT, name + ".imageset")
        os.makedirs(folder, exist_ok=True)
        images = []
        for scale in (1, 2, 3):
            file = name + ("" if scale == 1 else f"@{scale}x") + ".png"
            art = cut(os.path.join(masters, master + ".png"), POINTS * scale,
                      FILL.get(name, 1.0), LIGHT.get(name, 1.0))
            art = imagequant.quantize_pil_image(art, dithering_level=0.8, max_colors=256, min_quality=70, max_quality=98)
            art.save(os.path.join(folder, file), optimize=True)
            images.append({"filename": file, "idiom": "universal", "scale": f"{scale}x"})
        write(os.path.join(folder, "Contents.json"), {
            "images": images, "info": info,
            "properties": {"template-rendering-intent": "original"},
        })
    print(f"{len(NAMES)} icons")


if __name__ == "__main__":
    main(sys.argv[1])
