#!/usr/bin/env python3
"""The torch in the player's hand, its flame, and the small things hidden in the living
dungeons, on one sheet: `lw-shared-light` and its map in `shared.json`.

usage: living_light_sheet.py <torch.png> <finds.png>

torch.png: magenta key, the torch and four flames in a row (Higgsfield a5038693-984b-4b6c-8f3a-ef1db8c43bcc)
finds.png: green key, coins, purse, crystal, note, journal (Higgsfield 3ec53900-0094-4182-833f-97119221d919)
The flames are painted pale: the code gives them the colour of the dungeon (`touch.halo`).
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

from boss_graves import cut_out

HOME = Path(__file__).resolve().parent.parent / "Hexbound/Hexbound/Resources"
SET = HOME / "Assets.xcassets/LivingWorlds/shared/lw-shared-light.dataset"


def pieces(path: str, is_green: bool, names: list[str]) -> dict[str, Image.Image]:
    """Cut the row where the widest empty gaps are."""
    im = cut_out(Path(path), is_green)
    busy = (im[..., 3] > 40).any(0)
    runs, start = [], None
    for x, b in enumerate([*busy, False]):
        if b and start is None:
            start = x
        elif not b and start is not None:
            runs.append([start, x])
            start = None
    while len(runs) > len(names):
        k = min(range(len(runs) - 1), key=lambda i: runs[i + 1][0] - runs[i][1])
        runs[k : k + 2] = [[runs[k][0], runs[k + 1][1]]]
    out = {}
    for name, (a, b) in zip(names, runs, strict=True):
        ys = np.where((im[:, a:b, 3] > 40).any(1))[0]
        out[name] = Image.fromarray(im[ys[0] : ys[-1] + 1, a:b], "RGBA")
    return out


def tall(art: Image.Image, height: int) -> Image.Image:
    return art.resize((round(art.width * height / art.height), height), Image.LANCZOS)


light = pieces(sys.argv[1], False, ["torch", "flame0", "flame1", "flame2", "flame3"])
finds = pieces(sys.argv[2], True, ["coins", "purse", "gem", "note", "journal"])
art = {name: tall(a, 400 if name == "torch" else 230) for name, a in light.items()}
art |= {name: tall(a, 130) for name, a in finds.items()}

places, x, y, row = {}, 2, 2, 0
for name, a in art.items():
    if x + a.width + 2 > 1024:
        x, y, row = 2, y + row + 6, 0
    places[name] = [x, y, *a.size]
    x, row = x + a.width + 6, max(row, a.height)
sheet = Image.new("RGBA", (1024, y + row + 2))
for name, a in art.items():
    sheet.paste(a, places[name][:2])
SET.mkdir(exist_ok=True)
sheet.save(SET / "lw-shared-light.webp", quality=90, method=6)
(SET / "Contents.json").write_text((SET.parent / "lw-shared-life.dataset/Contents.json").read_text().replace("life", "light"))
shared = HOME / "LivingWorlds/shared.json"
numbers = json.loads(shared.read_text())
numbers["light"] = {**places, "_": list(sheet.size)}
shared.write_text(json.dumps(numbers, separators=(",", ":")))
print(sheet.size, places)
