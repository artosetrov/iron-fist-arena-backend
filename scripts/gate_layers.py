#!/usr/bin/env python3
"""Cut the Gate of Hexbound paintings into the planes `GateAmbience` moves.

  python3 scripts/gate_layers.py <folder>

The folder holds the masters (jobs in docs/08_prompts/GATE_SLOT_PROMPTS.md), all 9:16 and
aligned to the same canvas: nosky.png (gate on magenta), noteeth.png (doors free of the skull's
teeth), sky.png, city.png, frame.png (thorns on magenta). Writes Assets.xcassets/Gate/gate-*.
Prints the fractions `GateLayout` needs.
"""
import json, os, sys
import cv2, imagequant
import numpy as np
from PIL import Image
from ingest_generated_sprite import XCASSETS, bleed, key_out, to_image, unmix_key_haze

SRC = sys.argv[1]
OUT = os.path.join(XCASSETS, "Gate")
KEY = (255, 0, 255)
CUT = 0.74               # GateLayout.cut
W, H = 1836, 3264        # working canvas; the arch is shown 506 pt wide at most
SEAM = 0.4985
# Outer edge of the leaves' riveted iron, in fractions of the canvas.
HOLE = [(.381, .288), (.619, .288), (.734, .364), (.743, .570), (.656, .6445), (.345, .6445), (.258, .570), (.267, .364)]

def load(name, size=(W, H)):
    return Image.open(os.path.join(SRC, name)).convert("RGB").resize(size, Image.LANCZOS)

def key(im):
    return bleed(unmix_key_haze(key_out(im, KEY), KEY))

def save(im, name, width3, jpg=False):
    d = os.path.join(OUT, name + ".imageset"); os.makedirs(d, exist_ok=True)
    images = []
    for s in (1, 2, 3):
        w = round(width3 * s / 3); x = im.resize((w, round(im.height * w / im.width)), Image.LANCZOS)
        fn = name + (f"@{s}x" if s > 1 else "") + (".jpg" if jpg else ".png")
        if jpg: x.convert("RGB").save(os.path.join(d, fn), quality=86)
        else: imagequant.quantize_pil_image(x, dithering_level=1.0, max_colors=256, min_quality=0, max_quality=100).save(os.path.join(d, fn))
        images.append({"filename": fn, "idiom": "universal", "scale": f"{s}x"})
    json.dump({"images": images, "info": {"author": "xcode", "version": 1}}, open(os.path.join(d, "Contents.json"), "w"), indent=2)

poly = np.array([(x * W, y * H) for x, y in HOLE])
hole = np.zeros((H, W), np.uint8)
cv2.fillPoly(hole, [np.round(poly * 16).astype(np.int32)], 255, cv2.LINE_AA, 4)

# The arch: the gate without its sky and without its doors. The teeth stay in front of the hole.
gate = load("nosky.png"); arch = key(gate)
lum = np.asarray(gate.convert("L"))
teeth = np.zeros((H, W), np.uint8)
y0, y1, x0, x1 = int(.26 * H), int(.3085 * H), int(.405 * W), int(.60 * W)
bone = (cv2.GaussianBlur(lum, (0, 0), 2)[y0:y1, x0:x1] > 62).astype(np.uint8)
n, lab, st, _ = cv2.connectedComponentsWithStats(bone)
keep = np.isin(lab, [i for i in range(1, n) if st[i, 4] > 500 and st[i, 1] < int(.022 * H)])
teeth[y0:y1, x0:x1] = keep * 255
teeth = cv2.GaussianBlur(cv2.dilate(teeth, np.ones((9, 9), np.uint8)), (0, 0), 1.2)
arch[..., 3] *= 1 - (hole / 255.0) * (1 - teeth / 255.0)
save(to_image(arch).crop((0, 0, W, int(CUT * H))), "gate-arch", 1518)

# The leaves, each cut to its half of the hole's box.
doors = np.dstack([np.asarray(load("noteeth.png")), hole])
bx0, by0, bx1, by1 = int(poly[:, 0].min()), int(poly[:, 1].min()), int(np.ceil(poly[:, 0].max())), int(np.ceil(poly[:, 1].max()))
seam = int(SEAM * W)
k = 1518 / W
save(Image.fromarray(doors[by0:by1, bx0:seam]), "gate-door-left", round((seam - bx0) * k))
save(Image.fromarray(doors[by0:by1, seam:bx1]), "gate-door-right", round((bx1 - seam) * k))

save(load("sky.png").crop((0, 0, W, int(CUT * H))), "gate-sky", 1518, jpg=True)
city = load("city.png", (3060, 5440)); cw = int(.60 * 3060); ch = int(cw * (by1 - by0) / (bx1 - bx0)); cx, cy = int(.20 * 3060), int(.215 * 5440)
save(city.crop((cx, cy, cx + cw, cy + ch)), "gate-city", 840, jpg=True)

# Close to the eye: dark and a little out of focus. The noose is left out.
fr = key(load("frame.png", (1530, 2720)))
fr[int(.052 * 2720):int(.175 * 2720), int(.285 * 1530):int(.365 * 1530), 3] = 0
fr[..., :3] *= 0.55
im = to_image(fr); r = 3
a = np.asarray(im).astype(np.float32) / 255; a[..., :3] *= a[..., 3:]
a = cv2.GaussianBlur(a, (0, 0), r); a[..., :3] /= np.maximum(a[..., 3:], 1e-3)
save(to_image(a).crop((0, 0, 1530, int(CUT * 2720))), "gate-frame", 1100)

print(f"doors x {bx0 / W:.4f} y {by0 / H:.4f} w {(bx1 - bx0) / W:.4f} h {(by1 - by0) / H:.4f} seam {seam / W:.4f}")
