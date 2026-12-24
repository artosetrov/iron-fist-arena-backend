#!/usr/bin/env python3
"""
Cut the pieces of the boss awakening (2026-12-24) out of their Higgsfield masters.

Usage:
  python3 scripts/boss_awakening_cut.py <masters dir> <pieces dir>
  python3 scripts/fx_assets.py <pieces dir> --only awakening

Masters (docs/08_prompts/BOSS_FLOW_PROMPTS.md, *The awakening*):
  gore.png, crater.png   painted on #00FF00
  seals.png              rush2-map-seal and gate-seal-broken, @3x, on a 640 x 320 green sheet, upscaled
  face.png               the Rusty Golem's roaring head; only its eyes are taken
The chain's link is cut from crest-chain@3x, already in the catalog.
"""
import os, sys
import cv2
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CATALOG = os.path.join(ROOT, "Hexbound", "Hexbound", "Resources", "Assets.xcassets")
src, out = sys.argv[1:3]
os.makedirs(out, exist_ok=True)


def key(image, edge):
    """Green to alpha; on the soft edges the green is taken out of the colour too."""
    b, g, r = cv2.split(image.astype(np.float32))
    spill = np.maximum(r, b)
    a = np.clip(1 - (g - spill - 25) / 110, 0, 1)
    near = cv2.dilate((a < 0.9).astype(np.uint8), np.ones((edge, edge))) > 0
    g = np.minimum(g, spill + 6 * (a > 0.99))
    g = np.where(near, np.minimum(g, 0.6 * r + 0.4 * b), g)
    return np.dstack([b, g, r, a * 255]).clip(0, 255).astype(np.uint8)


def trim(im):
    ys, xs = np.where(im[..., 3] > 128)
    return im[ys.min():ys.max() + 1, xs.min():xs.max() + 1]


def save(name, im):
    cv2.imwrite(os.path.join(out, name + ".png"), im)
    print(f"  {name}: {im.shape[1]} x {im.shape[0]}")


for name in ("gore", "crater"):
    save(f"fx-boss-{name}", trim(key(cv2.imread(os.path.join(src, name + ".png")), 13)))

sheet = cv2.imread(os.path.join(src, "seals.png"))
k = sheet.shape[1] / 640
sheet = key(sheet, 7)
# Kept in the 288 x 288 box of the originals: the four pieces are cut by its coordinates in code.
for name, x in (("fx-boss-seal", 16), ("fx-boss-seal-broken", 336)):
    save(name, sheet[round(16 * k):round(304 * k), round(x * k):round((x + 288) * k)])

face = cv2.imread(os.path.join(src, "face.png"))
h, w = face.shape[:2]
ew = round(w * 0.6)
eh = round(ew * 0.36)
x0, y0 = round(w * 0.501) - ew // 2, round(h * 0.321) - eh // 2
yy, xx = np.mgrid[0:h, 0:w]
alpha = np.zeros((h, w), np.float32)
for cx in (0.32, 0.682):
    d = np.hypot(xx - cx * w, (yy - 0.321 * h) * 1.05) / (w * 0.105)
    alpha = np.maximum(alpha, np.clip((1 - d) / 0.7, 0, 1))
save("fx-boss-eyes", np.dstack([face, alpha * 255]).astype(np.uint8)[y0:y0 + eh, x0:x0 + ew])

chain = cv2.imread(os.path.join(CATALOG, "Crest", "crest-chain.imageset", "crest-chain@3x.png"), cv2.IMREAD_UNCHANGED)
columns = np.where(chain[..., 3].max(0) > 9)[0]
rows = (chain[..., 3] > 128).sum(1)
top = 100 + int(np.argmin(rows[100:164]))      # the narrowest row: the tiles meet there
save("fx-boss-link", chain[top:top + 64, columns[0]:columns[-1] + 1])
