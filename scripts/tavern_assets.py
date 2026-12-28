#!/usr/bin/env python3
"""Builds the tavern's art out of the painted originals (`TavernDetailView`, `PaintedPlace`).

    python3 scripts/tavern_assets.py <dir>

<dir> holds the paintings of docs/08_prompts/TAVERN_PANORAMA_PROMPTS.md under the names given
there. Needs numpy and opencv-python. Writes `Assets.xcassets/Tavern` and prints the places of
the cut pieces for `TavernMap`.

  tavern-hall       the panorama, people and things painted in
  tavern-parts      eyelids and moving hands: the colour, already multiplied by its alpha, on the
                    left, the alpha on the right (JPEG knows none)
  tavern-room-1…4   the hero's room for each chest, the mannequin in rags
  tavern-dress-1…4  the same mannequin in the four other sets, side by side
  tavern-thing-*    close-ups for the talk, `tavern-dress-<set>` the mannequin's
  bg-tavern         the bar, lit, for a card's backdrop
  npc-city-*-face   round faces for the row under the hall, cut from the portraits in the catalog
"""
import json
import sys
from pathlib import Path

import cv2
import numpy as np

SRC = Path(sys.argv[1])
ASSETS = Path(__file__).resolve().parent.parent / "Hexbound/Hexbound/Resources/Assets.xcassets"
OUT = ASSETS / "Tavern"
HALL = (4672, 3504)     # the units of `TavernMap`
ROOM = (1530, 2720)
TALL = 2048             # both, in pixels
SETS = ["sand", "city", "rot", "frost", "eclipse"]


def load(name):
    picture = cv2.imread(str(SRC / f"{name}.png"), cv2.IMREAD_COLOR)
    assert picture is not None, f"no {name}.png"
    return picture


# MARK: Inpainted patches

def grown(mask, side):
    return cv2.dilate(mask, np.ones((side, side), np.uint8)) if side else mask


def shape(side, origin, rects=(), polygon=None):
    mask = np.zeros((side, side), np.uint8)
    for x0, y0, x1, y1 in rects:
        cv2.rectangle(mask, (x0 - origin[0], y0 - origin[1]), (x1 - origin[0], y1 - origin[1]), 255, -1)
    if polygon:
        cv2.fillPoly(mask, [np.array(polygon, np.int32) - np.array(origin)], 255)
    return mask


def matched(patch, old, ring):
    """The patch with its colours brought to the painting's, measured on a ring around it."""
    gain = (old[ring].mean(0) + 1.0) / (patch[ring].mean(0) + 1.0)
    return np.clip(patch * gain, 0, 255).astype(np.uint8)


def lay(over, under, alpha):
    a = alpha.astype(np.float32)[..., None] / 255
    return np.clip(over * a + under * (1 - a) + 0.5, 0, 255).astype(np.uint8)


def paste(painting, name, origin, side, mask, ring=15, grow=5, soft=3.0):
    x, y = origin
    old = painting[y:y + side, x:x + side]
    patch = cv2.resize(load(name), (side, side), interpolation=cv2.INTER_LANCZOS4)
    around = (grown(mask, ring) > 127) & (mask <= 127)
    alpha = cv2.GaussianBlur(grown(mask, grow), (0, 0), soft)
    painting[y:y + side, x:x + side] = lay(matched(patch, old, around), old, alpha)


def cut(picture, alpha, origin):
    """A piece with its alpha, trimmed, and where it lies in the painting."""
    ys, xs = np.where(alpha > 0)
    x0, y0, x1, y1 = xs.min(), ys.min(), xs.max() + 1, ys.max() + 1
    box = [int(origin[0] + x0), int(origin[1] + y0), int(x1 - x0), int(y1 - y0)]
    return np.dstack([picture, alpha])[y0:y1, x0:x1], box


