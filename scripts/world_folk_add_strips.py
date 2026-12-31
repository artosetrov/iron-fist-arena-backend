#!/usr/bin/env python3
"""Adds new strips to the walkers' page without packing it anew (`world-folk`, Hexbound).

usage: world_folk_add_strips.py <folder with the raw strips>

In:  <id>-df.png, <id>-db.png (three-quarter front and back, the figure going to the right):
     four frames in a row on a flat key, as Higgsfield paints them. KEYS says which key.
Out: the same page with the new strips on new shelves under the old ones, and the tables
     `page` and `strips` of `WorldFolkArt` in WorldFolkKinds.swift written again.
     Then run `world_folk_anchors.py` and paste the anchors of the new strips.

`world_folk_assets.py` packs the whole page from every strip and portrait; those cut strips
are not kept in the repository, so a few new views are added here instead. The old pixels
are not moved; the page is saved once more at a higher quality so they lose next to nothing.
"""
import ast
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image

import ingest_generated_sprite as ingest

RAW = Path(sys.argv[1])
ROOT = Path(__file__).resolve().parent.parent
PAGE = ROOT / "Hexbound/Hexbound/Resources/Assets.xcassets/OpenWorld/world-folk.dataset/world-folk.webp"
KINDS = ROOT / "Hexbound/Hexbound/Views/Dungeon/OpenWorld/WorldFolkKinds.swift"
PX, SIDE, GAP = 3.0, 2048, 8
# World units from head to foot, as `world_folk_assets.py` has them.
FOLK = {name: tall for name, (tall, _) in ast.literal_eval(
    re.search(r"FOLK = (\{.*?\})\n", (ROOT / "scripts/world_folk_assets.py").read_text(), re.S)[1]).items()}
# How tall a three-quarter view stands beside the profile: `WorldFolk.slantSize`, the two change together.
SLANT = {"cart": 1.05, "dog": 1.06, "leg": 1.08, "stump": 1.03, "beetle": 0.97, "shaving": 1.07, "crow": 0.9}
# Painted on green: whoever is purple. Everybody else on magenta.
KEYS = {"shadow": "00FF00"}


def cells(strip: Path, key: str, tall: int) -> list[Image.Image]:
    """Four frames of one size: as wide as the widest, sharing one ground line, `tall` px high."""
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
    while len(runs) > 4:  # a tail or a claw that stands apart joins its nearest neighbour
        gaps = [runs[i + 1][0] - runs[i][1] for i in range(len(runs) - 1)]
        i = int(np.argmin(gaps))
        runs[i][1] = runs[i + 1][1]
        del runs[i + 1]
    assert len(runs) == 4, (strip.name, runs)
    rows = np.where(solid.any(axis=1))[0]
    top, bottom = int(rows[0]), int(rows[-1]) + 1
    wide = max(x1 - x0 for x0, x1 in runs)
    scale = tall / (bottom - top)
    out = []
    for x0, x1 in runs:
        cell = Image.new("RGBA", (wide, bottom - top))
        cell.paste(sheet.crop((x0, top, x1, bottom)), ((wide - (x1 - x0)) // 2, 0))
        size = (max(1, round(wide * scale)), tall)
        out.append(cell.convert("RGBa").resize(size, Image.LANCZOS).convert("RGBA"))  # colours weighed by the alpha
    return out


source = KINDS.read_text()
table = re.search(r"(    static let strips: \[String: SIMD4<Float>\] = \[\n)(.*?)(    \]\n)", source, re.S)
strips = {m[1]: tuple(int(v) for v in m[2].split(", ")) for m in re.finditer(r'"([\w-]+)": SIMD4\(([\d, ]+)\)', table[2])}
page = Image.open(PAGE).convert("RGBA")

rows = []
for strip in sorted(RAW.glob("*-d[fb].png")):
    kind, view = strip.stem.rsplit("-", 1)
    tall = round(FOLK[kind] * SLANT.get(kind, 1) * PX)
    rows.append((strip.stem, cells(strip, KEYS.get(kind, "FF00FF"), tall)))
    print(f"// {strip.stem}: 4 x {rows[-1][1][0].size}")
rows.sort(key=lambda row: -row[1][0].height)

# New shelves under the page as it is, the tallest first; a small strip fills the end of an earlier shelf.
shelves: list[list[int]] = []  # where the next strip goes, the top, the height
floor = max(y + h for _, y, _, h in strips.values()) + GAP
for name, frames in rows:
    wide, tall = sum(frame.width + GAP for frame in frames), frames[0].height
    shelf = next((s for s in shelves if s[0] + wide <= SIDE and s[2] >= tall), None)
    if shelf is None:
        shelf = [GAP, shelves[-1][1] + shelves[-1][2] + GAP if shelves else floor, tall]
        shelves.append(shelf)
    strips[name] = (shelf[0], shelf[1], frames[0].width, tall)
    shelf[0] += wide
height = max(page.height, (shelves[-1][1] + shelves[-1][2] + GAP + 15) // 16 * 16) if shelves else page.height
grown = Image.new("RGBA", (SIDE, height))
grown.paste(page, (0, 0))
for name, frames in rows:
    x, y, wide, _ = strips[name]
    for i, frame in enumerate(frames):
        grown.paste(frame, (x + i * (wide + GAP), y))
grown.save(PAGE, quality=95, method=6)
print(f"// world-folk.webp: {grown.size}, {PAGE.stat().st_size // 1024} KB")

lines = "".join(f'        "{name}": SIMD4({", ".join(map(str, strips[name]))}),\n' for name in sorted(strips))
source = source[:table.start(2)] + lines + source[table.end(2):]
source = re.sub(r"static let page = SIMD2<Float>\(\d+, \d+\)", f"static let page = SIMD2<Float>({SIDE}, {height})", source)
KINDS.write_text(source)
