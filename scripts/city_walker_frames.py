#!/usr/bin/env python3
"""Cuts the city walkers' generated strips into steps for `city_assets.py` (Hexbound).

usage: city_walker_frames.py <folder with the raw strips> <folder with the cut pictures>

In:  <id>-s.png (from the side, walking right), <id>-f.png (front), <id>-b.png (back):
     four steps in a row on a flat key, as Higgsfield paints them.
Out: w-<id>-<view>-<n>.png, trimmed and at the atlas's own size, and w-<id>-<view>.json:
     for every step the body's middle and the soles, so nobody jumps sideways from step
     to step. `city_assets.py` packs them and prints the table for `CityAtlas`.

A view missing from the folder is simply not cut: the rat only runs along the wall, and
only the thief ever walks away from us.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

import ingest_generated_sprite as ingest

RAW, OUT = Path(sys.argv[1]), Path(sys.argv[2])
# Tallest step of the side strip, px in the atlas: about 3.5 to 4.3 px a city unit, the
# screen asks for 3 at rest and 6 at the closest (the single pictures before were 230);
# the key the strips were painted on; what holds still from step to step: "top" the head
# and chest, "mass" the whole figure (a cart, a running rat).
WALKERS = {
    "doctor": (200, "00FF00", "mass"),
    "thief": (200, "FF00FF", "top"),
    "rat": (130, "00FF00", "mass"),
    "knight": (200, "00FF00", "top"),
    "digger": (200, "FF00FF", "top"),
    "butcher": (200, "00FF00", "top"),
    "cultist": (200, "00FF00", "top"),
}
# Seen from the front or from behind a figure stands a little taller than in profile.
TALLER = {"s": 1.0, "f": 1.03, "b": 1.03}
PAD = 3


def steps(strip: Path, key: str) -> list[Image.Image]:
    key_rgb = tuple(int(key[i:i + 2], 16) for i in (0, 2, 4))
    rgba = ingest.bleed(ingest.unmix_key_haze(ingest.key_out(Image.open(strip), key_rgb), key_rgb))
    sheet = ingest.to_image(rgba).convert("RGBA")
    solid = np.asarray(sheet)[..., 3] > 40
    filled = solid.sum(axis=0) > 2
    runs, start = [], None
    for x, on in enumerate(list(filled) + [False]):
        if on and start is None:
            start = x
        elif not on and start is not None:
            runs.append([start, x])
            start = None
    while len(runs) > 4:  # a hand or a tail that stands apart joins its nearest neighbour
        gaps = [runs[i + 1][0] - runs[i][1] for i in range(len(runs) - 1)]
        i = int(np.argmin(gaps))
        runs[i][1] = runs[i + 1][1]
        del runs[i + 1]
    assert len(runs) == 4, (strip.name, runs)
    cut = []
    for x0, x1 in runs:
        rows = np.where(solid[:, x0:x1].any(axis=1))[0]
        cut.append(sheet.crop((x0, int(rows[0]), x1, int(rows[-1]) + 1)))
    return cut


OUT.mkdir(parents=True, exist_ok=True)
for who, (tall, key, hold) in WALKERS.items():
    for view in "sfb":
        strip = RAW / f"{who}-{view}.png"
        if not strip.exists():
            continue
        cut = steps(strip, key)
        scale = tall * TALLER[view] / max(step.height for step in cut)
        table = []
        for index, step in enumerate(cut):
            size = (max(1, round(step.width * scale)), max(1, round(step.height * scale)))
            small = step.convert("RGBa").resize(size, Image.LANCZOS).convert("RGBA")  # colours weighed by the alpha
            page = Image.new("RGBA", (size[0] + PAD * 2, size[1] + PAD * 2))
            page.paste(small, (PAD, PAD))
            alpha = np.asarray(page)[..., 3].astype(np.float32)
            part = alpha[: round(alpha.shape[0] * 0.55)] if hold == "top" else alpha
            middle = float((part.sum(axis=0) * np.arange(alpha.shape[1])).sum() / max(float(part.sum()), 1))
            name = f"w-{who}-{view}-{index}.png"
            page.save(OUT / name)
            table.append({"file": name, "middle": round(middle, 1), "foot": page.height - PAD})
        (OUT / f"w-{who}-{view}.json").write_text(json.dumps(table))
        print(f"{who}-{view}:", [Image.open(OUT / row["file"]).size for row in table])
