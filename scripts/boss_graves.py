#!/usr/bin/env python3
"""Cuts the boss graves and puts them into the app's catalog.

usage: boss_graves.py <folder with the pictures> [dungeon ...]

In:  <folder>/<dungeon_id>-<boss>.png   closed on the left, opened on the right, on a flat
     key colour (scripts/boss-graves/graves.txt says which)
Out: Assets.xcassets/LivingWorlds/<dungeon-id>/lw-<dungeon-id>-g<boss>.dataset
     one picture, two halves of the same size: `grave` in rooms.js draws one of them.

The two halves are cut by the same box, so the grave does not jump when it opens.
The art of every world but Training Camp is an On-Demand Resource (living_worlds_art.py).
"""
import sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

from living_worlds_art import ART, IN_THE_APP, data_set

HERE = Path(__file__).resolve().parent
HALF = 500  # pixels: a grave is about 240 points wide on the largest phone


def cut_out(path: Path, is_green: bool) -> np.ndarray:
    im = np.asarray(Image.open(path).convert("RGB")).astype(np.float32)
    r, g, b = im[..., 0], im[..., 1], im[..., 2]
    key = g - np.maximum(r, b) if is_green else np.minimum(r, b) - g
    alpha = 1 - np.clip((key - 45) / 165, 0, 1)
    colour = np.array([0, 255, 0] if is_green else [255, 0, 255], np.float32)
    a = np.clip(alpha, 0.05, 1)[..., None]
    out = np.clip((im - colour * (1 - a)) / a, 0, 255)
    edge = cv2.dilate((alpha < 0.5).astype(np.uint8), np.ones((9, 9))) > 0
    if is_green:
        out[..., 1] = np.where(edge, np.minimum(out[..., 1], np.maximum(out[..., 0], out[..., 2]) * 1.02 + 6), out[..., 1])
    else:
        limit = out[..., 1] * 1.08 + 12
        for k in (0, 2):
            out[..., k] = np.where(edge, np.minimum(out[..., k], limit), out[..., k])
    alpha = np.where(alpha < 0.06, 0, alpha)
    # specks of the key that survived
    n, labels, stats, _ = cv2.connectedComponentsWithStats((alpha > 0.3).astype(np.uint8))
    small = np.where(stats[:, 4] < 40)[0]
    alpha[np.isin(labels, small) & (labels > 0)] = 0
    return np.dstack([out, alpha * 255]).clip(0, 255).astype(np.uint8)


def halves(path: Path, is_green: bool) -> Image.Image:
    im = cut_out(path, is_green)
    middle = im.shape[1] // 2
    # the gutter is rarely exactly in the middle: cut where nothing stands
    columns = (im[..., 3] > 60).sum(0)
    near = range(middle - 260, middle + 260)
    empty = [x for x in near if columns[x] == 0]
    seam = min(empty, key=lambda x: abs(x - middle)) if empty else min(near, key=lambda x: (columns[x], abs(x - middle)))
    if columns[seam]:
        print(f"  {path.name}: the halves touch ({columns[seam]} px)")
    left, right = im[:, :seam], im[:, seam:]
    # both halves on one ground: same width, the right one starts where the left one does
    width = min(middle, im.shape[1] - middle)
    a, b = np.zeros((im.shape[0], width * 2, 4), np.uint8), np.zeros((im.shape[0], width * 2, 4), np.uint8)
    a[:, : left.shape[1]] = left
    b[:, seam - middle if seam > middle else 0 : (seam - middle if seam > middle else 0) + right.shape[1]] = right[:, : b.shape[1]]
    if seam < middle:  # keep the right half where the sheet had it
        b = np.zeros_like(b)
        cut = middle - seam
        b[:, : right.shape[1] - cut] = right[:, cut:] if not (right[:, :cut, 3] > 60).any() else right[:, : right.shape[1] - cut]
    ys, xs = np.where((a[..., 3] > 60) | (b[..., 3] > 60))
    x0, x1, y0, y1 = max(0, xs.min() - 6), xs.max() + 7, max(0, ys.min() - 6), min(im.shape[0], ys.max() + 7)
    height = round(HALF * (y1 - y0) / (x1 - x0))
    sheet = Image.new("RGBA", (HALF * 2, height))
    for k, half in enumerate((a, b)):
        sheet.paste(Image.fromarray(half[y0:y1, x0:x1], "RGBA").resize((HALF, height), Image.LANCZOS), (k * HALF, 0))
    return sheet


def main() -> None:
    source, wanted = Path(sys.argv[1]), sys.argv[2:]
    total = 0
    for line in (HERE / "boss-graves/graves.txt").read_text().splitlines():
        if line.startswith("#"):
            continue
        dungeon, boss, key = line.split("|")[:3]
        picture = source / f"{dungeon}-{boss}.png"
        if (wanted and dungeon not in wanted) or not picture.exists():
            continue
        name = dungeon.replace("_", "-")
        out = source / f"{dungeon}-g{boss}.webp"
        halves(picture, key == "G").save(out, quality=84, alpha_quality=92, method=5, exact=False)
        total += data_set(ART / name, f"lw-{name}-g{boss}", out, None if dungeon in IN_THE_APP else f"world-{name}")
    print(f"{total / 1e6:.1f} MB")


if __name__ == "__main__":
    main()
