#!/usr/bin/env python3
"""Cut the victory emblem (`VictoryEmblem.swift`) into Assets.xcassets/VictoryEmblem.

    python3 scripts/victory_emblem_assets.py <folder with the six masters>

Masters and jobs: docs/08_prompts/VICTORY_EMBLEM_PROMPTS.md. All stand on green
but the kneeling people, who stand on magenta. Prints the shape of every piece
and, for the banner, where its pole and its cloth begin (`VictoryEmblem.Cloth`).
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

OUT = os.path.join(XCASSETS, "VictoryEmblem")


def key(path, magenta=False):
    """Keyed by the excess of the key colour; the edge is darkened to ink."""
    a = np.asarray(Image.open(path).convert("RGB")).astype("f4")
    r, g, b = a[..., 0].copy(), a[..., 1].copy(), a[..., 2].copy()
    excess = np.minimum(r, b) - g if magenta else g - np.maximum(r, b)
    alpha = 1 - np.clip((excess - 45) / 150, 0, 1)
    spill = excess > 28
    if magenta:
        a[..., 0] = np.where(spill, np.minimum(r, g + 20), r)
        a[..., 2] = np.where(spill, np.minimum(b, g + 20), b)
    else:
        a[..., 1] = np.where(spill, np.maximum(r, b), g)
    a *= np.where(alpha < 1, alpha * 0.8 + 0.1, 1)[..., None]
    return np.dstack([a, alpha * 255])


def darker_red(a, by=0.70):
    """The cloth is old blood, not a fresh flag."""
    red = np.clip((a[..., 0] - np.maximum(a[..., 1], a[..., 2]) - 18) / 40, 0, 1)[..., None]
    a[..., :3] *= 1 - red * (1 - by)
    a[..., 1:3] *= 1 - red * 0.12
    return a


def cropped(a):
    ys, xs = np.where(a[..., 3] > 40)
    return a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]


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
        img.save(os.path.join(folder, file))
        images.append({"filename": file, "idiom": "universal", "scale": f"{scale}x"})
    with open(os.path.join(folder, "Contents.json"), "w") as f:
        json.dump({"images": images, "info": {"author": "xcode", "version": 1}}, f, indent=2)
        f.write("\n")
    print(f"{name}: master {whole.width}x{whole.height}, {points} pt, height / width {whole.height / whole.width:.4f}")


def head(path):
    """The crowned hood alone, off the slab he holds; his left shoulder also stands for the right."""
    a = key(path)
    h, w = a.shape[:2]
    y, x = np.mgrid[0:h, 0:w]
    y, x = y / h, x / w
    keep = (y < 0.343) & ~((x < 0.26) & (y > 0.325))
    a[..., 3] *= nd.gaussian_filter(keep.astype("f4"), 1)
    # The arm with the slab hides the right shoulder from .283 down. The swap runs
    # slantwise under the hood, where both halves are ink.
    mirrored = a[:, ::-1]
    swap = (np.clip((y - 0.262) / 0.012, 0, 1) * (x > 0.5))[..., None]
    a = a * (1 - swap) + mirrored * swap
    a = a[:int(h * 0.343)]
    ys, xs = np.where(a[..., 3] > 40)
    half = max(w / 2 - xs.min(), xs.max() + 1 - w / 2)      # the crown's spike stays in the middle
    return a[ys.min():ys.max() + 1, int(w / 2 - half):int(w / 2 + half)]


def main(src):
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, "Contents.json"), "w") as f:
        json.dump({"info": {"author": "xcode", "version": 1}}, f, indent=2)
        f.write("\n")
    at = lambda name: os.path.join(src, name + ".png")  # noqa: E731

    write(key(at("trophy")), "victory-trophy", 520)
    write(cropped(key(at("sword"))), "victory-sword", 130)
    write(head(at("rememberer")), "victory-rememberer", 290)

    a = darker_red(key(at("banner")))
    ys = np.where((a[..., 3] > 40).any(1))[0]
    top, bottom, h = ys.min(), ys.max() + 1, a.shape[0]
    print(f"banner: pole {(118 / 560 * h - top) / (bottom - top):.3f}, cloth {(160 / 560 * h - top) / (bottom - top):.3f}")
    write(a[top:bottom], "victory-banner", 420)

    a = darker_red(key(at("pennants")))
    labels, n = nd.label(nd.binary_dilation(a[..., 3] > 40, iterations=3))
    size = nd.sum(a[..., 3] > 40, labels, range(1, n + 1))
    boxes = nd.find_objects(labels)
    three = sorted(np.argsort(-size)[:3], key=lambda i: boxes[i][1].start)
    for i, name, points in zip(three, ("left", "middle", "right"), (110, 140, 110)):
        one = a[boxes[i]].copy()
        one[..., 3] *= labels[boxes[i]] == i + 1
        write(one, f"victory-pennant-{name}", points)

    a = key(at("kneeling"), magenta=True)
    first = np.where((a[..., 3] > 40).any(1))[0].min()
    a = a[first:int(a.shape[0] * 0.965)]
    grey = a[..., :3].mean(2, keepdims=True)
    down = np.linspace(0, 1, a.shape[0])[:, None, None]
    a[..., :3] = (grey * 0.45 + a[..., :3] * 0.55) * (0.78 - 0.42 * down)
    write(a, "victory-kneeling", 600)


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
