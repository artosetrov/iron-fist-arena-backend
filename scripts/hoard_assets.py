#!/usr/bin/env python3
"""
Cut the goblin's shop («The Hoard», GET CURRENCY) from its masters into
Assets.xcassets/Hoard.

Masters are the raw Higgsfield PNGs, named as in PIECES below (job ids:
docs/08_prompts/GOBLIN_SHOP_PROMPTS.md). Pieces are keyed (green, or magenta
for the goblin), cropped to the paint and written @1x / @2x / @3x.

    pip install opencv-python-headless numpy pillow imagequant
    python3 scripts/hoard_assets.py <masters dir>
"""
import json, os, sys
import cv2
import numpy as np
from PIL import Image
import imagequant

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
                   "Hexbound", "Hexbound", "Resources", "Assets.xcassets", "Hoard")

# master, imageset, key, longest side in points
PIECES = [
    ("starter", "hoard-starter", "g", 240),
    ("b1", "hoard-bundle-1", "g", 240),
    ("b2", "hoard-bundle-2", "g", 250),
    ("b3", "hoard-bundle-3", "g", 290),
    ("shop-gems-tier1", "hoard-gems-1", "g", 230),
    ("shop-gems-tier2", "hoard-gems-2", "g", 230),
    ("shop-gems-tier3", "hoard-gems-3", "g", 230),
    ("shop-gems-tier4", "hoard-gems-4", "g", 240),
    ("shop-gems-tier5", "hoard-gems-5", "g", 260),
    ("card", "hoard-gem-card", "g", 250),
    ("crown", "hoard-crown", "g", 270),
    ("tag", "hoard-tag", "g", 112),
    ("gob-sly", "hoard-goblin", "m", 330),
    ("gob-joy", "hoard-goblin-joy", "m", 270),
]
# The dark strip above the counter's edge in the cabinet master, as a share of
# its height. HoardLayout measures every shelf from the cut edge.
CABINET, CABINET_CUT, CABINET_WIDTH = "bg", 0.0183, 430


def keyed(path, mode):
    im = cv2.imread(path)[:, :, :3].astype(np.float32)
    b, g, r = cv2.split(im)
    d = (g - np.maximum(r, b)) if mode == "g" else (np.minimum(r, b) - g)
    a = np.clip(1 - (d - 40) / 120, 0, 1)
    if mode == "g":
        g = np.where(d > 0, np.maximum(r, b), g)
    else:  # only along the outline: the coat is burgundy
        edge = cv2.dilate((a < 0.9).astype(np.uint8), np.ones((9, 9))) > 0
        lim = g + np.maximum(0, np.minimum(d, 12))
        r = np.where(edge & (d > 12), np.minimum(r, lim), r)
        b = np.where(edge & (d > 12), np.minimum(b, lim), b)
    a8 = (a * 255).astype(np.uint8)
    n, labels, stats, _ = cv2.connectedComponentsWithStats((a8 > 60).astype(np.uint8))
    for i in range(1, n):
        if stats[i, 4] < 150:
            a8[labels == i] = 0
    ys, xs = np.where(a8 > 30)
    f = a8.astype(np.float32) / 255
    return np.dstack([r * f, g * f, b * f, f * 255])[ys.min():ys.max() + 1, xs.min():xs.max() + 1]


def write_set(name, files):
    folder = os.path.join(OUT, name + ".imageset")
    os.makedirs(folder, exist_ok=True)
    images = []
    for scale, ext, save in files:
        suffix = "" if scale == 1 else f"@{scale}x"
        filename = f"{name}{suffix}.{ext}"
        save(os.path.join(folder, filename))
        images.append({"filename": filename, "idiom": "universal", "scale": f"{scale}x"})
    with open(os.path.join(folder, "Contents.json"), "w") as fh:
        json.dump({"images": images, "info": {"author": "xcode", "version": 1}}, fh, indent=2)
        fh.write("\n")


def main(masters):
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, "Contents.json"), "w") as fh:
        json.dump({"info": {"author": "xcode", "version": 1}}, fh, indent=2)
        fh.write("\n")
    for master, name, mode, points in PIECES:
        art = keyed(os.path.join(masters, master + ".png"), mode)
        print(f"{name}: width / height = {art.shape[1] / art.shape[0]:.4f}")

        def saver(scale):
            k = points * scale / max(art.shape[:2])
            small = cv2.resize(art, None, fx=k, fy=k, interpolation=cv2.INTER_AREA)
            small[:, :, :3] /= np.maximum(small[:, :, 3:] / 255, 1e-3)
            image = Image.fromarray(np.clip(small, 0, 255).astype(np.uint8), "RGBA")
            return lambda path: imagequant.quantize_pil_image(image, dithering_level=1.0, max_colors=256,
                                                              min_quality=0, max_quality=95).save(path)
        write_set(name, [(s, "png", saver(s)) for s in (1, 2, 3)])

    cab = Image.open(os.path.join(masters, CABINET + ".png")).convert("RGB")
    cab = cab.crop((0, round(cab.height * CABINET_CUT), cab.width, cab.height))
    print(f"hoard-cabinet: height / width = {cab.height / cab.width:.4f}")
    write_set("hoard-cabinet", [
        (s, "jpg", lambda path, s=s: cab.resize((CABINET_WIDTH * s, round(CABINET_WIDTH * s * cab.height / cab.width)),
                                                Image.LANCZOS).save(path, quality=84)) for s in (1, 2, 3)])


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
