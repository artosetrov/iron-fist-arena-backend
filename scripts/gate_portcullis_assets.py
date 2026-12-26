#!/usr/bin/env python3
"""The city gate the hero select stands before (Art, 2026-12-26: "not a stone wall, the
gate's portcullis has to open… or the doors"): cuts the arrival's gate painting into the
layers `GateScene` moves, and builds the two that were never painted whole.

usage: gate_portcullis_assets.py <arrival-gate-arch@3x.png>

The painting (1530x2720, the gate with its portcullis raised) left the asset catalog
with this change; it is in git before it:
  git show e60ba66a:Hexbound/Hexbound/Resources/Assets.xcassets/arrival-gate-arch.imageset/arrival-gate-arch@3x.png

  citygate-arch        the stonework, without the stub of the portcullis
  citygate-soffit      the arch's underside the stub was painted over (filled in)
  citygate-portcullis  the whole portcullis: the stub's own bars and bands, repeated.
                       Raised by `GateLayout.travel` it hangs where it was painted.
  citygate-leaf-left / -right
                       the door leaves behind it: the Gate of Trials' doors
                       (`Gate/gate-door-*`) made taller and wider out of their own
                       planks and straps, at their own sharpness (nothing is scaled up).

Nothing is lit or shaded here: the dark of the hero select and the light through the
gate are code. The portcullis and the leaves are stand-ins assembled from painted
pieces; a painted pair replaces them without touching the code if it keeps the sizes.
"""
import json
import sys
from pathlib import Path

import cv2
import imagequant
import numpy as np
from PIL import Image

ASSETS = Path(__file__).resolve().parent.parent / "Hexbound/Hexbound/Resources/Assets.xcassets"
GROUP = "CityGate"
W, H = 1530, 2720
CX = 764.5
# The arch's inner edge above the jambs, where the stub's bars end (read off the painting).
ARC = [(365, 660), (387, 602), (411, 562), (438, 522), (455, 492), (478, 442), (508, 386),
       (550, 350), (595, 322), (680, 286), (764.5, 268)]
# Centres of the painted bars; one block is a band and the bar under it.
BARS = [426, 510.5, 593.5, 677, 764, 850.5, 934.5, 1017.5, 1102]
BLOCK = (356, 453)
FOOT = (453, 578)
STRIP = (634, 894)          # the three middle bars
PITCH = 86.67
BARS_ACROSS = 11
TRAVEL = 2112               # px the portcullis rises: spikes from the threshold to where they are painted
SOFFIT_BOX = (300, 240, 1230, 740)
LEAF = (455, 2434)
LEAF_TOP = 286


def chaikin(points, rounds=3):
    pts = np.array(points, np.float64)
    for _ in range(rounds):
        q = 0.75 * pts[:-1] + 0.25 * pts[1:]
        r = 0.25 * pts[:-1] + 0.75 * pts[1:]
        mid = np.empty((len(q) * 2, 2))
        mid[0::2], mid[1::2] = q, r
        pts = np.vstack([pts[:1], mid, pts[-1:]])
    return pts


