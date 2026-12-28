#!/usr/bin/env python3
"""Packs whoever walks beyond the wall and what lies about there (`WorldFolk`, Hexbound).

usage: world_folk_assets.py <folder with the strips> <folder with the portraits>

Strips     <id>.webp (from the side), <id>-f / -b (front, back), the wagon's -df / -db
           (three-quarter): four frames in a row. f-<id>.webp: a find, shut and open.
Portraits  <id>.png, one figure on nothing, for the card.

Out: OpenWorld/world-folk.dataset (one page, holes and all) and its table, printed as
     Swift for `WorldFolkArt`; Folk/folk-<id>.dataset, the portraits at 3x. Data, not
     imagesets: as PNG in three sizes they were 6 MB of the app, so they are under one.

A figure is kept at PX pixels per world unit: the painting under it has 2.3, and at the
closest zoom a unit is about 5 pixels of the screen.
"""
import json
import sys
from pathlib import Path

from PIL import Image

STRIPS, PORTRAITS = Path(sys.argv[1]), Path(sys.argv[2])
CATALOG = Path(__file__).resolve().parent.parent / "Hexbound/Hexbound/Resources/Assets.xcassets/OpenWorld"
PX, SIDE, GAP = 3.0, 2048, 8
# World units from head to foot; the front and back strips stand a little taller or lower.
FOLK = {"dog": (31, 1.12), "leg": (35, 1), "dead": (59, 1), "stump": (44, 1.05), "miner": (52, 1), "pilgrim": (49, 1),
        "beetle": (27, 0.95), "thawed": (54, 1), "crab": (26, 1), "shadow": (74, 1), "cart": (79, 1), "shaving": (19, 1.15),
        "deep": (84, 1), "crow": (30, 0.8)}
FINDS = {"hand": 30, "husk": 39, "bag": 34, "jar": 31, "nest": 37, "ice": 32, "slag": 29, "box": 28, "ears": 29, "clam": 26}
PORTRAIT = (150, 164)  # pt, the most a figure takes on the card


def resized(picture: Image.Image, size: tuple[int, int]) -> Image.Image:
    # Pillow weighs the colours by the alpha itself for RGBa.
    return picture.convert("RGBa").resize(size, Image.LANCZOS).convert("RGBA")


def frames(name: str, count: int, tall: float) -> list[Image.Image]:
    strip = Image.open(STRIPS / f"{name}.webp").convert("RGBA")
    wide = strip.width / count
    height = round(tall * PX)
    width = round(wide * height / strip.height)
    return [resized(strip.crop((round(i * wide), 0, round((i + 1) * wide), strip.height)), (width, height)) for i in range(count)]


def data_set(name: str, save, ext: str, within: Path = CATALOG) -> int:
    folder = within / f"{name}.dataset"
    folder.mkdir(parents=True, exist_ok=True)
    file = folder / f"{name}.{ext}"
    save(file)
    info = {"data": [{"filename": file.name, "idiom": "universal"}], "info": {"author": "xcode", "version": 1}}
    (folder / "Contents.json").write_text(json.dumps(info, indent=2) + "\n")
    return file.stat().st_size


rows: list[tuple[str, list[Image.Image]]] = []
for name, (tall, turned) in FOLK.items():
    for view in ("", "-f", "-b", "-df", "-db"):
        if (STRIPS / f"{name}{view}.webp").exists():
            rows.append((name + view, frames(name + view, 4, tall * (1 if not view else 1.05 if len(view) == 3 else turned))))
for name, tall in FINDS.items():
    rows.append((f"f-{name}", frames(f"f-{name}", 2, tall)))
rows.sort(key=lambda row: -row[1][0].height)

# Shelves, tallest first; a strip never breaks, and a small one fills the end of an earlier shelf.
shelves: list[list[int]] = []  # where the next strip goes, the top, the height
places = {}
for name, cells in rows:
    wide, tall = sum(cell.width + GAP for cell in cells), cells[0].height
    shelf = next((s for s in shelves if s[0] + wide <= SIDE and s[2] >= tall), None)
    if shelf is None:
        shelf = [GAP, shelves[-1][1] + shelves[-1][2] + GAP if shelves else GAP, tall]
        shelves.append(shelf)
    places[name] = (shelf[0], shelf[1], cells[0].width, tall)
    shelf[0] += wide
page = Image.new("RGBA", (SIDE, (shelves[-1][1] + shelves[-1][2] + GAP + 15) // 16 * 16))
for name, cells in rows:
    x, y, wide, _ = places[name]
    for i, cell in enumerate(cells):
        page.paste(cell, (x + i * (wide + GAP), y))
size = data_set("world-folk", lambda file: page.save(file, quality=88, method=6), "webp")
print(f"// world-folk.webp: {size // 1024} KB")

print(f"static let page = CGSize(width: {page.width}, height: {page.height})")
print(f"static let gap: CGFloat = {GAP}")
print("static let strips: [String: CGRect] = [")
for name in sorted(places):
    x, y, w, h = places[name]
    print(f'    "{name}": CGRect(x: {x}, y: {y}, width: {w}, height: {h}),')
print("]")

group = CATALOG / "Folk"
group.mkdir(exist_ok=True)
(group / "Contents.json").write_text('{\n  "info" : {\n    "author" : "xcode",\n    "version" : 1\n  }\n}\n')
total = 0
for name in [*FOLK, *FINDS]:
    figure = Image.open(PORTRAITS / f"{name}.png").convert("RGBA")
    figure = figure.crop(figure.getchannel("A").point(lambda a: 255 if a > 12 else 0).getbbox())
    scale = min(PORTRAIT[0] / figure.width, PORTRAIT[1] / figure.height)
    size = (round(figure.width * scale * 3), round(figure.height * scale * 3))
    total += data_set(f"folk-{name}", lambda file: resized(figure, size).save(file, quality=88, method=6), "webp", group)
print(f"// portraits at 3x: {total // 1024} KB")
