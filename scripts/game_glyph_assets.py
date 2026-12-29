#!/usr/bin/env python3
"""
Cut the painted glyphs that stand where the system's symbols stood
(`GameGlyph`, `Theme/GameIcon.swift`) into Assets.xcassets/GameGlyphs.

Masters are the raw Higgsfield sheets; prompts and job ids:
docs/08_prompts/GAME_GLYPHS_PROMPTS.md.

- marks.png: bone signs on black, 5 x 4. They become templates: the light of the
  bone is the alpha, so a sign takes the colour of its text and keeps its cracks.
  All of them keep one scale: a minus is not blown up to the size of a cross.
- things.png (4 x 4), hands.png (3 x 3), pigeon.png (one): pictures in their own colours.

    pip install numpy pillow imagequant
    python3 scripts/game_glyph_assets.py <masters dir>
"""
import json
import os
import sys

import imagequant
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
                   "Hexbound", "Hexbound", "Resources", "Assets.xcassets", "GameGlyphs")

MARKS = """cross plus minus check chevron-right
arrow-right refresh dots info exclaim
question search eye eye-shut star
star-empty flag swap clock lock""".split()
# Turned, not drawn again (degrees, counter-clockwise).
TURNED = {"chevron-left": ("chevron-right", 180), "chevron-up": ("chevron-right", 90), "chevron-down": ("chevron-right", -90),
          "arrow-left": ("arrow-right", 180), "arrow-up": ("arrow-right", 90), "arrow-down": ("arrow-right", -90),
          "arrow-out": ("arrow-right", 45)}
THINGS = """warning gear-broken door trash
stranger blood leaf paw
spider snake moon paint
purse-empty stool bowl-empty hourglass-broken""".split()
HANDS = "thumbs-up skull-laugh skull-shock bone-wave gauntlet-stop boot-kick bolt-broken whirlwind letter".split()

MARK_POINTS, THING_POINTS = 48, 72
MARGIN = 0.04
LIGHT = {"spider": 1.7, "stranger": 1.25}      # black on a dark screen


def cells(sheet, columns, rows):
    height, width = sheet.shape[:2]
    for row in range(rows):
        for column in range(columns):
            yield sheet[row * height // rows:(row + 1) * height // rows, column * width // columns:(column + 1) * width // columns]


def bounds(alpha, name):
    solid = np.argwhere(alpha > 40)
    (top, left), (bottom, right) = solid.min(0), solid.max(0) + 1
    if min(top, left) == 0 or bottom == alpha.shape[0] or right == alpha.shape[1]:
        sys.exit(f"{name}: the drawing runs over the edge of its cell")
    return top, left, bottom, right


def square(image, box, half):
    """`image` (premultiplied) cut to a square of 2 * half around the middle of `box`."""
    top, left, bottom, right = box
    pad = int(half) + 2
    image = np.pad(image, ((pad, pad), (pad, pad), (0, 0)))
    x, y = (left + right) / 2 + pad, (top + bottom) / 2 + pad
    return image, (x - half, y - half, x + half, y + half)


def shrink(image, box, side):
    planes = [Image.fromarray(image[..., i]).resize((side, side), Image.LANCZOS, box=box) for i in range(4)]
    small = np.clip(np.dstack([np.asarray(p) for p in planes]), 0, 255)
    alpha = small[..., 3:]
    small[..., :3] = np.where(alpha > 0, small[..., :3] * 255 / np.maximum(alpha, 1), 0)
    return Image.fromarray(np.clip(small, 0, 255).round().astype(np.uint8), "RGBA")


def write(path, value):
    with open(path, "w") as file:
        json.dump(value, file, indent=2)
        file.write("\n")


def imageset(name, points, draw, is_template):
    folder = os.path.join(OUT, name + ".imageset")
    os.makedirs(folder, exist_ok=True)
    images = []
    for scale in (1, 2, 3):
        file = name + ("" if scale == 1 else f"@{scale}x") + ".png"
        art = draw(points * scale)
        if not is_template:
            art = imagequant.quantize_pil_image(art, dithering_level=0.8, max_colors=256, min_quality=70, max_quality=98)
        art.save(os.path.join(folder, file), optimize=True)
        images.append({"filename": file, "idiom": "universal", "scale": f"{scale}x"})
    write(os.path.join(folder, "Contents.json"), {
        "images": images, "info": {"author": "xcode", "version": 1},
        "properties": {"template-rendering-intent": "template" if is_template else "original"},
    })


def main(masters):
    def load(name):
        return np.asarray(Image.open(os.path.join(masters, name)).convert("RGBA")).astype(np.float32)

    os.makedirs(OUT, exist_ok=True)
    write(os.path.join(OUT, "Contents.json"), {"info": {"author": "xcode", "version": 1}})

    signs = {}
    for name, cell in zip(MARKS, cells(load("marks.png"), 5, 4)):
        light = np.clip((cell[..., :3].mean(2) - 28) / (215 - 28), 0, 1) * 255
        sign = np.dstack([light] * 4)             # premultiplied white
        signs[name] = (sign, bounds(light, name))
    half = max(max(b[2] - b[0], b[3] - b[1]) for _, b in signs.values()) / 2 / (1 - 2 * MARGIN)
    for name, (source, turn) in {**{n: (n, 0) for n in MARKS}, **TURNED}.items():
        image, box = square(*signs[source], half)
        imageset("mark-" + name, MARK_POINTS,
                 lambda side: shrink(image, box, side).rotate(turn, Image.BICUBIC), True)

    pictures = list(zip(THINGS, cells(load("things.png"), 4, 4))) + list(zip(HANDS, cells(load("hands.png"), 3, 3)))
    pictures.append(("pigeon-dead", load("pigeon.png")))
    for name, cell in pictures:
        cell = cell.copy()
        cell[cell[..., 3] < 10] = 0               # stray dust far from the drawing
        found = bounds(cell[..., 3], name)
        cell[..., :3] = np.minimum(cell[..., :3] * LIGHT.get(name, 1), 255) * cell[..., 3:] / 255
        half = max(found[2] - found[0], found[3] - found[1]) / 2 / (1 - 2 * MARGIN)
        image, box = square(cell, found, half)
        imageset("icon-" + name, THING_POINTS, lambda side: shrink(image, box, side), False)
    print(len(MARKS) + len(TURNED), "marks,", len(pictures), "pictures")


if __name__ == "__main__":
    main(sys.argv[1])
