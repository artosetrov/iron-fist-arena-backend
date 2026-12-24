#!/usr/bin/env python3
"""Cut the arena crowd of the duel finale (`DuelCrowd.swift`) into Assets.xcassets/DuelCrowd.

    python3 scripts/duel_crowd_assets.py <cheer.png> <boo.png> <toss.png>

The two crowd sheets hold the same eight spectators in the same places
(docs/08_prompts/DUEL_STAGE_PROMPTS.md). Every spectator keeps the sheet's scale,
stands on the bottom edge of his image and is centred on his waist, so the cheering
and the booing picture swap without a jump. Prints the @1x sizes for the code.
"""
import json, os, sys
import numpy as np
from PIL import Image
from scipy import ndimage
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from ingest_generated_sprite import XCASSETS, bleed, key_out, to_image, unmix_key_haze, imagequant

KEY = (255, 0, 255)
OUT = os.path.join(XCASSETS, "DuelCrowd")
WHO = ["goblin", "cyclops", "skeleton", "dwarf", "orc", "ratman", "imp", "hag"]
TOSS = ["tomato", "splat", "bone", "cabbage"]
PT_PER_WIDTH = 600 / 4992      # points per sheet pixel: the cyclops comes out ~165 pt wide
WORK = 2                       # work at half the sheet's size


def keyed(path, k=1):
    img = Image.open(path).convert("RGB")
    if k > 1:
        img = img.resize((img.width // k, img.height // k), Image.LANCZOS)
    return bleed(unmix_key_haze(key_out(img, KEY), KEY))


def write(rgba, name, pt_w):
    d = os.path.join(OUT, f"{name}.imageset")
    os.makedirs(d, exist_ok=True)
    img = to_image(rgba)
    images = []
    for s in (1, 2, 3):
        w = round(pt_w * s)
        im = img.resize((w, round(img.height * w / img.width)), Image.LANCZOS)
        fn = f"{name}{'' if s == 1 else f'@{s}x'}.png"
        if imagequant:
            im = imagequant.quantize_pil_image(im, dithering_level=1.0, max_colors=256, min_quality=0, max_quality=95)
        im.save(os.path.join(d, fn))
        images.append({"filename": fn, "idiom": "universal", "scale": f"{s}x"})
        if s == 1:
            size = im.size
    json.dump({"images": images, "info": {"author": "xcode", "version": 1}}, open(os.path.join(d, "Contents.json"), "w"), indent=2)
    print(f"{name}: {size[0]}x{size[1]} pt")


def crowd(path, state):
    a = keyed(path, WORK)
    h, w = a.shape[:2]
    mask = a[..., 3] > 0.5
    lab, n = ndimage.label(ndimage.binary_dilation(mask, iterations=1))
    # Every blob goes to the spectator whose cell its centre is in.
    cy = ndimage.center_of_mass(mask, lab, range(1, n + 1))
    for i, who in enumerate(WHO):
        row, col = divmod(i, 4)
        ids = [k + 1 for k, (y, x) in enumerate(cy) if int(y * 2 / h) == row and int(x * 4 / w) == col]
        own = np.isin(lab, ids)
        ys, xs = np.where(own & mask)
        y1 = ys.max() + 1
        foot = np.where((own & mask)[y1 - 6])[0]
        body = max(np.split(foot, np.where(np.diff(foot) > w * 0.02)[0] + 1), key=len)
        waist = int(body.mean())
        half = max(waist - xs.min(), xs.max() + 1 - waist) + 4
        out = np.zeros((y1 - ys.min() + 4, half * 2, 4))
        src = a * own[..., None]
        x0, x1 = max(0, waist - half), min(w, waist + half)
        out[4:, x0 - waist + half:x1 - waist + half] = src[ys.min():y1, x0:x1]
        write(out, f"crowd-{who}-{state}", half * 2 * WORK * PT_PER_WIDTH)


def toss(path):
    a = keyed(path)
    w = a.shape[1]
    for i, name in enumerate(TOSS):
        cell = a[:, w * i // 4:w * (i + 1) // 4]
        ys, xs = np.where(cell[..., 3] > 0.1)
        write(cell[ys.min():ys.max() + 1, xs.min():xs.max() + 1], f"crowd-{name}", 96 if name == "splat" else 44)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    json.dump({"info": {"author": "xcode", "version": 1}}, open(os.path.join(OUT, "Contents.json"), "w"), indent=2)
    crowd(sys.argv[1], "cheer")
    crowd(sys.argv[2], "boo")
    toss(sys.argv[3])
