#!/usr/bin/env python3
"""
Hero avatar grid (2026-12-19).

Every appearance skin sits on one square grid, so heads and torsos match from skin to skin
in the arena card, the hub medallion, duel frames and the skin picker. Before this, the
ingest cropped each portrait to its own bounding box, so a tall hat, wings or a big weapon
made the head small and a bare head made it huge (face height varied 2.3x across skins).

Grid, as fractions of the square canvas (256 pt, 768 px @3x):
  EYE   = 0.375  eye line: the pupils of a 3/4 face, a skull's eye sockets, a beast's eyes
  CHIN  = 0.525  bottom of the jaw (under a beard or a mask: the jaw, not the beard;
                 a beast: the lower jaw under the eye, not the tip of the snout)
  CX    = 0.500  middle of the head (the skull, not the hair or the hat)
  face height = CHIN - EYE = 0.150 of the canvas
The bust runs off the bottom edge. Hats, horns and crowns get ~0.2 of headroom above the skull
and may touch the top edge.

Measurements (source pixels) and provenance live in scripts/avatar_grid.json:
  "<skin_key>": {"src": "<path or note>", "eye": y, "chin": y, "cx": x, "key": "FF00FF" | null}
A null key means the source is already transparent (an older bundled skin); a key colour
means a raw generation on a flat key background, keyed out with ingest_generated_sprite.py.

Usage:
  python3 scripts/avatar_grid.py <skin_key> --src raw.png --eye 712 --chin 1030 --cx 1004 [--key FF00FF]
  python3 scripts/avatar_grid.py --batch scripts/avatar_grid.json [--only key1,key2] [--src-root DIR]

Every run also writes the big copy, PremiumAvatarsLarge/<skin_key>-large.dataset (1440 px WebP):
the Appearance stage draws the hero ~480 pt wide, where 768 px are blurred. --large-only writes
just that one.

Writes Assets.xcassets/PremiumAvatars/<skin_key>.imageset (@1x/@2x/@3x, Contents.json) unless
--folder is given. Prints the scale and warns when the bust does not reach the bottom edge.
"""
import argparse, json, os, sys
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from ingest_generated_sprite import key_out, unmix_key_haze, bleed, to_image, XCASSETS  # noqa: E402

try:
    import imagequant
except ImportError:
    imagequant = None

PT = 256                  # canvas side at @1x
EYE, CHIN, CX = 0.375, 0.525, 0.500
LARGE = 1440              # side of the big copy
LARGE_QUALITY = 80
MAX_GROW = 0.09           # a face may grow up to 9% to close a gap under the bust


def load_source(path, key_hex):
    img = Image.open(path)
    if key_hex:
        key = tuple(int(key_hex[i:i + 2], 16) for i in (0, 2, 4))
        rgba = key_out(img, key)
        rgba = unmix_key_haze(rgba, key)
        rgba = bleed(rgba)
        return to_image(rgba)
    return img.convert("RGBA")


def place(src, eye, chin, cx, side, max_grow=MAX_GROW, dx=0.0, dy=0.0):
    """Scale and move `src` so its eye line, chin and head centre land on the grid of a
    side x side canvas. Returns (canvas, info).

    dx / dy (fractions of the canvas, default 0) move the whole portrait off the grid a little:
    only to push a straight edge of the source (a shoulder or hair cut by the generator's frame)
    out of the canvas. Keep them within +-0.06."""
    a = np.asarray(src)[..., 3]
    ys, xs = np.where(a > 24)
    bottom_src = ys.max() + 1
    s = (CHIN - EYE) * side / float(chin - eye)
    # The bust must run off the bottom edge: grow the face a little if it falls short.
    need = (side - EYE * side) / float(bottom_src - eye)
    grown = 0.0
    if need > s:
        grown = need / s - 1.0
        if grown <= max_grow:
            s = need
    w, h = max(1, round(src.width * s)), max(1, round(src.height * s))
    big = src.resize((w, h), Image.LANCZOS)
    ox = round((CX + dx) * side - cx * s)
    oy = round((EYE + dy) * side - eye * s)
    canvas = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    # paste with clipping (offsets may be negative)
    x0, y0 = max(0, -ox), max(0, -oy)
    x1, y1 = min(w, side - ox), min(h, side - oy)
    if x1 > x0 and y1 > y0:
        canvas.alpha_composite(big.crop((x0, y0, x1, y1)), (ox + x0, oy + y0))
    info = {
        "scale": round(s, 4),
        "bottom": round((oy + bottom_src * s) / side, 3),
        "top": round((oy + ys.min() * s) / side, 3),
        "grown": round(grown, 3),
    }
    return canvas, info


