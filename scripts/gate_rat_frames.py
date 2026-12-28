#!/usr/bin/env python3
"""Cuts the rat that runs across the hero select into its six frames.

usage: gate_rat_frames.py <rats.png>

  rats.png  Higgsfield dfa1fe8b-ac8a-4403-92c9-0783b1c1db71, one run cycle in a grid of
            3 x 2 on flat green (2720 x 1530), first painted for the new title screen

Writes `CityGate/gate-rat-1` … `-6`: one canvas for all, the feet of the lowest frame on
its bottom edge, so the run does not hop. The numbers are `GateRatLane`'s.
"""
import json
import sys
from pathlib import Path

import imagequant
import numpy as np
from PIL import Image

ASSETS = Path(__file__).resolve().parent.parent / "Hexbound/Hexbound/Resources/Assets.xcassets/CityGate"
WIDTH = 168  # px @3x: 56 pt

sheet = np.asarray(Image.open(sys.argv[1]).convert("RGB")).astype(np.float32)
r, g, b = sheet[..., 0], sheet[..., 1], sheet[..., 2]
spill = g - np.maximum(r, b)
alpha = np.clip(1 - (spill - 12) / 150, 0, 1)
rgb = sheet.copy()
rgb[..., 1] = np.minimum(g, np.maximum(r, b))  # the green left in the ink's edge
# Un-mix the key from the soft edge: it only ever darkens the ink.
rgba = np.dstack([rgb, alpha * 255]).round().astype(np.uint8)

h, w = sheet.shape[0] // 2, sheet.shape[1] // 3
cells = [rgba[y * h:(y + 1) * h, x * w:(x + 1) * w] for y in range(2) for x in range(3)]
solid = [np.argwhere(cell[..., 3] > 40) for cell in cells]
top = min(s[:, 0].min() for s in solid)
bottom = max(s[:, 0].max() for s in solid) + 1
left = min(s[:, 1].min() for s in solid)
right = max(s[:, 1].max() for s in solid) + 1
for index, cell in enumerate(cells, 1):
    # The two rows are not painted at quite the same height: each stands on its own feet.
    drop = bottom - (solid[index - 1][:, 0].max() + 1)
    if index != 3:  # 3 is in the air
        cell = np.roll(cell, drop, axis=0)
    frame = Image.fromarray(cell[top:bottom, left:right], "RGBA")
    height = round(frame.height * WIDTH / frame.width)
    folder = ASSETS / f"gate-rat-{index}.imageset"
    folder.mkdir(parents=True, exist_ok=True)
    images = []
    for scale in (1, 2, 3):
        file = f"gate-rat-{index}{'' if scale == 1 else f'@{scale}x'}.png"
        size = (round(WIDTH * scale / 3), round(height * scale / 3))
        small = frame.convert("RGBa").resize(size, Image.LANCZOS).convert("RGBA")
        imagequant.quantize_pil_image(small, dithering_level=1.0, max_colors=128).save(folder / file)
        images.append({"filename": file, "idiom": "universal", "scale": f"{scale}x"})
    (folder / "Contents.json").write_text(
        json.dumps({"images": images, "info": {"author": "xcode", "version": 1}}, indent=2) + "\n")
    print(folder.name, WIDTH, height)
