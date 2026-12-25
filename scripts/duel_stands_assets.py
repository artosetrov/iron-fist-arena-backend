#!/usr/bin/env python3
"""Cut the stands on both sides of the duel table (`DuelStands.swift`) into Assets.xcassets/DuelStands.

    python3 scripts/duel_stands_assets.py <folder>

The folder holds <race>_calm.png, <race>_roar.png and <race>_boo.png for the five
races and rail.png (jobs and prompts: docs/08_prompts/DUEL_STAGE_PROMPTS.md). The three
sheets of a race show the same townspeople in the same places, so a face changes
without a jump. Every race becomes one atlas, ten people wide and three moods tall,
a cell of 77 x 86 pt; a dark halo is baked round each figure so faces packed
shoulder to shoulder do not run together.
"""
import json, os, sys
import cv2
import numpy as np
from PIL import Image
from scipy import ndimage
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from ingest_generated_sprite import XCASSETS, bleed, key_out, to_image, unmix_key_haze, imagequant

KEY = (255, 0, 255)
OUT = os.path.join(XCASSETS, "DuelStands")
RACES = ["human", "orc", "skeleton", "demon", "dogfolk"]
MOODS = ["calm", "roar", "boo"]
CELL = (231, 258)              # px at @3x
RAIL_PT = (15, 560)


def matte(path, violet):
    img = Image.open(path).convert("RGB").resize((2000, 1125), Image.LANCZOS)
    if not violet:
        return bleed(unmix_key_haze(key_out(img, KEY), KEY)).astype("f4")
    # Violet demons sit next to the key's hue and the haze pass greys them: matte by the
    # distance from pure magenta instead, and take the spill off the rim only.
    a = np.asarray(img).astype("f4") / 255
    m = np.clip((np.minimum(a[..., 0], a[..., 2]) - a[..., 1] - 0.45) / 0.4, 0, 1)
    alpha = 1 - m
    core = cv2.erode((alpha > 0.99).astype("u1"), np.ones((3, 3)), iterations=2)
    o = np.clip((a - m[..., None] * np.array([1, 0, 1], "f4")) / np.maximum(alpha, 0.05)[..., None], 0, 1)
    lim = np.maximum(o[..., 1] * 1.35, 0.06)
    spill = (core == 0) & (o[..., 0] > lim) & (o[..., 2] > lim)
    o[..., 0] = np.where(spill, lim, o[..., 0])
    o[..., 2] = np.where(spill, lim, o[..., 2])
    return bleed(np.dstack([o, alpha])).astype("f4")


def people(sheet, cols):
    h, w = sheet.shape[:2]
    mask = sheet[..., 3] > 0.4
    lab, n = ndimage.label(ndimage.binary_dilation(mask, iterations=2))
    centres = ndimage.center_of_mass(mask, lab, range(1, n + 1))
    size = np.bincount(lab.ravel())
    for i in range(cols * 2):
        row, col = divmod(i, cols)
        ids = [k + 1 for k, (y, x) in enumerate(centres)
               if int(y * 2 / h) == row and int(x * cols / w) == col and size[k + 1] > 80]
        own = sheet * np.isin(lab, ids)[..., None]
        ys, xs = np.where(own[..., 3] > 0.4)
        yield own, xs.min(), xs.max() + 1, ys.min(), ys.max() + 1


def halo(cell):
    alpha = (np.clip(cell[..., 3], 0, 1) * 255).astype("u1")
    dark = cv2.GaussianBlur(cv2.dilate(alpha, np.ones((7, 7))), (0, 0), 5).astype("f4") / 255 * 0.85
    a = cell[..., 3]
    t = np.maximum(a + dark * (1 - a), 1e-3)
    night = np.array([9, 6, 8], "f4") / 255
    return np.dstack([cell[..., :3] * (a / t)[..., None] + night * ((t - a) / t)[..., None], t])


def atlas(folder, race):
    cw, ch = CELL
    # The demons' sheets hold eight, 4 x 2; two of them come round again.
    cols = 4 if race == "demon" else 5
    cast = list(zip(*[list(people(matte(os.path.join(folder, f"{race}_{m}.png"), race == "demon"), cols)) for m in MOODS]))
    if cols == 4:
        cast += [cast[2], cast[0]]
    out = np.zeros((ch * 3, cw * 10, 4), "f4")
    for i, moods in enumerate(cast):
        x0, x1 = min(m[1] for m in moods), max(m[2] for m in moods)
        k = min((cw - 3) / (x1 - x0), (ch - 3) / max(m[4] - m[3] for m in moods))
        for j, (own, _, _, y0, y1) in enumerate(moods):
            p = own[y0:y1, x0:x1].copy()
            p[..., :3] *= p[..., 3:]
            q = cv2.resize(p, (int((x1 - x0) * k), int((y1 - y0) * k)), interpolation=cv2.INTER_AREA)
            q[..., :3] /= np.maximum(q[..., 3:], 1e-4)
            cell = np.zeros((ch, cw, 4), "f4")
            cell[ch - q.shape[0]:, 1:1 + q.shape[1]] = q
            out[ch * j:ch * (j + 1), cw * i:cw * (i + 1)] = halo(cell)
    return to_image(out)


def rail(path):
    img = Image.open(path).convert("RGB")
    img = img.resize((img.width // 2, img.height // 2), Image.LANCZOS)
    a = np.array(img).astype(int)
    wood = ~((a[..., 0] > 150) & (a[..., 2] > 150) & (a[..., 1] < 110))
    rows = np.where(wood.mean(1) > 0.5)[0]
    w, h = RAIL_PT[0] * 3, RAIL_PT[1] * 3
    strip, x = Image.new("RGB", (h * 2, w - 4)), 0
    for q in np.split(rows, np.where(np.diff(rows) > 10)[0] + 1):
        xs = np.where(wood[q[len(q) // 2]])[0]
        beam = img.crop((xs[0] + 12, q[0] + 11, xs[-1] - 11, q[-1] - 10))
        beam = beam.resize((round(beam.width * (w - 4) / beam.height), w - 4), Image.LANCZOS)
        strip.paste(beam, (x, 0))
        x += beam.width
    assert x >= h, "the beams are too short"
    out = Image.new("RGB", (w, h), (14, 9, 7))
    out.paste(strip.crop((0, 0, h, w - 4)).rotate(-90, expand=True), (2, 0))
    return out


def write(img, name):
    d = os.path.join(OUT, f"{name}.imageset")
    os.makedirs(d, exist_ok=True)
    images = []
    for s in (1, 2, 3):
        im = img if s == 3 else img.resize((img.width * s // 3, img.height * s // 3), Image.LANCZOS)
        fn = f"{name}{'' if s == 1 else f'@{s}x'}.png"
        if imagequant:
            im = imagequant.quantize_pil_image(im.convert("RGBA"), dithering_level=1.0, max_colors=256, min_quality=0, max_quality=95)
        im.save(os.path.join(d, fn))
        images.append({"filename": fn, "idiom": "universal", "scale": f"{s}x"})
    json.dump({"images": images, "info": {"author": "xcode", "version": 1}}, open(os.path.join(d, "Contents.json"), "w"), indent=2)
    print(f"{name}: {img.width // 3} x {img.height // 3} pt")


if __name__ == "__main__":
    folder = sys.argv[1]
    os.makedirs(OUT, exist_ok=True)
    json.dump({"info": {"author": "xcode", "version": 1}}, open(os.path.join(OUT, "Contents.json"), "w"), indent=2)
    for race in RACES:
        write(atlas(folder, race), f"stands-{race}")
    write(rail(os.path.join(folder, "rail.png")), "stands-rail")
