#!/usr/bin/env python3
"""
Notifications (2026-12-18): the painted pieces of the notification system — the forged ribbon that drops from
under the header, the check mark for its medallion, the crimson tag that says how much gold is missing —
into Assets.xcassets/Herald, and the ribbon's geometry into Theme/HeraldMetrics.swift.

Input: a folder of masters (alpha PNGs, keyed):
  ribbon.png      the iron ribbon, cropped to its outline (Higgsfield job 69dd6457-e75f-47c8-a42f-8a51b76c3dc9,
                  the same master `dice-ribbon-iron` was cut from; here it is exported 1.5x larger so it stays sharp)
  mark-check.png  the kit's gold check (scripts/ui-kit/cut_A.py: ctl-A-check)
  need-tag.png    the crimson swallowtail (scripts/ui-kit/item_cut.py: tag-sale); mirrored here, rivet on the left

Usage:
  python3 scripts/herald_assets.py <masters dir> [--out <Herald folder>] [--swift <HeraldMetrics.swift>]

PNGs are palette-quantised with libimagequant (`pip install imagequant`); without it they are plain RGBA.
"""
import argparse, json, os, sys
import numpy as np
from PIL import Image, ImageOps

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "Hexbound", "Hexbound", "Resources", "Assets.xcassets", "Herald")
SWIFT = os.path.join(ROOT, "Hexbound", "Hexbound", "Theme", "HeraldMetrics.swift")

try:
    import imagequant
except ImportError:
    imagequant = None
    print("note: imagequant is not installed — writing unquantised PNGs", file=sys.stderr)

RIBBON_PT = 60         # the ribbon's painted height; its plate is the top ~73 %
CHECK_PT = 26          # the check mark's height
TAG_PT = 38            # the "need N more" tag's height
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


def to_height(im, pt):
    h3 = round(pt * 3)
    return im.resize((max(1, round(im.width * h3 / im.height)), h3), Image.LANCZOS)


def measure_ribbon(im):
    """Where the flat plate and the curled ends are, as fractions of the image.
    The plate is the stretch whose top edge is at the very top; the tails start lower.
    The curls under the plate's ends hang below its bottom edge — the caps must hold them."""
    a = np.array(im.getchannel("A")) > 128
    h, w = a.shape
    cols = a.any(axis=0)
    top = np.where(cols, a.argmax(axis=0), h)
    bottom = np.where(cols, h - 1 - a[::-1].argmax(axis=0), 0)
    plate = np.where(top < h * 0.10)[0]
    mid = slice(w // 2 - w // 12, w // 2 + w // 12)
    plate_bottom = bottom[mid].mean()
    low = np.where(bottom > plate_bottom + h * 0.025)[0]
    curl_left = low[low < w // 2].max() if (low < w // 2).any() else plate.min()
    curl_right = low[low > w // 2].min() if (low > w // 2).any() else plate.max()
    return dict(tail=max(plate.min(), w - 1 - plate.max()) / w,
                plate=(plate_bottom + 1) / h,
                cap=max(curl_left, w - 1 - curl_right) / w)


def measure_tag(im):
    """The mirrored tag's ends, as fractions of its width: the left end with its rivet (a grey stud on
    the red face) and the right end with the swallowtail notch. The plain middle between them stretches."""
    a = np.array(im.getchannel("A")) > 128
    h, w = a.shape
    row = a[h // 2]
    rgb = np.array(im.convert("RGB")).astype(int)[h // 2]
    grey = (abs(rgb[:, 0] - rgb[:, 1]) < 22) & (abs(rgb[:, 1] - rgb[:, 2]) < 22) & row
    rivet = np.where(grey[: w // 3])[0]
    opaque = np.where(row)[0]
    return dict(left=(rivet.max() + 1) / w, right=1 - opaque.max() / w)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("masters")
    ap.add_argument("--out", default=OUT)
    ap.add_argument("--swift", default=SWIFT)
    a = ap.parse_args()
    src, out = a.masters, a.out
    os.makedirs(out, exist_ok=True)
    with open(os.path.join(out, "Contents.json"), "w") as f:
        json.dump({"info": {"author": "xcode", "version": 1}}, f, indent=2)
        f.write("\n")

    ribbon = Image.open(os.path.join(src, "ribbon.png")).convert("RGBA")
    m = measure_ribbon(ribbon)
    ribbon3 = to_height(ribbon, RIBBON_PT)
    write_set(out, "herald-ribbon", ribbon3)
    width_pt = ribbon3.width / 3

    check = Image.open(os.path.join(src, "mark-check.png")).convert("RGBA")
    write_set(out, "herald-mark-check", to_height(check, CHECK_PT))

    tag = ImageOps.mirror(Image.open(os.path.join(src, "need-tag.png")).convert("RGBA"))
    tag3 = to_height(tag, TAG_PT)
    write_set(out, "herald-need-tag", tag3)
    t = measure_tag(tag)
    tag_w = tag3.width / 3

    # caps a little wider than the curls, rounded up to a whole point
    cap_pt = int(np.ceil(m["cap"] * width_pt + 3))
    L = []
    L.append("// Generated by scripts/herald_assets.py — do not edit by hand.")
    L.append("// Geometry of the notification ribbon and its pieces (Assets.xcassets/Herald), in points.")
    L.append("")
    L.append("import CoreGraphics")
    L.append("")
    L.append("enum HeraldMetrics {")
    L.append("    /// The ribbon's natural size.")
    L.append(f"    static let ribbonWidth: CGFloat = {width_pt:.1f}")
    L.append(f"    static let ribbonHeight: CGFloat = {RIBBON_PT}")
    L.append("    /// The flat plate is the ribbon's top part; the forked tails hang below it.")
    L.append(f"    static let plateHeight: CGFloat = {m['plate'] * RIBBON_PT:.1f}")
    L.append("    /// How wide a forked tail is: the plate runs between the two.")
    L.append(f"    static let tailWidth: CGFloat = {m['tail'] * width_pt:.1f}")
    L.append("    /// Each end keeps its shape (the curl under the plate's end is inside it); the middle stretches.")
    L.append(f"    static let capInset: CGFloat = {cap_pt}")
    L.append("    /// The \"need N more\" tag: its natural size.")
    L.append(f"    static let needTagWidth: CGFloat = {tag3.width / 3:.1f}")
    L.append(f"    static let needTagHeight: CGFloat = {TAG_PT}")
    L.append("    /// Its ends keep their shape: the rivet on the left, the swallowtail notch on the right.")
    L.append(f"    static let needTagCapLeading: CGFloat = {int(np.ceil(t['left'] * tag_w + 2))}")
    L.append(f"    static let needTagCapTrailing: CGFloat = {int(np.ceil(t['right'] * tag_w + 6))}")
    L.append("    /// The check mark: width ÷ height.")
    L.append(f"    static let checkAspect: CGFloat = {check.width / check.height:.4f}")
    L.append("}")
    L.append("")
    with open(a.swift, "w") as f:
        f.write("\n".join(L))

    print(f"{total['files']} files, {total['bytes'] / 1024:.0f} KB -> {out}")
    print(f"ribbon {width_pt:.1f} x {RIBBON_PT} pt, plate {m['plate'] * RIBBON_PT:.1f} pt, tail {m['tail'] * width_pt:.1f} pt, cap {cap_pt} pt")
    print(f"wrote {a.swift}")


if __name__ == "__main__":
    main()
