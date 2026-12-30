#!/usr/bin/env python3
"""Cuts the beast that hunts the lamplighter past the hero select's gate.

usage: gate_beast_frames.py <beast.png>

  beast.png  Higgsfield a7fabe03-6d85-4cdb-b4cf-69c4a9642356, one gallop in a grid of
             3 x 2 on flat magenta (6122 x 2624)

Writes to `CityGate`:
  gate-beast-1 … -6       the whole beast, as painted; the dark is code
  gate-beast-glow-1 … -6  only what shines in the dark, its eyes and blue blood, cut to
                          the box printed at the end
Every frame hangs from the big eye across, and stands as high as it was painted. The
printed numbers are `GateBeast`'s.
"""
import json
import sys
from pathlib import Path

import imagequant
import numpy as np
from PIL import Image

from ingest_generated_sprite import bleed, key_out, to_image, unmix_key_haze

ASSETS = Path(__file__).resolve().parent.parent / "Hexbound/Hexbound/Resources/Assets.xcassets/CityGate"
HEIGHT = 690  # px @3x: 230 pt
KEY = (255, 0, 255)


def cyan(rgba):
    r, g, b = (rgba[..., i].astype(float) for i in range(3))
    return np.clip((np.minimum(g, b) - r - 40) / 50, 0, 1) * (rgba[..., 3] > 40)


def save(name, picture, size, colours):
    folder = ASSETS / f"{name}.imageset"
    folder.mkdir(parents=True, exist_ok=True)
    images = []
    for scale in (1, 2, 3):
        file = f"{name}{'' if scale == 1 else f'@{scale}x'}.png"
        small = picture.convert("RGBa").resize((size[0] * scale, size[1] * scale), Image.LANCZOS).convert("RGBA")
        imagequant.quantize_pil_image(small, dithering_level=1.0, max_colors=colours).save(folder / file)
        images.append({"filename": file, "idiom": "universal", "scale": f"{scale}x"})
    (folder / "Contents.json").write_text(
        json.dumps({"images": images, "info": {"author": "xcode", "version": 1}}, indent=2) + "\n")


sheet = Image.open(sys.argv[1]).convert("RGB")
w, h = sheet.width // 3, sheet.height // 2
# Half size: still over three pixels to a point.
cells, eyes = [], []
for index in range(6):
    x, y = index % 3 * w, index // 3 * h
    cell = sheet.crop((x, y, x + w, y + h - 12)).resize((w // 2, (h - 12) // 2), Image.LANCZOS)
    rgba = np.asarray(to_image(bleed(unmix_key_haze(key_out(cell, KEY), KEY))))
    # The big eye: the widest patch of cyan in the upper part of the head.
    mask = cyan(rgba)[: int(h * 0.21)]
    at = np.argwhere(mask > 0.5)
    first = at[:, 1].min()
    at = at[at[:, 1] < first + 40]
    eyes.append((at[:, 1].mean(), at[:, 0].mean()))
    cells.append(rgba)
print("eyes", [(round(x), round(y)) for x, y in eyes])
anchor = round(eyes[0][0])
pad = 80
canvas = []
for rgba, (x, _) in zip(cells, eyes):
    wide = np.pad(rgba, ((0, 0), (pad, pad), (0, 0)))
    canvas.append(np.roll(wide, anchor - round(x), axis=1))
solid = np.maximum.reduce([c[..., 3] for c in canvas]) > 40
rows, cols = np.where(solid.any(1))[0], np.where(solid.any(0))[0]
top, bottom, left, right = rows[0], rows[-1] + 1, cols[0], cols[-1] + 1
unit = HEIGHT / 3 / (bottom - top)
size = (round((right - left) * unit), HEIGHT // 3)
glow = np.maximum.reduce([cyan(c[top:bottom, left:right]) for c in canvas]) > 0.3
# The head only: a few cool hatches of the hide are cyan enough too.
glow[:, : int(glow.shape[1] * 0.78)] = False
gy, gx = np.where(glow.any(1))[0], np.where(glow.any(0))[0]
box = [int(gx[0] * unit) - 2, int(gy[0] * unit) - 2, 0, 0]
box[2], box[3] = int(gx[-1] * unit) + 4 - box[0], int(gy[-1] * unit) + 4 - box[1]
for index, frame in enumerate(canvas, 1):
    frame = frame[top:bottom, left:right]
    save(f"gate-beast-{index}", Image.fromarray(frame, "RGBA"), size, 128)
    shine = frame.copy()
    shine[..., 3] = (cyan(frame) * frame[..., 3]).astype(np.uint8)
    x, y, bw, bh = (v / unit for v in box)
    save(f"gate-beast-glow-{index}", Image.fromarray(shine, "RGBA").crop((round(x), round(y), round(x + bw), round(y + bh))), (box[2], box[3]), 32)
print("body", size, "glow box", box, "eye x", round((anchor + pad - left) * unit),
      "eye y", [round((y - top) * unit) for _, y in eyes])