def write_imageset(canvas3, name, folder):
    out_dir = os.path.join(XCASSETS, folder, f"{name}.imageset")
    os.makedirs(out_dir, exist_ok=True)
    keep = {f"{name}.png", f"{name}@2x.png", f"{name}@3x.png"}
    for old in os.listdir(out_dir):
        if old.endswith(".png") and old not in keep:
            os.remove(os.path.join(out_dir, old))
    for scale in (3, 2, 1):
        side = PT * scale
        im = canvas3 if scale == 3 else canvas3.resize((side, side), Image.LANCZOS)
        fn = f"{name}@{scale}x.png" if scale > 1 else f"{name}.png"
        if imagequant is not None:
            try:
                im = imagequant.quantize_pil_image(im, dithering_level=1.0, max_colors=256, min_quality=70, max_quality=90)
            except RuntimeError:
                try:
                    im = imagequant.quantize_pil_image(im, dithering_level=1.0, max_colors=256, min_quality=0, max_quality=100)
                except RuntimeError:
                    pass
        im.save(os.path.join(out_dir, fn), optimize=True)
    contents = {
        "images": [
            {"filename": f"{name}.png", "idiom": "universal", "scale": "1x"},
            {"filename": f"{name}@2x.png", "idiom": "universal", "scale": "2x"},
            {"filename": f"{name}@3x.png", "idiom": "universal", "scale": "3x"},
        ],
        "info": {"author": "xcode", "version": 1},
    }
    with open(os.path.join(out_dir, "Contents.json"), "w") as f:
        json.dump(contents, f, indent=2)
        f.write("\n")
    return out_dir


# Big copies that stay in the app download: the nearest two of each `ForgeCrowdCast`
# (ForgeRaceCrowd.swift). The rest are On-Demand Resources.
BUNDLED_LARGE = {
    "human_m_highwayman", "human_f_shieldmaiden",
    "orc_m_trapper", "orc_f_scout",
    "skeleton_m_bone_alchemist", "skeleton_f_bone_reaver",
    "demon_m_ember_acolyte", "demon_f_cutthroat",
    "dogfolk_m_boar_bulwark", "dogfolk_f_hare_witch",
}


def write_large(canvas, name):
    out_dir = os.path.join(XCASSETS, "PremiumAvatarsLarge", f"{name}-large.dataset")
    os.makedirs(out_dir, exist_ok=True)
    canvas.save(os.path.join(out_dir, f"{name}-large.webp"), quality=LARGE_QUALITY, method=6, alpha_quality=90)
    contents = {
        "data": [{"filename": f"{name}-large.webp", "idiom": "universal"}],
        "info": {"author": "xcode", "version": 1},
    }
    if name not in BUNDLED_LARGE:
        origin, gender = name.split("_")[:2]
        contents["properties"] = {"on-demand-resource-tags": [f"hero-large-{origin}-{gender}"]}
    with open(os.path.join(out_dir, "Contents.json"), "w") as f:
        json.dump(contents, f, indent=2)
        f.write("\n")


def run_one(name, src_path, eye, chin, cx, key_hex, folder, dry=False, dx=0.0, dy=0.0, max_grow=MAX_GROW,
            large_only=False):
    src = load_source(src_path, key_hex)
    canvas, info = place(src, eye, chin, cx, PT * 3, max_grow, dx, dy)
    flag = ""
    if info["bottom"] < 0.995:
        flag = f"  WARNING: bust stops at {info['bottom']:.2f} of the canvas - regenerate or extend"
    print(f"{name}: scale {info['scale']}, top {info['top']}, bottom {info['bottom']}, grown {info['grown']}{flag}")
    if not dry:
        if not large_only:
            write_imageset(canvas, name, folder)
        if folder == "PremiumAvatars":
            write_large(place(src, eye, chin, cx, LARGE, max_grow, dx, dy)[0], name)
    return canvas, info


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("name", nargs="?")
    ap.add_argument("--src"); ap.add_argument("--eye", type=float); ap.add_argument("--chin", type=float)
    ap.add_argument("--cx", type=float); ap.add_argument("--key", default=None)
    ap.add_argument("--batch"); ap.add_argument("--only", default="")
    ap.add_argument("--src-root", default=".")
    ap.add_argument("--folder", default="PremiumAvatars")
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--large-only", action="store_true")
    a = ap.parse_args()
    if a.batch:
        data = json.load(open(a.batch))
        only = set(filter(None, a.only.split(",")))
        for name, m in data.items():
            if name.startswith("_") or (only and name not in only):
                continue
            path = m["src"] if os.path.isabs(m["src"]) else os.path.join(a.src_root, m["src"])
            run_one(name, path, m["eye"], m["chin"], m["cx"], m.get("key"), m.get("folder", a.folder), a.dry_run,
                    m.get("dx", 0.0), m.get("dy", 0.0), m.get("max_grow", MAX_GROW),
                    a.large_only)
        return
    if not (a.name and a.src and a.eye is not None and a.chin is not None and a.cx is not None):
        ap.error("give <name> --src --eye --chin --cx, or --batch")
    run_one(a.name, a.src, a.eye, a.chin, a.cx, a.key, a.folder, a.dry_run,
            large_only=a.large_only)


if __name__ == "__main__":
    main()
