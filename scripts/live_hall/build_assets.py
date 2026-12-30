#!/usr/bin/env python3
"""build_assets.py — the art of the live duel's hall, cut for the app.

The hall (Hexbound/Hexbound/Views/Combat/Dice/LiveDuelHall.swift) is the cellar
where a fighter waits for a living rival and He Who Remembers breaks the wall.
Its paintings were made for the prototype "Skargath: ожидание живого соперника"
(2026-12-29) and are taken from it unchanged; this script only cuts them into
what SwiftUI can lay out without a shader:

  wall, hole, titan            as they are (datasets, WebP)
  titan-eyes                   the eyeballs alone: they shine before the body is lit
  titan-irises                 the fifteen irises, each where its eye is
  titan-lids-1…3               the shut lids in three groups, so the eyes open in turn
  stones + stones-map          the wall's stones that fly at the screen, and where each sat
  finger-1…4, flame-1…4        one picture each (the flames tinted, as the prototype tints them)
  dust, blood                  as they are

The layers of the titan's face (eyes, irises, lids) are all cut to one box of
the titan's picture, `FACE` below; `LiveHallArt.face` in the app is the same box.
So the app stacks them in one frame and lines up nothing else.

Numbers below are the prototype's shader's own (`FS` in its index.html): the
wall is 900 x 1600 units, the stage shows units 82…818 across 402 points
(0.54625 pt a unit), the titan's picture covers (130.137, 41.096) + (660.27 x
684.93) of its own space.

usage: python3 scripts/live_hall/build_assets.py <folder with the prototype's a/ files>
Needs Pillow. Re-running gives the same bytes: nothing here is random.
"""
from __future__ import annotations

import json
import math
import shutil
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw

REPO = Path(__file__).resolve().parents[2]
OUT = REPO / "Hexbound/Hexbound/Resources/Assets.xcassets/LiveHall"

UNIT_PT = 0.54625          # points per unit of the wall
LEFT_UNIT = 82.0           # the wall unit at the stage's left edge
TITAN_ORIGIN = (130.137, 41.096)
TITAN_SIZE = (660.27, 684.93)
# The lids' picture in the titan's space: q = (p * 1.946667 - (640, 440)) / (460, 360).
LIDS_ORIGIN = (640 / 1.946667, 440 / 1.946667)
LIDS_SIZE = (460 / 1.946667, 360 / 1.946667)
# Each eye: centre in the titan's space, and its radius (how far its iris travels).
EYES = [
    (399.33, 293.37, 10.84), (469.93, 290.9, 11.87), (441.28, 335.35, 13.36), (378.5, 351.98, 9.81),
    (495.56, 352.85, 11.1), (415.62, 376.64, 10.32), (509.89, 312.05, 6.19), (468.74, 379.98, 6.97),
    (384.64, 396.28, 6.71), (359.52, 318.34, 8.52), (444.59, 394.13, 3.1), (515.36, 387.99, 3.61),
    (478.75, 322.54, 4.39), (438.79, 273.74, 4.39), (453.26, 367.32, 2.58),
]
# The box of the titan's picture (964 x 1000) every layer of his face is cut to: x, y, width, height.
FACE = (276, 256, 376, 304)
# An iris tile as drawn with the pupil at rest: 2 * 15.2 / 0.72 units.
IRIS_UNITS = 2 * 15.2 / 0.72
# The hole's middle and reach on the wall, in units: where the stones are cut.
HOLE = (445.0, 655.0, 225.0, 285.0)
STONES = 26


def write(path: Path, data: bytes) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)


def contents(path: Path, body: dict) -> None:
    write(path, (json.dumps({**body, "info": {"author": "xcode", "version": 1}}, indent=2) + "\n").encode())


def dataset(name: str, file: str, save) -> None:
    folder = OUT / f"{name}.dataset"
    folder.mkdir(parents=True, exist_ok=True)
    save(folder / file)
    contents(folder / "Contents.json", {"data": [{"filename": file, "idiom": "universal"}]})


def webp(image: Image.Image, lossless: bool = False):
    def save(path: Path) -> None:
        image.save(path, "WEBP", lossless=lossless, quality=92, method=6)
    return save


def imageset(name: str, image: Image.Image, points: tuple[float, float]) -> None:
    """One picture at 1x, 2x and 3x of `points`. PNG, palette where it costs nothing to see."""
    folder = OUT / f"{name}.imageset"
    folder.mkdir(parents=True, exist_ok=True)
    images = []
    for scale in (1, 2, 3):
        size = (max(1, round(points[0] * scale)), max(1, round(points[1] * scale)))
        file = f"{name}{'' if scale == 1 else f'@{scale}x'}.png"
        image.resize(size, Image.LANCZOS).save(folder / file, "PNG", optimize=True)
        images.append({"filename": file, "idiom": "universal", "scale": f"{scale}x"})
    contents(folder / "Contents.json", {"images": images})


