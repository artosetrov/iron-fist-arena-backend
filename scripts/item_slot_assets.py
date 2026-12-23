#!/usr/bin/env python3
"""
Item slots (2026-12-18): turn the cut masters of the painted slot frames and their state pieces into
Assets.xcassets/ItemSlots and write the geometry `ItemCardView` draws with.

Input: a folder of masters (alpha PNGs, already keyed and cut by scripts/ui-kit/item_cut.py —
docs/08_prompts/ITEM_SLOT_FRAMES_PROMPTS.md lists the Higgsfield jobs) plus `item_slots.json`,
which holds, per frame, the opening and the body (the square without horns or wings) in master pixels.

Usage:
  python3 scripts/item_slot_assets.py <masters dir> [--out <ItemSlots folder>] [--swift <ItemSlotMetrics.swift>]

Writes @1x/@2x/@3x imagesets:
  slot-frame-<common|uncommon|rare|epic|legendary|empty>   the body is 104 pt; crests spill past it
  slot-bed                                                 the leather under the opening
  slot-shelf                                               the price shelf (a plain strip, capInsets in code)
  slot-tab-level, slot-tab-level-hot, slot-tab-count       +N (iron / ember), x10 and 2H
  slot-tag-worn, slot-tag-sale                             the gold shield, the crimson swallowtail
  slot-mark-<better|worse|locked|broken>                   round studs
  slot-seal-claimed, slot-corner-<tl|tr|bl|br>, slot-crack, slot-plus
  hero-level-seal                                          the gold seal the hero's level sits on

PNGs are palette-quantised with libimagequant (`pip install imagequant`); without it they are plain RGBA.
"""
import argparse, json, os, sys
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "Hexbound", "Hexbound", "Resources", "Assets.xcassets", "ItemSlots")
SWIFT = os.path.join(ROOT, "Hexbound", "Hexbound", "Theme", "ItemSlotMetrics.swift")

try:
    import imagequant
except ImportError:
    imagequant = None
    print("note: imagequant is not installed — writing unquantised PNGs", file=sys.stderr)

RARITIES = ["common", "uncommon", "rare", "epic", "legendary", "empty"]
BODY_PT = 104          # the largest a slot is drawn (the doll on a wide phone)
# piece -> (asset name, the side that is fixed, its size in points)
PIECES = {
    "bed": ("slot-bed", "h", 76),
    "shelf": ("slot-shelf", "h", 26),
    "tab-level": ("slot-tab-level", "h", 24),
    "tab-level-hot": ("slot-tab-level-hot", "h", 24),
    "tab-count": ("slot-tab-count", "h", 24),
    "tag-worn": ("slot-tag-worn", "h", 32),
    "tag-sale": ("slot-tag-sale", "h", 26),
    "mark-better": ("slot-mark-better", "h", 34),
    "mark-worse": ("slot-mark-worse", "h", 34),
    "mark-locked": ("slot-mark-locked", "h", 34),
    "mark-broken": ("slot-mark-broken", "h", 34),
    "seal-claimed": ("slot-seal-claimed", "h", 60),
    "corner-tl": ("slot-corner-tl", "h", 32),
    "corner-tr": ("slot-corner-tr", "h", 32),
    "corner-bl": ("slot-corner-bl", "h", 32),
    "corner-br": ("slot-corner-br", "h", 32),
    "crack": ("slot-crack", "w", 70),
    "plus": ("slot-plus", "h", 18),
    "level-seal": ("hero-level-seal", "h", 46),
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


def fmt(v):
    return f"{v:.4f}"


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
    meta = json.load(open(os.path.join(src, "item_slots.json")))["frames"]

    # ---- frames: one scale for both axes, so the body is BODY_PT wide
    frames, openings = {}, []
    for r in RARITIES:
        im = Image.open(os.path.join(src, f"frame-{r}.png")).convert("RGBA")
        bx0, bx1, by0, by1 = meta[r]["body"]
        ox, oy, ow, oh = meta[r]["open"]
        body_w, body_h = bx1 - bx0, by1 - by0
        s3 = BODY_PT * 3 / body_w
        im3 = im.resize((round(im.width * s3), round(im.height * s3)), Image.LANCZOS)
        write_set(out, f"slot-frame-{r}", im3)
        # in units of the slot's side: the image's size, and where the slot's top-left corner is inside it.
        # The body is centred on the slot vertically (it is a pixel or two off square).
        frames[r] = dict(width=im.width / body_w, height=im.height / body_w,
                         x=bx0 / body_w, y=by0 / body_w + (body_h / body_w - 1) / 2)
        openings.append(((ow + oh) / 2) / body_w)
    opening = sum(openings) / len(openings)

    # ---- pieces
    aspect = {}
    for piece, (name, side, pt) in PIECES.items():
        im = Image.open(os.path.join(src, piece + ".png")).convert("RGBA")
        if side == "h":
            h3 = round(pt * 3); im3 = im.resize((max(1, round(im.width * h3 / im.height)), h3), Image.LANCZOS)
        else:
            w3 = round(pt * 3); im3 = im.resize((w3, max(1, round(im.height * w3 / im.width))), Image.LANCZOS)
        write_set(out, name, im3)
        aspect[piece] = im.width / im.height

    # ---- Swift
    L = []
    L.append("// Generated by scripts/item_slot_assets.py — do not edit by hand.")
    L.append("// Geometry of the painted item slots (Assets.xcassets/ItemSlots), in units of the slot's side.")
    L.append("")
    L.append("import CoreGraphics")
    L.append("")
    L.append("enum ItemSlotMetrics {")
    L.append("    /// A frame's image: its size, and where the slot's top-left corner sits inside it.")
    L.append("    struct Frame: Sendable {")
    L.append("        let width: CGFloat")
    L.append("        let height: CGFloat")
    L.append("        let x: CGFloat")
    L.append("        let y: CGFloat")
    L.append("    }")
    L.append("")
    for r in RARITIES:
        f = frames[r]
        L.append(f"    static let {r} = Frame(width: {fmt(f['width'])}, height: {fmt(f['height'])}, x: {fmt(f['x'])}, y: {fmt(f['y'])})")
    L.append("")
    L.append("    /// The opening's side (every frame is built the same).")
    L.append(f"    static let opening: CGFloat = {fmt(opening)}")
    L.append("    /// Width ÷ height of the state pieces.")
    for piece, key in (("tab-level", "tabAspect"), ("tab-count", "countTabAspect"), ("tag-worn", "wornTagAspect"), ("tag-sale", "saleTagAspect"),
                       ("shelf", "shelfAspect"), ("crack", "crackAspect")):
        L.append(f"    static let {key}: CGFloat = {fmt(aspect[piece])}")
    L.append("    /// The price shelf's natural height in points (its caps are set against it).")
    L.append(f"    static let shelfHeight: CGFloat = {PIECES['shelf'][2]}")
    L.append("}")
    L.append("")
    with open(a.swift, "w") as f:
        f.write("\n".join(L))

    print(f"{total['files']} files, {total['bytes'] / 1024:.0f} KB -> {out}")
    print(f"opening {opening:.4f} of the slot; frames: " + ", ".join(f"{r} {frames[r]['width']:.3f}x{frames[r]['height']:.3f}" for r in RARITIES))
    print(f"wrote {a.swift}")


if __name__ == "__main__":
    main()
