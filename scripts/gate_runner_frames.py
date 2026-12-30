#!/usr/bin/env python3
"""Cuts the goblin who runs past the hero select's gate with a torch into his frames.

usage: gate_runner_frames.py <runner.png>

  runner.png  Higgsfield 1721bc8f-22a3-4864-a489-04ec0a8ab1b1, a grid of 3 x 2 on flat
              magenta (2496 x 1664)

Writes `CityGate/gate-runner-1` … `-5`: one canvas for all, so head and torch hold still
while the legs run. The sheet's cells are not in the order of a step, and its fourth is
its first again: `ORDER` is the step. The numbers are `GateRunner`'s.
"""
import json
import sys
from pathlib import Path

import imagequant
import numpy as np
from PIL import Image

from ingest_generated_sprite import bleed, key_out, to_image, unmix_key_haze

ASSETS = Path(__file__).resolve().parent.parent / "Hexbound/Hexbound/Resources/Assets.xcassets/CityGate"
HEIGHT = 504  # px @3x: 168 pt
KEY = (255, 0, 255)
ORDER = [0, 1, 4, 2, 5]

sheet = Image.open(sys.argv[1]).convert("RGB")
w, h = sheet.width // 3, sheet.height // 2
cells = []
for index in ORDER:
    x, y = index % 3 * w, index // 3 * h
    rgba = bleed(unmix_key_haze(key_out(sheet.crop((x, y, x + w, y + h)), KEY), KEY))
    # The key still shows pink through the flame's licks: nothing on him is that violet.
    rgba[..., 2] = np.minimum(rgba[..., 2], rgba[..., 1] + 0.06)
    cells.append(to_image(rgba))
solid = [np.argwhere(np.asarray(cell)[..., 3] > 40) for cell in cells]
top = min(s[:, 0].min() for s in solid)
bottom = max(s[:, 0].max() for s in solid) + 1
left = min(s[:, 1].min() for s in solid)
right = max(s[:, 1].max() for s in solid) + 1
for index, cell in enumerate(cells, 1):
    frame = cell.crop((left, top, right, bottom))
    width = round(frame.width * HEIGHT / frame.height / 3) * 3
    folder = ASSETS / f"gate-runner-{index}.imageset"
    folder.mkdir(parents=True, exist_ok=True)
    images = []
    for scale in (1, 2, 3):
        file = f"gate-runner-{index}{'' if scale == 1 else f'@{scale}x'}.png"
        size = (width * scale // 3, HEIGHT * scale // 3)
        small = frame.convert("RGBa").resize(size, Image.LANCZOS).convert("RGBA")
        imagequant.quantize_pil_image(small, dithering_level=1.0, max_colors=256).save(folder / file)
        images.append({"filename": file, "idiom": "universal", "scale": f"{scale}x"})
    (folder / "Contents.json").write_text(
        json.dumps({"images": images, "info": {"author": "xcode", "version": 1}}, indent=2) + "\n")
    print(folder.name, width // 3, HEIGHT // 3)