def save(rgba: np.ndarray, name: str, opaque: bool = False) -> None:
    folder = ASSETS / GROUP / f"{name}.imageset"
    folder.mkdir(parents=True, exist_ok=True)
    image = Image.fromarray(np.clip(rgba, 0, 255).round().astype(np.uint8), "RGBA")
    images = []
    for scale in (1, 2, 3):
        ext = "jpg" if opaque else "png"
        file = f"{name}{'' if scale == 1 else f'@{scale}x'}.{ext}"
        small = image if scale == 3 else image.resize(tuple(round(side * scale / 3) for side in image.size), Image.LANCZOS)
        if opaque:
            small.convert("RGB").save(folder / file, quality=88, optimize=True)
        else:
            imagequant.quantize_pil_image(small, dithering_level=1.0, max_colors=256).save(folder / file, optimize=True)
        images.append({"filename": file, "idiom": "universal", "scale": f"{scale}x"})
    info = {"images": images, "info": {"author": "xcode", "version": 1}}
    (folder / "Contents.json").write_text(json.dumps(info, indent=2) + "\n")
    print(name, image.size, sum((folder / i["filename"]).stat().st_size for i in images) // 1024, "KB")


def regions(alpha: np.ndarray):
    """Where the portcullis shows (a round arch on the measured jambs), and what is
    truly see-through inside it."""
    rows = {y: np.where(alpha[y] < 0.5)[0] for y in range(720, H)}
    ys = np.array([y for y, xs in rows.items() if len(xs)])
    left = cv2.medianBlur(np.array([rows[y][0] for y in ys], np.float32).reshape(-1, 1), 5)
    right = cv2.medianBlur(np.array([rows[y][-1] for y in ys], np.float32).reshape(-1, 1), 5)
    left = cv2.GaussianBlur(left, (1, 61), 0).ravel() - 2
    right = cv2.GaussianBlur(right, (1, 61), 0).ravel() + 2
    arc = chaikin([(left[0], 720)] + ARC)
    side_l = [(x, y) for x, y in zip(left[::8], ys[::8])][::-1] + [tuple(p) for p in arc]
    side_r = [(2 * CX - x, y) for x, y in arc[::-1][1:]] + [(x, y) for x, y in zip(right[::8], ys[::8])]
    poly = np.array([(left[-1], H + 4)] + side_l + side_r + [(right[-1], H + 4)], np.float64)
    shows = np.zeros((H, W), np.uint8)
    cv2.fillPoly(shows, [np.round(poly * 16).astype(np.int32)], 255, lineType=cv2.LINE_AA, shift=4)
    shows = shows.astype(np.float32) / 255
    clear = ((alpha < 0.5) & (shows > 0.5)).astype(np.uint8) * 255
    hole = cv2.morphologyEx(clear, cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_RECT, (47, 47)))
    return shows, hole


