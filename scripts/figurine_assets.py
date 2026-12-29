#!/usr/bin/env python3
"""
Cut the heroes' wooden figurines, one per race and class, into
Assets.xcassets/Figurines.

Each piece has three sides: the face, the back and the side (FigurineTurn in
Views/Components/FigurinePiece.swift). Masters are the raw Higgsfield PNGs
(transparent, 2048 x 2048) named <origin>-<class>.png, <origin>-<class>-back.png
and <origin>-<class>-side.png; job ids: docs/08_prompts/FIGURINES_PROMPTS.md.
A side whose masters are not in the folder is left as it is. All were
drawn on one base in one place, so all are cut by the same window: the base and
the flame stay put whoever is shown. The window keeps the proportions of
`rush2-map-hero`, the figure they replaced: its feet, height and torch.

    pip install numpy pillow imagequant
    python3 scripts/figurine_assets.py <masters dir>
"""
import itertools, json, os, sys
import numpy as np
from PIL import Image
import imagequant

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
                   "Hexbound", "Hexbound", "Resources", "Assets.xcassets", "Figurines")
ORIGINS = "human orc skeleton demon dogfolk".split()
CLASSES = "warrior rogue mage tank".split()
SIDES = ["", "-back", "-side"]

HEIGHT = 144                     # points
TOP, BOTTOM = 95.5, 1978.5       # the window in the master: torch tip 174, base 1907
CENTER, WIDTH = 1060.0, 104      # master px; points


def cut(path, scale):
    image = np.asarray(Image.open(path).convert("RGBA")).astype(np.float32)
    image[image[..., 3] < 10] = 0            # stray dust far from the figure
    image[..., :3] *= image[..., 3:] / 255   # no light fringe when it shrinks
    size = (WIDTH * scale, HEIGHT * scale)
    half = (BOTTOM - TOP) / HEIGHT * WIDTH / 2
    box = (CENTER - half, TOP, CENTER + half, BOTTOM)
    planes = [Image.fromarray(image[..., i]).resize(size, Image.LANCZOS, box=box) for i in range(4)]
    small = np.clip(np.dstack([np.asarray(p) for p in planes]), 0, 255)
    alpha = small[..., 3:]
    small[..., :3] = np.where(alpha > 0, small[..., :3] * 255 / np.maximum(alpha, 1), 0)
    edge = np.concatenate([alpha[0].ravel(), alpha[-1].ravel(), alpha[:, 0].ravel(), alpha[:, -1].ravel()])
    if edge.max() > 40:
        sys.exit(f"{path}: the window cuts the figure")
    return Image.fromarray(np.clip(small, 0, 255).round().astype(np.uint8), "RGBA")


def write(path, value):
    with open(path, "w") as file:
        json.dump(value, file, indent=2)
        file.write("\n")


def main(masters):
    info = {"author": "xcode", "version": 1}
    os.makedirs(OUT, exist_ok=True)
    write(os.path.join(OUT, "Contents.json"), {"info": info})
    made = 0
    for origin, kind, side in itertools.product(ORIGINS, CLASSES, SIDES):
        master = os.path.join(masters, f"{origin}-{kind}{side}.png")
        if not os.path.exists(master):
            continue
        name = f"figurine-{origin}-{kind}{side}"
        folder = os.path.join(OUT, name + ".imageset")
        os.makedirs(folder, exist_ok=True)
        images = []
        for scale in (1, 2, 3):
            file = name + ("" if scale == 1 else f"@{scale}x") + ".png"
            art = cut(master, scale)
            art = imagequant.quantize_pil_image(art, dithering_level=0.8, max_colors=256, min_quality=70, max_quality=98)
            art.save(os.path.join(folder, file), optimize=True)
            images.append({"filename": file, "idiom": "universal", "scale": f"{scale}x"})
        write(os.path.join(folder, "Contents.json"), {"images": images, "info": info})
        made += 1
    print(f"{made} figurines")
    lost = [f"{o}-{c}{s}" for o, c, s in itertools.product(ORIGINS, CLASSES, SIDES)
            if not os.path.exists(os.path.join(OUT, f"figurine-{o}-{c}{s}.imageset"))]
    if lost:
        sys.exit("no picture for: " + ", ".join(lost))


if __name__ == "__main__":
    main(sys.argv[1])
