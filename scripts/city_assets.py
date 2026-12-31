#!/usr/bin/env python3
"""Packs the living city's art for `CityRenderer` (Hexbound).

usage: city_assets.py <folder with the cut pictures>

In:  city.jpg, cmask.png, crel.png, far.png, moon.png, cloud1-5.png, a-cage.png, and the
     walkers' steps w-<id>-<view>-<n>.png with w-<id>-<view>.json (`city_walker_frames.py`).
Out: Assets.xcassets/LivingCity/*.dataset and the atlas table for City.metal's
     sprites (printed; paste it into `CityAtlas`, and the page's size into `atlasSize`
     of City.metal: the two change together).

Only what lies in the folder is packed again: the painting, its mask and relief need
city.jpg, cmask.png and crel.png, the horizon far.png. The atlas is always packed whole.

Pictures with holes are stored twice in one JPEG: the colour, already multiplied
by the alpha, then the alpha as grey. No PNG loader can premultiply them again,
and they are a fifth of the size.
"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageChops

SRC = Path(sys.argv[1])
OUT = Path(__file__).resolve().parent.parent / "Hexbound/Hexbound/Resources/Assets.xcassets/LivingCity"
SIDE, GAP = 2048, 8
WALKERS = ("doctor", "thief", "rat", "knight", "digger", "butcher", "cultist")


def data_set(name: str, ext: str, save) -> None:
    folder = OUT / f"{name}.dataset"
    folder.mkdir(parents=True, exist_ok=True)
    file = folder / f"{name}.{ext}"
    save(file)
    info = {"data": [{"filename": file.name, "idiom": "universal"}], "info": {"author": "xcode", "version": 1}}
    (folder / "Contents.json").write_text(json.dumps(info, indent=2) + "\n")
    print(f"// {file.name}: {file.stat().st_size // 1024} KB")


def split(picture: Image.Image) -> tuple[Image.Image, Image.Image]:
    alpha = picture.getchannel("A").convert("RGB")
    return ImageChops.multiply(picture.convert("RGB"), alpha), alpha


OUT.mkdir(parents=True, exist_ok=True)
(OUT / "Contents.json").write_text('{\n  "info" : {\n    "author" : "xcode",\n    "version" : 1\n  }\n}\n')
for name, source, ext in [("city-map", "city.jpg", "jpg"), ("city-mask", "cmask.png", "png"), ("city-relief", "crel.png", "png")]:
    if (SRC / source).exists():
        data_set(name, ext, lambda file, source=source: file.write_bytes((SRC / source).read_bytes()))

if (SRC / "far.png").exists():
    far = Image.open(SRC / "far.png").convert("RGBA")
    color, alpha = split(far)
    sheet = Image.new("RGB", (far.width, far.height * 2))
    sheet.paste(color, (0, 0))
    sheet.paste(alpha, (0, far.height))
    data_set("city-horizon", "jpg", lambda file: sheet.save(file, quality=90, subsampling=0))

# The atlas: the sky's things and the cage one by one, then every walker's steps.
single = ["moon"] + [f"cloud{i}" for i in range(1, 6)] + ["a-cage"]
steps: dict[str, list[dict]] = {}
for who in WALKERS:
    for view in "sfb":
        table = SRC / f"w-{who}-{view}.json"
        if table.exists():
            steps[f"{who}-{view}"] = json.loads(table.read_text())
pictures = {name: Image.open(SRC / f"{name}.png").convert("RGBA") for name in single}
for rows in steps.values():
    for row in rows:
        pictures[row["file"]] = Image.open(SRC / row["file"]).convert("RGBA")

# A skyline, the tallest first: each picture goes where it comes to lie highest, so the
# steps fill the room beside the moon instead of leaving it empty.
place: dict[str, tuple[int, int]] = {}
skyline = [GAP] * SIDE  # the first free row of every column
for name in sorted(pictures, key=lambda name: (-pictures[name].height, -pictures[name].width, name)):
    wide = pictures[name].width + GAP
    best = None
    for x in range(GAP, SIDE - wide + 1, 4):
        top = max(skyline[x:x + wide])
        if best is None or top < best[1]:
            best = (x, top)
    assert best, name
    place[name] = best
    skyline[best[0]:best[0] + wide] = [best[1] + pictures[name].height + GAP] * wide
tall = (max(skyline) + 15) // 16 * 16
page = Image.new("RGBA", (SIDE, tall))
for name, at in place.items():
    page.paste(pictures[name], at)


def box(name: str) -> str:
    return f"SIMD4({place[name][0]}, {place[name][1]}, {pictures[name].width}, {pictures[name].height})"


print(f"// City.metal: constant float2 atlasSize = float2({SIDE * 2}, {tall});")
print(f"    static let moon = SIMD4<Float>{box('moon').removeprefix('SIMD4')}")
print("    static let clouds: [SIMD4<Float>] = [" + ", ".join(box(f"cloud{i}") for i in range(1, 6)) + "]")
print(f"    static let cage = SIMD4<Float>{box('a-cage').removeprefix('SIMD4')}")
print("    static let steps: [String: [CityStep]] = [")
for name, rows in steps.items():
    cells = ", ".join(f"CityStep({box(r['file']).removeprefix('SIMD4(').removesuffix(')')}, {r['middle']}, {r['foot']})" for r in rows)
    print(f'        "{name}": [{cells}],')
print("    ]")

color, alpha = split(page)
sheet = Image.new("RGB", (SIDE * 2, tall))
sheet.paste(color, (0, 0))
sheet.paste(alpha, (SIDE, 0))
data_set("city-atlas", "jpg", lambda file: sheet.save(file, quality=93, subsampling=0))