def paint_hall():
    hall = load("hall")
    # Osric lost a leg: the painter had given him two.
    leg = [(3625, 2745), (3862, 2728), (3872, 2800), (3872, 2950), (3855, 3050), (3855, 3140), (3700, 3152),
           (3578, 3136), (3592, 3060), (3645, 3000), (3632, 2900)]
    paste(hall, "osric-leg", (3420, 2420), 800, grown(shape(800, (3420, 2420), polygon=leg), 10), ring=21, grow=0)
    whole = hall.copy()
    paste(hall, "candle", (1928, 1800), 256, shape(256, (1928, 1800), [(2037, 1895, 2090, 2046)]), ring=13, grow=0, soft=2.5)

    pieces = {}
    hands = {
        "grotmund-hand": ((1600, 1750), 384, "plate-grotmund",
                          [(1765, 1878), (1847, 1870), (1860, 1940), (1857, 2010), (1842, 2068), (1773, 2072), (1750, 2000), (1745, 1930)]),
        "osric-arm": ((3640, 1940), 520, "plate-osric",
                      [(3700, 1988), (3882, 1982), (3922, 2058), (3992, 2098), (4072, 2148), (4092, 2290), (4062, 2392), (3990, 2412),
                       (3948, 2340), (3878, 2312), (3712, 2292), (3692, 2150)]),
    }
    for name, (origin, side, plate, polygon) in hands.items():
        x, y = origin
        old = whole[y:y + side, x:x + side]
        core = shape(side, origin, polygon=polygon)
        clean = cv2.resize(load(plate), (side, side), interpolation=cv2.INTER_LANCZOS4)
        clean = matched(clean, old, (grown(core, 25) > 127) & (grown(core, 9) <= 127))
        hall[y:y + side, x:x + side] = lay(clean, hall[y:y + side, x:x + side], cv2.GaussianBlur(grown(core, 7), (0, 0), 2))
        pieces[name] = cut(old, cv2.GaussianBlur(grown(core, 5), (0, 0), 1.2), origin)

    thief = [(900, 2110), (1330, 2110), (1330, 2470), (1290, 2470), (1290, 2770), (920, 2770), (920, 2470), (880, 2470)]
    paste(hall, "thief-and-rat", (520, 1900), 900, shape(900, (520, 1900), [(785, 1965, 975, 2105)], thief))
    mort = [(90, 2110), (625, 2110), (625, 3020), (90, 3020)]
    paste(hall, "mort", (0, 2000), 1000, shape(1000, (0, 2000), [(630, 2200, 830, 2425)], mort))
    paste(hall, "portrait-and-tapestry", (0, 100), 1100, shape(1100, (0, 100), [(50, 160, 390, 1030), (555, 185, 985, 770)]))
    paste(hall, "chalk-hand", (1300, 330), 820, shape(820, (1300, 330), [(1440, 470, 1755, 905)]))

    eyes = {"gretta": ((2427, 1973), (2505, 2085, 2605, 2118)), "thorgul": ((3177, 1858), (3248, 1968, 3362, 2004)),
            "osric": ((4062, 1971), (4128, 2080, 4252, 2118)), "thief": ((1037, 2103), (1133, 2219, 1198, 2243)),
            "mort": ((236, 2200), (330, 2315, 398, 2341))}
    for name, (origin, (x0, y0, x1, y1)) in eyes.items():
        x, y = origin
        old = hall[y:y + 256, x:x + 256]
        lids = shape(256, origin, [(x0 - 9, y0 - 9, x1 + 9, y1 + 9)])
        shut = cv2.resize(load(f"blink-{name}"), (256, 256), interpolation=cv2.INTER_LANCZOS4)
        shut = matched(shut, old, (grown(lids, 15) > 127) & (lids <= 127))
        pieces[f"{name}-lids"] = cut(shut, cv2.GaussianBlur(lids, (0, 0), 3), origin)
    return hall, pieces


# MARK: Writing

INFO = {"author": "xcode", "version": 1}


def write(folder, contents):
    (folder / "Contents.json").write_text(json.dumps({**contents, "info": INFO}, indent=2) + "\n")


