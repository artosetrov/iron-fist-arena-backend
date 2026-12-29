#!/usr/bin/env python3
"""
Cut the arena victory card's coffin into its painted pieces.

Three sheets on a flat green key (docs/08_prompts/ARENA_COFFIN_PROMPTS.md):
  box     the open coffin (left) and its lid (right)
  shroud  the shroud that covers the beaten rival from the chest down (right third)
  iron    the eight-pointed cross, a nail's head and the grave board (right half)

They are keyed with the steps of ingest_generated_sprite.py and written to
Assets.xcassets/RewardArt at @1x / @2x / @3x:

  reward-coffin-box     the open coffin, whole
  reward-coffin-rim     the same picture with the hollow cut out: it goes over
                        the rival, so he lies inside and not on top
  reward-coffin-lid     the lid, fitted to the coffin's own box: same frame
  reward-coffin-shroud, reward-coffin-cross, reward-coffin-nail, reward-coffin-board

Usage:
  python3 scripts/arena_coffin_assets.py <box.png> <shroud.png> <iron.png> [--out <folder>]
"""
import argparse, os, sys

import cv2
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ingest_generated_sprite as ing  # noqa: E402
from arena_spoils_assets import KEY, write_imageset  # noqa: E402

COFFIN = (164, 265)  # pt: the coffin's own box; the card's tallest one is 264 pt high
MASTER = 4           # px per point of a master
# Shares of the sheet: left, top, right, bottom.
BOX = {"box": (0.0, 0.0, 0.5, 1.0), "lid": (0.5, 0.0, 1.0, 1.0)}
SHROUD = (0.70, 0.0, 1.0, 1.0)
IRON = {  # name -> (region, points wide)
    "reward-coffin-cross": ((0.62, 0.0, 0.88, 0.72), 92),
    "reward-coffin-nail": ((0.88, 0.33, 0.96, 0.44), 14),
    "reward-coffin-board": ((0.59, 0.73, 1.0, 0.96), 190),
}
SHROUD_WIDTH = 108
# The inner edge of the burial cloth on the box sheet, in 1/1500 of its width. It only
# has to run within 10 of the ink line: the watershed below finds the line itself.
HOLLOW = [
    (275, 166), (330, 168), (385, 166), (430, 164), (476, 166), (488, 200), (505, 230), (511, 312), (530, 292),
    (556, 320), (570, 350), (560, 400), (552, 440), (543, 480), (536, 520), (535, 560), (528, 610), (518, 670),
    (510, 690), (513, 712), (510, 740), (500, 790), (493, 840), (484, 890), (476, 930), (466, 965), (420, 966),
    (370, 966), (330, 965), (285, 964), (275, 920), (265, 870), (255, 820), (245, 770), (239, 716), (256, 732),
    (246, 696), (234, 655), (226, 610), (217, 560), (208, 510), (206, 470), (198, 420), (187, 350), (205, 320),
    (224, 292), (234, 308), (238, 245), (255, 205), (272, 180),
]


def keyed(sheet, share):
    w, h = sheet.size
    region = sheet.crop((round(share[0] * w), round(share[1] * h), round(share[2] * w), round(share[3] * h)))
    rgba = ing.bleed(ing.unmix_key_haze(ing.key_out(region, KEY), KEY))
    solid = (rgba[..., 3] > 0.5).astype(np.uint8)
    # The one object: specks and slivers of a neighbour go.
    _, labels, stats, _ = cv2.connectedComponentsWithStats(solid)
    main = 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))
    near = cv2.dilate((labels == main).astype(np.uint8), np.ones((9, 9), np.uint8)) > 0
    rgba[~near, 3] = 0
    ys, xs = np.where(rgba[..., 3] > 0.02)
    box = (xs.min(), ys.min(), xs.max() + 1, ys.max() + 1)
    left = ing.to_image(rgba).crop(box)
    px = np.asarray(left).astype(float)
    green = (px[..., 3] > 128) & (px[..., 1] > 1.35 * np.maximum(px[..., 0], px[..., 2])) & (px[..., 1] > 90)
    print(f"  {left.width} x {left.height}, key left: {int(green.sum())} px")
    return left, box