def titan_layers(src: Path) -> None:
    titan = Image.open(src / "titan.webp").convert("RGBA")
    lids = Image.open(src / "lids.webp").convert("RGBA")
    lidmap = Image.open(src / "lidmap.webp").convert("RGB")
    irises = Image.open(src / "irises.webp").convert("RGBA")
    px = titan.width / TITAN_SIZE[0]  # pixels of the titan's picture per unit of its space
    to_px = lambda x, y: ((x - TITAN_ORIGIN[0]) * px, (y - TITAN_ORIGIN[1]) * px)

    dataset("live-hall-titan", "live-hall-titan.webp", lambda path: shutil.copyfile(src / "titan.webp", path))

    # The lids on the titan's canvas.
    box = (*map(round, to_px(*LIDS_ORIGIN)), round(LIDS_SIZE[0] * px), round(LIDS_SIZE[1] * px))
    small = lids.resize(box[2:], Image.LANCZOS)
    phase = lidmap.resize(box[2:], Image.NEAREST).split()[2]  # blue: one value an eye
    empty = Image.new("RGBA", titan.size, (0, 0, 0, 0))
    face = lambda layer: layer.crop((FACE[0], FACE[1], FACE[0] + FACE[2], FACE[1] + FACE[3]))

    # The eyeballs: the titan itself wherever a lid lies.
    mask = Image.new("L", titan.size, 0)
    mask.paste(small.split()[3], box[:2])
    eyes = empty.copy()
    eyes.paste(titan, (0, 0), ImageChops.multiply(mask, titan.split()[3]))
    dataset("live-hall-titan-eyes", "live-hall-titan-eyes.webp", webp(face(eyes)))

    # The lids in three groups by the map's blue: the eyes of a group open together.
    for group, (low, high) in enumerate([(0, 85), (85, 170), (170, 256)], start=1):
        chosen = phase.point(lambda v, low=low, high=high: 255 if low <= v < high else 0)
        part = small.copy()
        part.putalpha(ImageChops.multiply(small.split()[3], chosen))
        layer = empty.copy()
        layer.paste(part, box[:2], part)
        dataset(f"live-hall-titan-lids-{group}", f"live-hall-titan-lids-{group}.webp", webp(face(layer)))

    # The irises, each on its eye.
    tile = irises.height
    side = round(IRIS_UNITS * px)
    layer = empty.copy()
    for index, (x, y, _) in enumerate(EYES):
        iris = irises.crop((index * tile, 0, (index + 1) * tile, tile)).resize((side, side), Image.LANCZOS)
        cx, cy = to_px(x, y)
        layer.alpha_composite(iris, (round(cx - side / 2), round(cy - side / 2)))
    dataset("live-hall-titan-irises", "live-hall-titan-irises.webp", webp(face(layer)))


def lcg(seed: int):
    state = seed
    def step() -> float:
        nonlocal state
        state = (state * 16807) % 2147483647
        return state / 2147483647
    return step


def cut(polygon: list[tuple[float, float]], a: tuple[float, float], b: tuple[float, float]) -> list[tuple[float, float]]:
    """The part of `polygon` nearer to `a` than to `b`."""
    mx, my, nx, ny = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2, b[0] - a[0], b[1] - a[1]
    side = lambda v: (v[0] - mx) * nx + (v[1] - my) * ny
    out: list[tuple[float, float]] = []
    for i, v in enumerate(polygon):
        u = polygon[(i + 1) % len(polygon)]
        sv, su = side(v), side(u)
        if sv <= 0:
            out.append(v)
        if sv * su < 0:
            k = sv / (sv - su)
            out.append((v[0] + (u[0] - v[0]) * k, v[1] + (u[1] - v[1]) * k))
    return out


