#!/usr/bin/env python3
"""The city gate the hero select stands before (Art, 2026-12-26: "not a stone wall, the
gate's portcullis has to open… or the doors"): cuts the arrival's gate painting into the
layers `GateScene` moves, and fits the two painted for it.

usage: gate_portcullis_assets.py <folder with arch.png, portcullis.png, doors.png>

  arch.png        the arrival's gate (1530x2720, its portcullis raised). It left the asset
                  catalog with this change and is in git before it:
                  git show e60ba66a:Hexbound/Hexbound/Resources/Assets.xcassets/arrival-gate-arch.imageset/arrival-gate-arch@3x.png
  portcullis.png  Higgsfield e555da79-ab2a-4b16-b7f6-c5609907fe28, on its magenta key or
                  already cut off it (`key`)
  doors.png       Higgsfield ee25fd11-af7a-41b7-a882-bbe259e0eda5, the pair of leaves, on
                  its magenta key or already cut to the wood

  citygate-arch        the stonework, without the stub of the portcullis
  citygate-soffit      the arch's underside the stub was painted over (filled in)
  citygate-portcullis  the whole portcullis. Raised by `CityGateLayout.travel` its spikes
                       hang where the stub's were painted.
  citygate-leaf-left / -right
                       the door leaves behind it, cut at the seam. They are wider than
                       the doorway: the hinge side stands behind the jamb.

Nothing is lit or shaded here: the dark of the hero select and the light through the
gate are code. Prompts and jobs: docs/08_prompts/GATE_SLOT_PROMPTS.md.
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
FOOT = 578                  # where the stub's spikes ended
TRAVEL = 2112               # px the portcullis rises: spikes from the threshold to where they were painted
SOFFIT_BOX = (300, 240, 1230, 740)
GRILLE = (955, 2550)
LEAF = (543, 2434)          # one leaf; the doorway shows about 408 px of it
LEAF_TOP = 286
INK = (24, 20, 20)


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


def key(image: np.ndarray) -> np.ndarray:
    """A picture on a flat key colour -> its subject, cut off the key (RGBA, floats)."""
    a = image[..., :3].astype(np.float32)
    edge = np.concatenate([a[:6].reshape(-1, 3), a[-6:].reshape(-1, 3), a[:, :6].reshape(-1, 3), a[:, -6:].reshape(-1, 3)])
    back_colour = np.median(edge, axis=0)
    far = np.sqrt(((a - back_colour) ** 2).sum(-1))
    back = far < 40
    # Solid everywhere but in a three-pixel band along the key: there the ink line fades into it.
    near = cv2.dilate(back.astype(np.uint8), np.ones((7, 7), np.uint8)) > 0
    soft = np.clip((far - 20) / (np.linalg.norm(np.array(INK, np.float32) - back_colour) - 20) * 1.15, 0, 1)
    alpha = np.where(back, 0.0, np.where(near, soft, 1.0)).astype(np.float32)[..., None]
    colour = np.where(alpha >= 0.999, a, np.clip((a - (1 - alpha) * back_colour) / np.maximum(alpha, 0.05), 0, 255))
    ys, xs = np.where(alpha[..., 0] > 0.5)
    return np.dstack([colour, alpha * 255])[ys.min():ys.max() + 1, xs.min():xs.max() + 1]


def fit(rgba: np.ndarray, height: int) -> np.ndarray:
    """Scaled to a height, alpha and colour together."""
    alpha = rgba[..., 3:4] / 255
    pre = np.dstack([rgba[..., :3] * alpha, rgba[..., 3:4]])
    width = round(rgba.shape[1] * height / rgba.shape[0])
    small = cv2.resize(pre, (width, height), interpolation=cv2.INTER_AREA if height < rgba.shape[0] else cv2.INTER_LANCZOS4)
    alpha = small[..., 3:4] / 255
    return np.dstack([np.where(alpha > 0.004, small[..., :3] / np.maximum(alpha, 0.004), 0), small[..., 3:4]])


def grille(master: np.ndarray) -> np.ndarray:
    cut = master.astype(np.float32) if master.shape[2] == 4 and master[..., 3].min() < 250 else key(master)
    cut = fit(cut, GRILLE[1]) if cut.shape[0] != GRILLE[1] else cut
    spare = cut.shape[1] - GRILLE[0]
    if spare >= 0:      # its outer bars stand in the jambs' grooves, out of sight
        cut = cut[:, spare // 2:spare // 2 + GRILLE[0]]
    else:
        wide = np.zeros((GRILLE[1], GRILLE[0], 4), np.float32)
        wide[:, -spare // 2:-spare // 2 + cut.shape[1]] = cut
        cut = wide
    # A faint line: its colour is the ink's, whatever the key left in it.
    cut[..., :3] = np.where(cut[..., 3:4] < 128, np.array(INK, np.float32), cut[..., :3])
    return cut


def leaves(master: np.ndarray):
    """The pair of leaves -> the left one and the right one, cut at the seam."""
    a = master[..., :3].astype(np.float32)
    edge = np.concatenate([a[:4].reshape(-1, 3), a[:, :4].reshape(-1, 3)])
    back_colour = np.median(edge, axis=0)
    wood = np.sqrt(((a - back_colour) ** 2).sum(-1)) > 60
    if wood.mean() < 0.97:      # still on its key: down to the solid wood
        ys, xs = np.where(wood.mean(1) > 0.5)[0], np.where(wood.mean(0) > 0.5)[0]
        a, wood = a[ys.min() + 3:ys.max() - 2, xs.min() + 3:xs.max() - 2], wood[ys.min() + 3:ys.max() - 2, xs.min() + 3:xs.max() - 2]
    if a.shape[0] != LEAF[1]:
        width = round(a.shape[1] * LEAF[1] / a.shape[0])
        a = cv2.resize(a, (width, LEAF[1]), interpolation=cv2.INTER_AREA)
    # What the key left at the hand-drawn edge: dark, it is the gap round the door.
    magenta = (a[..., 0] > 150) & (a[..., 1] < 70) & (a[..., 2] > 60) & (a[..., 2] < 170)
    magenta = cv2.dilate(magenta.astype(np.uint8), np.ones((3, 3), np.uint8)) > 0
    a[magenta] = INK
    # The seam: the darkest column near the middle.
    middle = a.shape[1] // 2
    dark = cv2.GaussianBlur(a.mean(2).mean(0).reshape(1, -1), (9, 1), 0).ravel()
    seam = middle - 40 + int(np.argmin(dark[middle - 40:middle + 40]))

    def one(side: np.ndarray, seam_right: bool) -> np.ndarray:
        out = np.empty((LEAF[1], LEAF[0], 3), np.float32)
        out[:] = INK
        width = min(side.shape[1], LEAF[0])
        if seam_right:
            out[:, LEAF[0] - width:] = side[:, side.shape[1] - width:]
        else:
            out[:, :width] = side[:, :width]
        return np.dstack([out, np.full(out.shape[:2], 255, np.float32)])

    return one(a[:, :seam], True), one(a[:, seam:], False)


if __name__ == "__main__":
    masters = Path(sys.argv[1])
    arch = np.asarray(Image.open(masters / "arch.png").convert("RGBA")).astype(np.float32)
    assert arch.shape[:2] == (H, W), arch.shape
    alpha = arch[..., 3] / 255
    shows, hole = regions(alpha)

    front = arch.copy()
    front[..., 3] = arch[..., 3] * (1 - cv2.GaussianBlur(shows, (0, 0), 1.0))
    save(front, "citygate-arch")

    # The soffit: the arch's underside where the stub hung, in shadow. Drawn, not kept:
    # what was painted there was painted between the stub's bars, and its lower edge
    # was the stub's own outline.
    opening = shows > 0.5
    columns = np.where(opening.any(0) & (hole > 0).any(0))[0]
    top = opening.argmax(0).astype(np.float32)
    deep = ((hole > 0).argmax(0) - top).astype(np.float32)
    deep[~((hole > 0).any(0) & opening.any(0))] = 0
    deep = cv2.GaussianBlur(deep.reshape(1, -1), (0, 0), 42).ravel()
    rows = np.arange(H, dtype=np.float32)[:, None]
    into = (rows - top[None, :]) / np.maximum(deep[None, :], 1)
    band = opening & (into >= 0) & (into <= 1) & (deep[None, :] > 3)
    band[:, :columns.min()] = False
    band[:, columns.max() + 1:] = False
    shade = np.clip(into, 0, 1)[..., None] ** 1.3
    stone = np.array([14, 15, 18], np.float32) * (1 - shade) + np.array([44, 46, 53], np.float32) * shade
    line = band & (into > 1 - 5 / np.maximum(deep[None, :], 1))
    stone[line] = INK
    soffit = np.dstack([stone, cv2.GaussianBlur(band.astype(np.float32), (0, 0), 0.8) * 255])
    x0, y0, x1, y1 = SOFFIT_BOX
    save(soffit[y0:y1, x0:x1], "citygate-soffit")

    port = grille(np.asarray(Image.open(masters / "portcullis.png").convert("RGBA")))
    save(port, "citygate-portcullis")

    left, right = leaves(np.asarray(Image.open(masters / "doors.png").convert("RGB")))
    save(left, "citygate-leaf-left", opaque=True)
    save(right, "citygate-leaf-right", opaque=True)

    (ASSETS / GROUP / "Contents.json").write_text(json.dumps(
        {"info": {"author": "xcode", "version": 1}, "properties": {"provides-namespace": False}}, indent=2) + "\n")
    seam = round(CX)
    print("CityGateLayout: portcullis", (round(CX - GRILLE[0] / 2), FOOT - GRILLE[1] + TRAVEL) + GRILLE, "travel", TRAVEL,
          "leaves", (seam - LEAF[0], LEAF_TOP), (seam, LEAF_TOP), LEAF, "soffit", SOFFIT_BOX)