def portcullis(stub: np.ndarray) -> np.ndarray:
    block = stub[BLOCK[0]:BLOCK[1], STRIP[0]:STRIP[1]]
    foot = stub[FOOT[0]:FOOT[1], STRIP[0]:STRIP[1]]
    wide = round(PITCH * BARS_ACROSS) + 2
    rows = int(np.ceil((TRAVEL + BLOCK[1] - 290) / (BLOCK[1] - BLOCK[0]))) + 1
    tall = rows * (BLOCK[1] - BLOCK[0]) + FOOT[1] - FOOT[0]
    out = np.zeros((tall, wide, 4), np.float32)

    def paste(piece, x, y):
        h, w = piece.shape[:2]
        x0, x1 = max(x, 0), min(x + w, wide)
        if x1 <= x0:
            return
        part = piece[:, x0 - x:x1 - x]
        a = part[..., 3:4] / 255
        into = out[y:y + h, x0:x1]
        into[..., :3] = part[..., :3] * a + into[..., :3] * (1 - a)
        into[..., 3:4] = np.maximum(into[..., 3:4], part[..., 3:4])

    strip = STRIP[1] - STRIP[0]
    for group in range(-1, 4):               # strips of three bars, the middle one centred
        x = round(wide / 2 - strip / 2 + (group - 1) * strip)
        for row in range(rows):
            paste(block, x, row * (BLOCK[1] - BLOCK[0]))
        paste(foot, x, rows * (BLOCK[1] - BLOCK[0]))
    # Forged by hand, not printed: slow drifts of tone and rust across the repeats.
    rng = np.random.default_rng(11)
    tone = cv2.resize(rng.random((tall // 160 + 2, wide // 120 + 2)).astype(np.float32), (wide, tall), interpolation=cv2.INTER_CUBIC)
    rust = cv2.resize(rng.random((tall // 220 + 2, wide // 90 + 2)).astype(np.float32), (wide, tall), interpolation=cv2.INTER_CUBIC)
    out[..., :3] *= (0.84 + 0.30 * tone)[..., None]
    out[..., :3] = out[..., :3] * (1 - 0.16 * rust[..., None]) + np.array([122, 74, 40], np.float32) * (0.16 * rust[..., None])
    return out


def leaf(own: np.ndarray, other: np.ndarray, seam_right: bool) -> np.ndarray:
    """A leaf 455 px wide and as tall as the doorway, out of a door 365 px wide and 961 tall:
    one more width of planks, and its straps repeated down it. `other` is the second door,
    mirrored, for planks that differ."""
    def widen(img):
        w = img.shape[1]
        a, b = (100, 190) if seam_right else (w - 190, w - 100)      # a run of plain planks
        wide = np.hstack([img[:, :b], img[:, a:b], img[:, b:]])
        return wide[:, :LEAF[0]] if not seam_right else wide[:, wide.shape[1] - LEAF[0]:]

    own, other = widen(own), widen(other)
    # From the middle of the upper strap to the middle of the lower one, over and over:
    # every join lies inside iron, never across the planks. The doors take turns.
    top, upper, lower = 200, 243, 730
    parts = [own[top:lower]] + [(other if i % 2 == 0 else own)[upper:lower] for i in range(4)]
    out = np.vstack(parts)[:LEAF[1]].astype(np.float32)
    # The doors' cut corners were see-through: dark there, it is behind the jamb anyway.
    solid = out[..., 3:4] / 255
    out[..., :3] = out[..., :3] * solid + np.array([14, 12, 12], np.float32) * (1 - solid)
    out[..., 3] = 255
    return out


if __name__ == "__main__":
    arch = np.asarray(Image.open(sys.argv[1]).convert("RGBA")).astype(np.float32)
    assert arch.shape[:2] == (H, W), arch.shape
    alpha = arch[..., 3] / 255
    shows, hole = regions(alpha)

    front = arch.copy()
    front[..., 3] = arch[..., 3] * (1 - cv2.GaussianBlur(shows, (0, 0), 1.0))
    save(front, "citygate-arch")

    # The soffit: what the stub covered, filled in from the stone between its bars.
    bars = np.zeros((H, W), np.uint8)
    for x in BARS:
        cv2.rectangle(bars, (int(x - 21), 240), (int(x + 21), 585), 255, -1)
    for y0, y1 in ((350, 401), (446, 499)):
        cv2.rectangle(bars, (300, y0), (1230, y1), 255, -1)
    under = ((shows > 0.5) & (hole == 0)).astype(np.uint8)
    filled = cv2.inpaint(np.clip(arch[..., :3], 0, 255).astype(np.uint8), bars * under * (alpha > 0.5).astype(np.uint8), 9, cv2.INPAINT_TELEA)
    soffit = np.dstack([cv2.GaussianBlur(filled.astype(np.float32), (0, 0), 2.0) * 0.82,
                        cv2.GaussianBlur(under.astype(np.float32), (0, 0), 1.2) * 255])
    x0, y0, x1, y1 = SOFFIT_BOX
    save(soffit[y0:y1, x0:x1], "citygate-soffit")

    stub = arch.copy()
    stub[..., 3] = arch[..., 3] * shows
    grille = portcullis(stub)
    save(grille, "citygate-portcullis")

    doors = ASSETS / "Gate"
    left = np.asarray(Image.open(doors / "gate-door-left.imageset/gate-door-left@3x.png").convert("RGBA"))
    right = np.asarray(Image.open(doors / "gate-door-right.imageset/gate-door-right@3x.png").convert("RGBA"))
    save(leaf(left, right[:, ::-1], seam_right=True), "citygate-leaf-left", opaque=True)
    save(leaf(right, left[:, ::-1], seam_right=False), "citygate-leaf-right", opaque=True)

    (ASSETS / GROUP / "Contents.json").write_text(json.dumps(
        {"info": {"author": "xcode", "version": 1}, "properties": {"provides-namespace": False}}, indent=2) + "\n")
    wide, tall = grille.shape[1], grille.shape[0]
    print("GateLayout: portcullis", (round(CX - wide / 2), FOOT[1] - tall + TRAVEL, wide, tall), "travel", TRAVEL,
          "leaves", (round(CX) - LEAF[0], LEAF_TOP), (round(CX), LEAF_TOP), LEAF, "soffit", SOFFIT_BOX)