def hollow_mask(sheet, box):
    """1 where the coffin is hollow, on the cut coffin's own pixels."""
    k = sheet.width / 1500
    scale = 0.35
    half = np.asarray(sheet.crop((0, 0, sheet.width // 2, sheet.height)))[..., ::-1].copy()
    small = cv2.resize(half, None, fx=scale, fy=scale, interpolation=cv2.INTER_AREA)
    line = np.zeros(small.shape[:2], np.uint8)
    cv2.fillPoly(line, [np.round(np.array(HOLLOW, float) * k * scale).astype(int)], 1)
    r = round(10 * k * scale)
    disc = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * r + 1, 2 * r + 1))
    marks = np.zeros(line.shape, np.int32)
    marks[cv2.erode(line, disc) == 1] = 1
    marks[cv2.dilate(line, disc) == 0] = 2
    cv2.watershed(cv2.bilateralFilter(small, 9, 40, 9), marks)
    hollow = cv2.morphologyEx((marks == 1).astype(np.uint8), cv2.MORPH_OPEN, np.ones((5, 5), np.uint8))
    full = cv2.resize(hollow.astype(np.float32), (half.shape[1], half.shape[0]), interpolation=cv2.INTER_LINEAR)
    full = cv2.GaussianBlur(full, (0, 0), 2.5)
    x0, y0, x1, y1 = box
    return np.clip((full[y0:y1, x0:x1] - 0.35) / 0.3, 0, 1)


def polished(picture):
    """The cross as painted is dark iron and drowns in the planks at the size it is
    shown: its iron is lifted to pale steel, its brass edge to gold. Ink stays ink."""
    px = np.asarray(picture).astype(float)
    rgb = px[..., :3]
    high, low = rgb.max(-1), rgb.min(-1)
    brass = np.clip(((high - low) / np.maximum(high, 1) - 0.28) / 0.2, 0, 1) * (rgb[..., 0] > rgb[..., 2])
    steel = (rgb - 38) * 2.2 + 58
    gold = rgb * 1.35 + np.array([25, 14, -8])
    lit = steel * (1 - brass[..., None]) + gold * brass[..., None]
    px[..., :3] = np.where(high[..., None] > 38, lit, rgb).clip(0, 255)
    return Image.fromarray(px.astype(np.uint8))


def fit(picture, points):
    """Exactly `points` (w, h) big at the master's density."""
    return picture.resize((points[0] * MASTER, points[1] * MASTER), Image.LANCZOS)


def by_width(picture, points):
    w = points * MASTER
    return picture.resize((w, round(picture.height * w / picture.width)), Image.LANCZOS)


def main():
    here = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    ap = argparse.ArgumentParser()
    ap.add_argument("box")
    ap.add_argument("shroud")
    ap.add_argument("iron")
    ap.add_argument("--out", default=os.path.join(
        here, "Hexbound", "Hexbound", "Resources", "Assets.xcassets", "RewardArt"))
    args = ap.parse_args()

    sheet = Image.open(args.box).convert("RGB")
    print("box")
    box, where = keyed(sheet, BOX["box"])
    write_imageset(fit(box, COFFIN), "reward-coffin-box", COFFIN[0], args.out)
    hollow = hollow_mask(sheet, where)
    ys, xs = np.where(hollow > 0.5)
    print(f"  hollow: x {xs.min() / box.width:.3f}..{xs.max() / box.width:.3f}, "
          f"y {ys.min() / box.height:.3f}..{ys.max() / box.height:.3f} of the coffin")
    rim = np.asarray(box).copy()
    rim[..., 3] = (rim[..., 3] * (1 - hollow)).astype(np.uint8)
    write_imageset(fit(Image.fromarray(rim), COFFIN), "reward-coffin-rim", COFFIN[0], args.out)
    print("lid")
    lid, _ = keyed(sheet, BOX["lid"])
    write_imageset(fit(lid, COFFIN), "reward-coffin-lid", COFFIN[0], args.out)

    print("shroud")
    shroud, _ = keyed(Image.open(args.shroud).convert("RGB"), SHROUD)
    write_imageset(by_width(shroud, SHROUD_WIDTH), "reward-coffin-shroud", SHROUD_WIDTH, args.out)

    iron = Image.open(args.iron).convert("RGB")
    for name, (share, points) in IRON.items():
        print(name)
        piece, _ = keyed(iron, share)
        if name == "reward-coffin-cross":
            piece = polished(piece)
        write_imageset(by_width(piece, points), name, points, args.out)


if __name__ == "__main__":
    main()