def data_set(name, picture, quality, chroma=cv2.IMWRITE_JPEG_SAMPLING_FACTOR_420):
    folder = OUT / f"{name}.dataset"
    folder.mkdir(parents=True, exist_ok=True)
    file = folder / f"{name}.jpg"
    cv2.imwrite(str(file), picture, [cv2.IMWRITE_JPEG_QUALITY, quality, cv2.IMWRITE_JPEG_SAMPLING_FACTOR, chroma])
    write(folder, {"data": [{"filename": file.name, "idiom": "universal"}]})
    print(f"// {file.name}: {picture.shape[1]} x {picture.shape[0]}, {file.stat().st_size // 1024} KB")


def image_set(name, picture, height, root=OUT, quality=86):
    """`height`: pixels of the @3x copy, never more than the painting has."""
    folder = root / f"{name}.imageset"
    folder.mkdir(parents=True, exist_ok=True)
    height = min(height, picture.shape[0])
    images = []
    for scale in (1, 2, 3):
        tall = round(height * scale / 3)
        small = cv2.resize(picture, (round(picture.shape[1] * tall / picture.shape[0]), tall), interpolation=cv2.INTER_AREA)
        file = f"{name}{'' if scale == 1 else f'@{scale}x'}.jpg"
        cv2.imwrite(str(folder / file), small, [cv2.IMWRITE_JPEG_QUALITY, quality])
        images.append({"filename": file, "idiom": "universal", "scale": f"{scale}x"})
    write(folder, {"images": images})


def scaled(picture, factor):
    return cv2.resize(picture, None, fx=factor, fy=factor, interpolation=cv2.INTER_AREA)


# MARK: The hall

OUT.mkdir(parents=True, exist_ok=True)
write(OUT, {})
hall, pieces = paint_hall()
small = scaled(hall, TALL / HALL[1])
data_set("tavern-hall", small, 87)

GAP, side = 8, 512
page = np.zeros((336, side, 4), np.uint8)
x, y, row = GAP, GAP, 0
print("// piece: place in the painting (x, y, width, height), place in the page of", side, "x", page.shape[0])
for name, (piece, box) in sorted(pieces.items(), key=lambda item: -item[1][0].shape[0]):
    # Premultiplied before it is made smaller, or a dark rim creeps in.
    picture = piece.astype(np.float32)
    picture[..., :3] *= picture[..., 3:] / 255
    picture = cv2.resize(picture, None, fx=TALL / HALL[1], fy=TALL / HALL[1], interpolation=cv2.INTER_AREA)
    h, w = picture.shape[:2]
    if x + w + GAP > side:
        x, y, row = GAP, y + row + GAP, 0
    page[y:y + h, x:x + w] = np.clip(picture + 0.5, 0, 255).astype(np.uint8)
    print(f"// {name}: {box}, ({x}, {y}, {w}, {h})")
    x, row = x + w + GAP, max(row, h)
assert y + row <= page.shape[0], y + row
data_set("tavern-parts", np.hstack([page[..., :3], cv2.merge([page[..., 3]] * 3)]), 94, cv2.IMWRITE_JPEG_SAMPLING_FACTOR_444)

THINGS = {
    "mug": (1230, 1200, 1680, 1540), "ledger": (1370, 1950, 1740, 2200), "basin": (2010, 1370, 2340, 1800),
    "barrels": (2310, 1490, 2950, 2040), "vials": (2040, 1840, 2420, 2110), "slab": (2020, 2360, 3660, 3220),
    "shards": (2330, 2330, 2930, 2660), "gold": (2900, 2240, 3400, 2560), "door": (2010, 660, 2430, 1300),
    "box": (20, 2700, 320, 2960), "helm": (590, 2220, 870, 2450), "portrait": (560, 190, 990, 790),
    "tapestry": (40, 140, 400, 1050), "chalk-hand": (1420, 450, 1780, 930),
}
for name, (x0, y0, x1, y1) in THINGS.items():
    image_set(f"tavern-thing-{name}", hall[y0:y1, x0:x1], 540)

