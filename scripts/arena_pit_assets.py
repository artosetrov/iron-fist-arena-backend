#!/usr/bin/env python3
"""Cuts the arena's living pit (Views/Arena/Pit) out of the Higgsfield masters.

    python3 scripts/arena_pit_assets.py <dir with bowl, cr1, cr2, props, hang, heap .png>

Writes four data assets to Assets.xcassets/ArenaPit and prints `PitAtlas` for
ArenaPitScene.swift. Jobs and prompts: docs/08_prompts/ARENA_PIT_PROMPTS.md.
Measures on the bowl are in its own units: 900 x 1600.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage as nd

OUT = Path(__file__).resolve().parent.parent / "Hexbound/Hexbound/Resources/Assets.xcassets/ArenaPit"
SRC = Path(sys.argv[1])
BOWL = (900, 1600)
ATLAS_W, GAP = 2048, 8


def key(name, screen):
    im = Image.open(SRC / f"{name}.png").convert("RGB")
    im = im.resize((im.width // 2, im.height // 2), Image.LANCZOS)
    a = np.asarray(im).astype(np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    excess = (np.minimum(r, b) - g) if screen == "magenta" else (g - np.maximum(r, b))
    alpha = 1 - np.clip((excess - 28) / 190, 0, 1)
    alpha[alpha < 0.06] = 0
    back = np.array([255, 0, 255] if screen == "magenta" else [0, 255, 0], np.float32)
    c = np.clip((a - (1 - alpha[..., None]) * back) / np.maximum(alpha[..., None], 0.12), 0, 255)
    if screen == "magenta":
        spill = np.clip(np.minimum(c[..., 0], c[..., 2]) - c[..., 1], 0, None) * (alpha < 0.98)
        c[..., 0] -= spill * 0.9
        c[..., 2] -= spill
    else:
        c[..., 1] = np.minimum(c[..., 1], np.maximum(c[..., 0], c[..., 2]) + 2)
    return np.dstack([c, alpha * 255]).clip(0, 255).astype(np.uint8)


def cells(rgba, cols, rows, names, height):
    h, w = rgba.shape[:2]
    lab, n = nd.label(nd.binary_dilation(rgba[..., 3] > 40, iterations=3))
    boxes, area = nd.find_objects(lab), np.bincount(lab.ravel())
    own = [[] for _ in names]
    for i in range(1, n + 1):
        if area[i] < 150:
            continue
        ys, xs = boxes[i - 1]
        row = min(rows - 1, int((ys.start + ys.stop) / 2 / h * rows))
        col = min(cols - 1, int((xs.start + xs.stop) / 2 / w * cols))
        own[row * cols + col].append(i)
    out = {}
    for name, parts in zip(names, own):
        mask = np.isin(lab, parts)
        ys, xs = np.where(mask)
        cut = np.s_[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
        piece = rgba[cut].copy()
        piece[..., 3] = piece[..., 3] * mask[cut]
        out[name] = fit(Image.fromarray(piece), height)
    return out


def fit(im, height):
    return im.resize((round(im.width * height / im.height), height), Image.LANCZOS)


def masks():
    skull = [(285, 610), (330, 600), (330, 650), (400, 665), (450, 660), (505, 665), (570, 640), (560, 600), (615, 620),
             (610, 690), (560, 735), (610, 780), (610, 1080), (290, 1080), (290, 780), (340, 740), (290, 690)]
    depth = Image.new("L", BOWL)
    d = ImageDraw.Draw(depth)
    for y in range(BOWL[1]):
        v = 0 if y < 330 else 0.32 + (y - 330) / 460 * 0.25 if y < 790 else 0.6 if y < 1060 else 0.6 + (y - 1060) / 540 * 0.4
        d.line([(0, y), (900, y)], fill=int(v * 255))
    d.polygon([(0, 0), (900, 0), (900, 265), (760, 330), (640, 385), (450, 400), (260, 385), (140, 330), (0, 265)], fill=0)
    d.polygon(skull, fill=153)
    crowd = Image.new("L", BOWL)
    d = ImageDraw.Draw(crowd)
    d.polygon([(0, 425), (140, 440), (200, 490), (330, 505), (450, 500), (570, 505), (700, 490), (760, 440), (900, 425),
               (900, 750), (610, 785), (590, 650), (310, 650), (290, 785), (0, 750)], fill=255)
    d.polygon(skull, fill=0)
    for x in (92, 812):
        d.ellipse((x - 55, 680, x + 55, 830), fill=0)
    fire = Image.new("L", BOWL)
    d = ImageDraw.Draw(fire)
    for x, y, r in [(92, 735, 48), (812, 735, 48), (312, 905, 20), (586, 905, 20), (238, 555, 14), (272, 558, 14),
                    (660, 548, 14), (232, 458, 13), (665, 458, 13)]:
        d.ellipse((x - r, y - r * 1.35, x + r, y + r * 0.55), fill=255)
    blur = lambda im, r: im.filter(ImageFilter.GaussianBlur(r))
    Image.merge("RGB", (blur(depth, 9), blur(crowd, 8), blur(fire, 6))).resize((450, 800)).save(folder("pit-mask") / "pit-mask.png")

    # The rail, the braziers and the skull: they stand in front of the first row.
    rail = Image.new("L", BOWL)
    d = ImageDraw.Draw(rail)
    d.polygon([(0, 752), (48, 752), (48, 778), (135, 778), (290, 792), (340, 740), (290, 690), (287, 620), (330, 604),
               (318, 640), (345, 668), (395, 680), (400, 662), (420, 676), (480, 676), (500, 662), (506, 680), (560, 665),
               (585, 640), (565, 604), (612, 625), (608, 690), (558, 735), (612, 792), (770, 778), (855, 778), (855, 752),
               (900, 752), (900, 960), (0, 960)], fill=255)
    for x in (92, 812):
        d.polygon([(x + a, y) for a, y in [(-42, 780), (-40, 740), (-22, 705), (0, 688), (22, 705), (38, 740), (42, 780)]], fill=255)
    rail.filter(ImageFilter.GaussianBlur(1)).save(folder("pit-rail") / "pit-rail.png")


def folder(name):
    path = OUT / f"{name}.dataset"
    path.mkdir(parents=True, exist_ok=True)
    return path


def describe(name, ext):
    (folder(name) / "Contents.json").write_text(json.dumps(
        {"data": [{"filename": f"{name}.{ext}", "idiom": "universal"}], "info": {"author": "xcode", "version": 1}}, indent=2) + "\n")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "Contents.json").write_text(json.dumps({"info": {"author": "xcode", "version": 1}}, indent=2) + "\n")
    Image.open(SRC / "bowl.png").convert("RGB").resize((1440, 2560), Image.LANCZOS).save(
        folder("pit-bowl") / "pit-bowl.webp", quality=86, method=6)
    masks()

    things = {}
    things.update(cells(key("cr1", "magenta"), 4, 2, [f"fan{i}" for i in range(8)], 372))
    things.update(cells(key("cr2", "magenta"), 4, 2, [f"fan{i}" for i in range(8, 16)], 372))
    things.update(cells(key("props", "green"), 4, 3, ["bone", "skull", "meat", "tomato", "eye", "ribs", "jaw", "fish",
                                                      "leg", "mug", "hand", "blood"], 150))
    hooks = cells(key("hang", "green"), 4, 1, ["ox", "cage", "skulls", "lamp"], 760)
    hooks.pop("lamp")
    things.update(hooks)
    heap = Image.fromarray(key("heap", "green"))
    heap = heap.crop((0, heap.getbbox()[1], heap.width, heap.height))
    things["heap"] = heap.resize((1640, round(heap.height * 1640 / heap.width)), Image.LANCZOS)

    # Shelves, tallest first.
    x = y = GAP
    shelf, rects = 0, {}
    for name, im in sorted(things.items(), key=lambda kv: -kv[1].height):
        if x + im.width + GAP > ATLAS_W:
            x, y, shelf = GAP, y + shelf + GAP, 0
        rects[name] = (x, y, im.width, im.height)
        x, shelf = x + im.width + GAP, max(shelf, im.height)
    size = (ATLAS_W, (y + shelf + GAP + 3) // 4 * 4)
    atlas = Image.new("RGBA", size)
    for name, im in things.items():
        atlas.paste(im, rects[name][:2])
    atlas.save(folder("pit-atlas") / "pit-atlas.webp", quality=88, method=6, exact=False)

    for name, ext in [("pit-bowl", "webp"), ("pit-mask", "png"), ("pit-rail", "png"), ("pit-atlas", "webp")]:
        describe(name, ext)
    print(f"static let size = SIMD2<Float>({size[0]}, {size[1]})")
    row = lambda n: "SIMD4(%d, %d, %d, %d)" % rects[n]
    print("fans:", ", ".join(row(f"fan{i}") for i in range(16)))
    for n in rects:
        if not n.startswith("fan"):
            print(f"{n}: {row(n)}")


main()
