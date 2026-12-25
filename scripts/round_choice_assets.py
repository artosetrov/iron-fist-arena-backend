#!/usr/bin/env python3
"""
Pack the round's choice window (`DiceChoiceModal`) into Assets.xcassets/RoundChoice.

    pip install numpy pillow imagequant
    python3 scripts/round_choice_assets.py <cut pieces dir>

The pieces are transparent PNGs already keyed and trimmed; how each was made, and
its Higgsfield job, is in docs/08_prompts/ROUND_CHOICE_PROMPTS.md:

  fighters/<origin>-<class>.png   the RIGHT half of a standing figure, 168 x 570
  stroke-red, stroke-blue, chalk, blot, swords, shield, shield-broken
  goblin-body, goblin-snort, goblin-legs   three layers on one canvas

All halves share one belt, neck and hem line, so any two make one figure; the left
one is the same picture mirrored in code.
"""
import json, os, sys
import numpy as np
from PIL import Image
import imagequant

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
                   "Hexbound", "Hexbound", "Resources", "Assets.xcassets", "RoundChoice")
ORIGINS = "human orc skeleton demon dogfolk".split()
CLASSES = "warrior rogue mage tank".split()
# piece -> (asset, width in points); the height follows the piece
PIECES = {
    "stroke-red": ("round-stroke-strike", 194), "stroke-blue": ("round-stroke-guard", 194),
    "chalk": ("round-chalk", 136), "blot": ("round-count-blot", 180),
    "swords": ("round-swords", 133), "shield": ("round-shield", 115), "shield-broken": ("round-shield-broken", 131),
    "goblin-body": ("round-goblin", 119), "goblin-snort": ("round-goblin-snort", 119), "goblin-legs": ("round-goblin-legs", 119),
}
INFO = {"author": "xcode", "version": 1}


def shrink(image, size):
    """Resize with premultiplied alpha: no light fringe."""
    a = np.asarray(image.convert("RGBA")).astype(np.float32)
    a[..., :3] *= a[..., 3:] / 255
    small = np.dstack([np.asarray(Image.fromarray(a[..., i]).resize(size, Image.LANCZOS)) for i in range(4)])
    small = np.clip(small, 0, 255)
    alpha = small[..., 3:]
    small[..., :3] = np.where(alpha > 0, small[..., :3] * 255 / np.maximum(alpha, 1), 0)
    return Image.fromarray(np.clip(small, 0, 255).round().astype(np.uint8), "RGBA")


def write(path, value):
    with open(path, "w") as file:
        json.dump(value, file, indent=2)
        file.write("\n")


def pack(source, name, width):
    art = Image.open(source)
    height = round(width * art.height / art.width)
    if art.width < width * 3 - 2:
        sys.exit(f"{source}: {art.width} px is less than 3x of {width} pt")
    folder = os.path.join(OUT, name + ".imageset")
    os.makedirs(folder, exist_ok=True)
    images = []
    for scale in (1, 2, 3):
        file = name + ("" if scale == 1 else f"@{scale}x") + ".png"
        small = shrink(art, (width * scale, height * scale))
        small = imagequant.quantize_pil_image(small, dithering_level=0.8, max_colors=256, min_quality=70, max_quality=98)
        small.save(os.path.join(folder, file), optimize=True)
        images.append({"filename": file, "idiom": "universal", "scale": f"{scale}x"})
    write(os.path.join(folder, "Contents.json"), {"images": images, "info": INFO})
    print(f"{name}: {width} x {height} pt")


def main(pieces):
    os.makedirs(OUT, exist_ok=True)
    write(os.path.join(OUT, "Contents.json"), {"info": INFO})
    for origin in ORIGINS:
        for kind in CLASSES:
            pack(os.path.join(pieces, "fighters", f"{origin}-{kind}.png"), f"round-fighter-{origin}-{kind}", 56)
    for piece, (name, width) in PIECES.items():
        pack(os.path.join(pieces, piece + ".png"), name, width)


if __name__ == "__main__":
    main(sys.argv[1])
