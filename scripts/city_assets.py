#!/usr/bin/env python3
"""Packs the living city's art for `CityRenderer` (Hexbound).

usage: city_assets.py <folder with the cut pictures>

In:  city.jpg, cmask.png, crel.png, far.png, moon.png, cloud1-5.png, a-<name>.png
Out: Assets.xcassets/LivingCity/*.dataset and the atlas table for City.metal's
     sprites (printed; paste it into `CityAtlas`).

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
SIDE, TALL, GAP = 1024, 1408, 16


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
    data_set(name, ext, lambda file, source=source: file.write_bytes((SRC / source).read_bytes()))

far = Image.open(SRC / "far.png").convert("RGBA")
color, alpha = split(far)
sheet = Image.new("RGB", (far.width, far.height * 2))
sheet.paste(color, (0, 0))
sheet.paste(alpha, (0, far.height))
data_set("city-horizon", "jpg", lambda file: sheet.save(file, quality=90, subsampling=0))

names = ["moon"] + [f"cloud{i}" for i in range(1, 6)] + [f"a-{n}" for n in
         ("doctor", "thief", "rat", "knight", "digger", "butcher", "cultist", "cage")]
page = Image.new("RGBA", (SIDE, TALL))
x, y, row = GAP, GAP, 0
print("// name: x, y, width, height in a page of", SIDE, "x", TALL)
for name in names:
    picture = Image.open(SRC / f"{name}.png").convert("RGBA")
    if x + picture.width + GAP > SIDE:
        x, y, row = GAP, y + row + GAP, 0
    page.paste(picture, (x, y))
    print(f'"{name.removeprefix("a-")}": SIMD4({x}, {y}, {picture.width}, {picture.height}),')
    x += picture.width + GAP
    row = max(row, picture.height)
assert y + row <= TALL, y + row
color, alpha = split(page)
sheet = Image.new("RGB", (SIDE * 2, TALL))
sheet.paste(color, (0, 0))
sheet.paste(alpha, (SIDE, 0))
data_set("city-atlas", "jpg", lambda file: sheet.save(file, quality=93, subsampling=0))
