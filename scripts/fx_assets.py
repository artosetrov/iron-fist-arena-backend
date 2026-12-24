#!/usr/bin/env python3
"""
Painted effect pieces (2026-12-18) into Assets.xcassets/FX: dust, the shock ring, sparks, stone chips,
the swing's streak, the crack of a crit, and the five elements of a blow (blood, fire, ice, poison,
lightning), each with a burst, a great burst, six shards and the mark it leaves.

Input: the folder scripts/ui-kit/fx_cut.py writes (`fx-<name>.png`, alpha PNGs cut from the six effect sheets;
docs/08_prompts/UI_KIT_PROMPTS.md lists the Higgsfield jobs).

Usage:
  python3 scripts/fx_assets.py <cut pieces dir> [--only impact] [--out <FX folder>]

A piece is exported at the largest size the game draws it (points, the longer side), as @1x/@2x/@3x.
Motion, fade, shake and blend are code: nothing is baked into the images.
PNGs are palette-quantised with libimagequant (`pip install imagequant`); without it they are plain RGBA.
"""
import argparse, json, os, sys
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "Hexbound", "Hexbound", "Resources", "Assets.xcassets", "FX")

try:
    import imagequant
except ImportError:
    imagequant = None
    print("note: imagequant is not installed — writing unquantised PNGs", file=sys.stderr)

def element(name):
    """An element's set: the burst, the great burst of a crit, the mark it leaves, six shards."""
    return {f"fx-{name}-burst": 184, f"fx-{name}-great": 224, f"fx-{name}-mark": 96,
            **{f"fx-{name}-bit-{i}": 30 for i in range(1, 7)}}


# group -> { piece: the longer side in points } — the largest the game draws it
# (a duel portrait is at most 141 pt wide; a burst is drawn up to 1.38 of that and a crit's up to
# 1.78 — the two largest sprites are exported a little under that to keep the bundle small)
GROUPS = {
    # what lands with a thud: a sold item, a seal, a blocked blow
    "impact": {
        "fx-dust-1": 104, "fx-dust-2": 104, "fx-dust-3": 88,
        "fx-ring": 200, "fx-sparks": 240,
        "fx-chip-1": 28, "fx-chip-2": 28, "fx-chip-3": 28, "fx-chip-4": 28,
    },
    # a blow in the duel: the streak of the swing, the crack a crit leaves on the frame
    "strike": {"fx-slash": 150, "fx-crack-great": 160},
    # a new boss awakens (`BossAwakeningOverlay`; scripts/boss_awakening_cut.py writes the pieces)
    "awakening": {"fx-boss-seal": 190, "fx-boss-seal-broken": 190, "fx-boss-link": 22,
                  "fx-boss-gore": 420, "fx-boss-eyes": 300, "fx-boss-crater": 440},
    # the five elements of a blow (the duel's states: bleed, burn, freeze, poison, stun)
    "blood": element("blood"),
    "fire": element("fire"),
    "ice": element("ice"),
    "poison": element("poison"),
    "bolt": element("bolt"),
}
total = {"files": 0, "bytes": 0}


def quantise(im):
    if imagequant is None or im.mode != "RGBA":
        return im
    return imagequant.quantize_pil_image(im, dithering_level=0.7, max_colors=256, min_quality=0, max_quality=100)


def write_set(out, name, im3):
    """im3 is the @3x image; @2x and @1x are downscaled from it."""
    d = os.path.join(out, f"{name}.imageset")
    os.makedirs(d, exist_ok=True)
    for old in os.listdir(d):
        if old.endswith((".png", ".jpg")):
            os.remove(os.path.join(d, old))
    images = []
    for scale in (1, 2, 3):
        im = im3 if scale == 3 else im3.resize((max(1, round(im3.width * scale / 3)), max(1, round(im3.height * scale / 3))), Image.LANCZOS)
        fn = f"{name}@{scale}x.png" if scale > 1 else f"{name}.png"
        path = os.path.join(d, fn)
        quantise(im).save(path, optimize=True)
        total["files"] += 1
        total["bytes"] += os.path.getsize(path)
        images.append({"filename": fn, "idiom": "universal", "scale": f"{scale}x"})
    with open(os.path.join(d, "Contents.json"), "w") as f:
        json.dump({"images": images, "info": {"author": "xcode", "version": 1}}, f, indent=2)
        f.write("\n")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("pieces")
    ap.add_argument("--only", choices=sorted(GROUPS), action="append", help="export just this group (repeatable)")
    ap.add_argument("--out", default=OUT)
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)
    with open(os.path.join(a.out, "Contents.json"), "w") as f:
        json.dump({"info": {"author": "xcode", "version": 1}}, f, indent=2)
        f.write("\n")
    for group in (a.only or sorted(GROUPS)):
        for name, pt in GROUPS[group].items():
            im = Image.open(os.path.join(a.pieces, name + ".png")).convert("RGBA")
            k = pt * 3 / max(im.width, im.height)
            write_set(a.out, name, im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS))
            print(f"  {name}: {im.width * k / 3:.0f} x {im.height * k / 3:.0f} pt")
    print(f"{total['files']} files, {total['bytes'] / 1024:.0f} KB -> {a.out}")


if __name__ == "__main__":
    main()