# The bar as the lights show it, for a card.
units = np.stack(np.meshgrid(np.arange(small.shape[1]), np.arange(small.shape[0])), -1).astype(np.float32) * (HALL[1] / TALL)
light = np.ones((*small.shape[:2], 3), np.float32) * (np.array([138, 104, 96], np.float32) / 255)
for cx, cy, r, colour, strength, fall in [(3200, 800, 1700, (160, 214, 255), 0.7, 1.3), (3930, 1980, 1900, (96, 172, 255), 1, 1.4),
                                          (2795, 2290, 900, (120, 200, 255), 0.85, 1.5), (3272, 1840, 650, (140, 205, 255), 0.7, 1.5),
                                          (2066, 1981, 1350, (130, 200, 255), 0.85, 1.5), (1120, 2330, 950, (140, 190, 235), 0.5, 1.3)]:
    away = np.clip(1 - np.linalg.norm(units - (cx, cy), axis=-1) / r, 0, 1) ** fall * strength
    light = 1 - (1 - light) * (1 - away[..., None] * np.array(colour, np.float32) / 255)
left = round(1230 * TALL / HALL[1])
bar = np.clip(small * light, 0, 255).astype(np.uint8)[:, left:left + round(TALL * 9 / 16)]
folder = ASSETS / "bg-tavern.imageset"
for old in folder.glob("*.jpg"):
    old.unlink()
cv2.imwrite(str(folder / "bg-tavern.jpg"), cv2.resize(bar, (810, 1440), interpolation=cv2.INTER_AREA), [cv2.IMWRITE_JPEG_QUALITY, 84])
write(folder, {"images": [{"filename": "bg-tavern.jpg", "idiom": "universal"}]})

# MARK: The rooms

# Where the painter touched the four other mannequins, with a margin.
DRESS = {1: (78, 956, 774, 2370), 2: (216, 1016, 884, 2004), 3: (146, 1008, 806, 2200), 4: (466, 1148, 994, 1934)}
for tier, (x0, y0, x1, y1) in DRESS.items():
    data_set(f"tavern-room-{tier}", scaled(load(f"room-{tier}-sand"), TALL / ROOM[1]), 86)
    others = [scaled(load(f"room-{tier}-{key}")[y0:y1, x0:x1], TALL / ROOM[1]) for key in SETS[1:]]
    data_set(f"tavern-dress-{tier}", np.hstack(others), 86)
for key in SETS:
    image_set(f"tavern-dress-{key}", load(f"room-1-{key}")[990:2340, 110:740], 720)

# MARK: Faces

FACES = {"knight": (0.19, 0.0, 0.42), "thief": (0.36, 0.0, 0.48)}   # left, top, side: shares of the portrait's width
for name, (left, top, side) in FACES.items():
    portrait = cv2.imread(str(ASSETS / f"NPC/npc-city-{name}.imageset/npc-city-{name}@3x.png"), cv2.IMREAD_UNCHANGED)
    if portrait.ndim < 3 or portrait.shape[2] == 3:
        raise SystemExit(f"npc-city-{name}: no alpha")
    wide = portrait.shape[1]
    x, y, span = round(left * wide), round(top * wide), round(side * wide)
    # Smaller with its colour multiplied by the alpha, or the empty pixels bleed in.
    face = portrait[y:y + span, x:x + span].astype(np.float32)
    face[..., :3] *= face[..., 3:] / 255
    folder = ASSETS / f"NPC/npc-city-{name}-face.imageset"
    folder.mkdir(parents=True, exist_ok=True)
    images = []
    for scale in (1, 2, 3):
        small = cv2.resize(face, (64 * scale, 64 * scale), interpolation=cv2.INTER_AREA)
        small[..., :3] *= 255 / np.maximum(small[..., 3:], 1)
        file = f"npc-city-{name}-face{'' if scale == 1 else f'@{scale}x'}.png"
        cv2.imwrite(str(folder / file), np.clip(small + 0.5, 0, 255).astype(np.uint8))
        images.append({"filename": file, "idiom": "universal", "scale": f"{scale}x"})
    write(folder, {"images": images})
