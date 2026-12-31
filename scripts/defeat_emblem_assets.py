#!/usr/bin/env python3
"""Cut the defeat emblem (`DefeatEmblem.swift`) into Assets.xcassets/DefeatEmblem.

    python3 scripts/defeat_emblem_assets.py <folder with the three masters>

Masters and jobs: docs/08_prompts/DEFEAT_EMBLEM_PROMPTS.md. All stand on green: the
banner and the pennants on the dull green of their reference, the coffin on #00FF00,
so the key is measured from each picture's own background.
Prints the shape of every piece, where the banner's pole and cloth begin
(`DefeatEmblemArt.clothTop`, `DefeatEmblem.banner`) and the coffin's opening
(`DefeatCoffin.hollow`).
"""
import json
import os
import sys

import imagequant
import numpy as np
from PIL import Image
from scipy import ndimage as nd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from ingest_generated_sprite import XCASSETS  # noqa: E402

OUT = os.path.join(XCASSETS, "DefeatEmblem")


def key(image, green):
    """Keyed by the excess of green, as a share of the background's own; the edge is darkened to ink."""
    a = np.asarray(image.convert("RGB")).astype("f4")
    r, g, b = a[..., 0].copy(), a[..., 1].copy(), a[..., 2].copy()
    excess = g - np.maximum(r, b)
    alpha = 1 - np.clip((excess - 0.30 * green) / (0.50 * green), 0, 1)
    a[..., 1] = np.where(excess > 0.18 * green, np.maximum(r, b), g)
    a *= np.where(alpha < 1, alpha * 0.8 + 0.1, 1)[..., None]
    return np.dstack([a, alpha * 255])


def corner_green(image):
    """How green the background is: the excess in the picture's upper left corner."""
    c = np.asarray(image.convert("RGB").crop((0, 0, 40, 40))).astype("f4").reshape(-1, 3)
    m = np.median(c, 0)
    return float(m[1] - max(m[0], m[2]))


def lifted(a, haze=(150, 160, 186), by=0.13):
    """Burnt cloth on a dark screen: a little cold haze keeps it off the black behind it."""
    a[..., :3] = a[..., :3] * (1 - by) + np.array(haze, "f4") * by
    return a


def write(a, name, points):
    folder = os.path.join(OUT, f"{name}.imageset")
    os.makedirs(folder, exist_ok=True)
    whole = Image.fromarray(a.clip(0, 255).astype("u1"), "RGBA")
    images = []
    for scale in (1, 2, 3):
        w = points * scale
        img = whole.resize((w, round(whole.height * w / whole.width)), Image.LANCZOS)
        img = imagequant.quantize_pil_image(img, dithering_level=1.0, max_colors=256, min_quality=0, max_quality=95)
        file = f"{name}{'' if scale == 1 else f'@{scale}x'}.png"
        img.save(os.path.join(folder, file), optimize=True)
        images.append({"filename": file, "idiom": "universal", "scale": f"{scale}x"})
    with open(os.path.join(folder, "Contents.json"), "w") as f:
        json.dump({"images": images, "info": {"author": "xcode", "version": 1}}, f, indent=2)
        f.write("\n")
    print(f"{name}: master {whole.width}x{whole.height}, {points} pt, height / width {whole.height / whole.width:.4f}")


def banner(path):
    image = Image.open(path)
    a = key(image, corner_green(image))
    solid = a[..., 3] > 40
    labels, n = nd.label(nd.binary_dilation(solid, iterations=6))
    a[..., 3] *= labels == np.argmax(nd.sum(solid, labels, range(1, n + 1))) + 1
    ys, xs = np.where(a[..., 3] > 40)
    a = a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    h, w = a.shape[:2]
    # The pole is the only thing as wide as the whole picture.
    reach = np.array([np.ptp(np.where(row > 40)[0]) + 1 if (row > 40).any() else 0 for row in a[..., 3]]) / w
    pole = np.where(reach > 0.97)[0]
    cover = (a[..., 3] > 40).sum(1) / w
    cloth = np.where((np.arange(h) > pole.max()) & (cover > 0.6))[0].min()
    print(f"banner: pole {pole.mean() / h:.3f}, cloth from {cloth / h:.3f}")
    write(a, "defeat-banner", 420)


def pennants(path):
    image = Image.open(path)
    a = lifted(key(image, corner_green(image)))
    labels, n = nd.label(nd.binary_dilation(a[..., 3] > 40, iterations=3))
    size = nd.sum(a[..., 3] > 40, labels, range(1, n + 1))
    boxes = nd.find_objects(labels)
    three = sorted(np.argsort(-size)[:3], key=lambda i: boxes[i][1].start)
    for i, name, points in zip(three, ("left", "middle", "right"), (110, 140, 110)):
        one = a[boxes[i]].copy()
        one[..., 3] *= labels[boxes[i]] == i + 1
        write(one, f"defeat-pennant-{name}", points)


def coffin(path):
    """The walls seen from inside, the opening cut out. Only the one big hole is a hole."""
    image = Image.open(path)
    image = image.resize((image.width // 2, image.height // 2), Image.LANCZOS)
    middle = np.asarray(image.convert("RGB").crop((image.width // 2 - 60, image.height // 2 - 60,
                                                   image.width // 2 + 60, image.height // 2 + 60))).astype("f4").reshape(-1, 3)
    m = np.median(middle, 0)
    a = key(image, float(m[1] - max(m[0], m[2])))
    hole = a[..., 3] < 128
    labels, n = nd.label(hole)
    big = labels == np.argmax(nd.sum(hole, labels, range(1, n + 1))) + 1
    a[..., 3] = np.where(nd.binary_dilation(big, iterations=3), a[..., 3], 255)
    h, w = big.shape
    ys = np.where(big.any(1))[0]
    left, right = [], []
    for q in np.linspace(ys.min() / h + 0.004, ys.max() / h - 0.004, 15):
        row = np.where(big[int(q * h)])[0]
        left.append((round(row.min() / w, 4), round(float(q), 4)))
        right.append((round(row.max() / w, 4), round(float(q), 4)))
    print("coffin: opening, shares of the picture, down its left side and up its right:")
    print("   ", ", ".join(f"({x}, {y})" for x, y in left + right[::-1]))
    write(a, "defeat-coffin-inside", 520)


def main(src):
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, "Contents.json"), "w") as f:
        json.dump({"info": {"author": "xcode", "version": 1}}, f, indent=2)
        f.write("\n")
    at = lambda name: os.path.join(src, name + ".png")  # noqa: E731
    banner(at("banner"))
    pennants(at("pennants"))
    coffin(at("coffin"))


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