def stones(src: Path) -> None:
    """The wall inside the hole, broken into stones: one atlas and where each stone sat and flies."""
    wall = Image.open(src / "wall.webp").convert("RGB")
    px = wall.width / 900  # pixels per unit
    rn = lcg(7)
    cx, cy, rx, ry = HOLE
    seeds = []
    for _ in range(STONES):
        angle, reach = rn() * math.tau, math.sqrt(rn())
        seeds.append((cx + math.cos(angle) * reach * rx, cy + math.sin(angle) * reach * ry))

    pieces = []
    for seed in seeds:
        cell = [(cx + math.cos(i / 22 * math.tau) * rx * 1.11 * (1 + 0.07 * math.sin(i * 5.1)),
                 cy + math.sin(i / 22 * math.tau) * ry * 1.08 * (1 + 0.07 * math.sin(i * 5.1))) for i in range(22)]
        for other in seeds:
            if other is not seed and len(cell) >= 3:
                cell = cut(cell, seed, other)
        if len(cell) < 3:
            continue
        xs, ys = [v[0] for v in cell], [v[1] for v in cell]
        x0, y0 = min(xs) - 6, min(ys) - 6
        w, h = max(xs) - x0 + 18, max(ys) - y0 + 18
        size = (math.ceil(w * px), math.ceil(h * px))
        local = lambda d: [((v[0] - x0 + d) * px, (v[1] - y0 + d) * px) for v in cell]
        piece = Image.new("RGBA", size, (0, 0, 0, 0))
        draw = ImageDraw.Draw(piece)
        # Its thickness: the cut side, seen from below and to the right.
        depth = 9.0
        while depth > 0:
            draw.polygon(local(depth), fill=(10, 9, 12, 255) if depth > 7 else (59, 52, 45, 255))
            depth -= 1.5
        # Its face: the wall's own paint, a shade darker (it is in the air, not in the torchlight).
        face = wall.crop((round(x0 * px), round(y0 * px), round(x0 * px) + size[0], round(y0 * px) + size[1])).convert("RGBA")
        face = Image.blend(face, Image.new("RGBA", size, (10, 12, 24, 255)), 0.4)
        shape = Image.new("L", size, 0)
        ImageDraw.Draw(shape).polygon(local(0), fill=255)
        piece.paste(face, (0, 0), shape)
        draw.line(local(0) + local(0)[:1], fill=(12, 11, 14, 255), width=round(3 * px), joint="curve")

        x, y = (seed[0] - LEFT_UNIT) * UNIT_PT, seed[1] * UNIT_PT
        dx, dy = x - 198, y - 350
        big = math.hypot(dx, dy) < 62
        pieces.append({
            "image": piece,
            "x": round(x, 2), "y": round(y, 2),
            "ox": round((seed[0] - x0) * UNIT_PT, 2), "oy": round((seed[1] - y0) * UNIT_PT, 2),
            "w": round(w * UNIT_PT, 2), "h": round(h * UNIT_PT, 2),
            "vx": round(dx * (1.6 + rn() * 2.4) + (rn() - 0.5) * 90, 2),
            "vy": round(dy * 1.7 - 150 - rn() * 230, 2),
            "vz": round(2.2 + rn() * 2.6 if big else 0.3 + rn() * 1.5, 3),
            "spin": round((rn() - 0.5) * 9, 3),
            "turn": round(2 + rn() * 7, 3),
        })

    # Shelves, left to right.
    width, x, y, shelf = 1024, 0, 0, 0
    for piece in pieces:
        image = piece["image"]
        if x + image.width > width:
            x, y, shelf = 0, y + shelf + 2, 0
        piece["ax"], piece["ay"], piece["aw"], piece["ah"] = x, y, image.width, image.height
        x += image.width + 2
        shelf = max(shelf, image.height)
    atlas = Image.new("RGBA", (width, y + shelf), (0, 0, 0, 0))
    for piece in pieces:
        atlas.paste(piece.pop("image"), (piece["ax"], piece["ay"]))
    dataset("live-hall-stones", "live-hall-stones.webp", webp(atlas))
    dataset("live-hall-stones-map", "live-hall-stones-map.json",
            lambda path: path.write_text(json.dumps(pieces, separators=(",", ":")) + "\n"))


def flames(src: Path) -> None:
    """Four frames, lit: the prototype's own tint (`tint()`), a multiply by a fire's gradient."""
    sheet = Image.open(src / "flame.webp").convert("RGBA")
    stops = [(0.0, (0xE2, 0x53, 0x1C)), (0.55, (0xFF, 0x9A, 0x2B)), (1.0, (0xFF, 0xE0, 0x8A))]
    def colour(t: float) -> tuple[int, int, int]:
        for (t0, c0), (t1, c1) in zip(stops, stops[1:]):
            if t <= t1:
                k = (t - t0) / (t1 - t0)
                return tuple(round(c0[i] + (c1[i] - c0[i]) * k) for i in range(3))
        return stops[-1][1]
    ramp = Image.new("RGB", sheet.size)
    for row in range(sheet.height):
        t = min(1.0, max(0.0, (row - 20) / (sheet.height - 20)))
        ImageDraw.Draw(ramp).line([(0, row), (sheet.width, row)], fill=colour(t))
    lit = ImageChops.multiply(sheet.convert("RGB"), ramp).convert("RGBA")
    lit.putalpha(sheet.split()[3])
    for frame in range(4):
        imageset(f"live-hall-flame-{frame + 1}", lit.crop((frame * 120, 0, frame * 120 + 118, 232)), (38, 74))


def main() -> None:
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    src = Path(sys.argv[1])
    contents(OUT / "Contents.json", {})
    # The paintings go in byte for byte: encoding a lossy picture again only costs it.
    for name in ("wall", "hole"):
        dataset(f"live-hall-{name}", f"live-hall-{name}.webp", lambda path, name=name: shutil.copyfile(src / f"{name}.webp", path))
    titan_layers(src)
    stones(src)
    fingers = Image.open(src / "fingers.webp").convert("RGBA")
    for index in range(4):
        imageset(f"live-hall-finger-{index + 1}", fingers.crop((0, index * 220, 620, index * 220 + 220)), (127, 45))
    flames(src)
    imageset("live-hall-dust", Image.open(src / "dust.webp").convert("RGBA"), (85, 85))
    blood = Image.open(src / "blood-blue.webp").convert("RGBA")
    imageset("live-hall-blood", blood, (131, 233))
    print("written:", ", ".join(sorted(p.name for p in OUT.iterdir() if p.name != "Contents.json")))


if __name__ == "__main__":
    main()
