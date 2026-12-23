#!/usr/bin/env python3
"""
Forged UI kit «Плита» (2026-12-18): turn the kit's cut masters into Assets.xcassets/ForgedKit and
write the geometry `ForgedPlate`, `ForgedPanel`, `ForgedProgressBar` and `ForgedSeal` draw with.

Input: a folder of masters (alpha PNGs, already keyed and cut — docs/08_prompts/UI_KIT_PROMPTS.md
lists the Higgsfield jobs and how each sheet is cut). On Art's Mac: `User/UIKit/masters/`.

Usage:
  python3 scripts/ui_kit_assets.py <masters dir> [--out <ForgedKit folder>] [--swift <ForgedKitMetrics.swift>]

Writes @1x/@2x/@3x imagesets, all named `fk-…`:
  plates    fk-plate-<family>[-pressed]-<l|m|r>, fk-plate-disabled-*, fk-plate-smoke-disabled-*   56 pt tall;
            l / r = end caps whose inner edge fades out, m = a tile that repeats under them
  icons     fk-icon-<iron|gold|round>[-pressed|-disabled]                                         56 pt
  panel     fk-panel (30 pt corners), fk-panel-sm (22 pt)       9-slice: corners fixed, edges and face tile
  divider   fk-divider-<l|m|r>, fk-divider-boss                 12 pt rail, 3-part like the plates
  bar       fk-bar-frame-<l|m|r> (30 pt), fk-bar-fill, fk-bar-bed (20 pt strips that repeat)
  controls  fk-switch-<on|off>, fk-mark-cross
  seal      fk-seal-<frame|gear|dial|core>                      square, centred on the part's own axis

PNGs are palette-quantised with libimagequant (`pip install imagequant`), about a third of the
RGBA size and the same to the eye; without it they are written as plain RGBA.
"""
import argparse, json, os, sys
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "Hexbound", "Hexbound", "Resources", "Assets.xcassets", "ForgedKit")
SWIFT = os.path.join(ROOT, "Hexbound", "Hexbound", "Theme", "ForgedKitMetrics.swift")

try:
    import imagequant
except ImportError:                                   # still works, just heavier
    imagequant = None
    print("note: imagequant is not installed — writing unquantised PNGs", file=sys.stderr)

# Families a button style or a label uses today. The masters hold more (emerald, violet); add a
# family here when code starts to draw it, so the bundle carries nothing unused.
FAMILIES = ["gold", "iron", "smoke", "crimson", "cobalt", "amethyst", "ember"]
PLATE_PT = 56
SEAL_PT = 180                 # the tallest the seal is drawn (LoadingOverlay)
# seal layers, ÷ the seal's height S (the hex frame point to point = 1496 px in the master sheet)
SEAL = {"frame": 1512 / 1496,               # the frame's sprite carries a small pad
        "gear": 1.10 * 1350 / 1496,         # scaled so its root circle sits on the frame's flats: only teeth show
        "dial": (362 / 1781) * 3582 / 1496, # its outer edge tucks under the frame's hole rim
        "core": 0.3865 * 1108 / 1496}       # its bezel covers the dial's inner edge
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


def at_height(src, name, pt):
    """The master scaled so it stands `pt` points tall (returned @3x)."""
    im = Image.open(os.path.join(src, name + ".png")).convert("RGBA")
    h3 = round(pt * 3)
    return im.resize((max(1, round(im.width * h3 / im.height)), h3), Image.LANCZOS), im.size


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
    G = {}

    # ---- plates ----
    stems = []
    for fam in FAMILIES:
        stems += [f"plate-{fam}", f"plate-{fam}-pressed"]
    stems += ["plate-disabled", "plate-smoke-disabled"]
    for stem in stems:
        for part in "lmr":
            im3, size = at_height(src, f"{stem}-{part}", PLATE_PT)
            write_set(out, f"fk-{stem}-{part}", im3)
            if stem == "plate-gold":
                G["plate_" + part] = size[0] / size[1]

    # ---- icon plates ----
    for kind in ("iron", "gold", "round"):
        for st in ("", "-pressed", "-disabled"):
            im = Image.open(os.path.join(src, f"icon-{kind}{st}.png")).convert("RGBA")
            write_set(out, f"fk-icon-{kind}{st}", im.resize((PLATE_PT * 3, PLATE_PT * 3), Image.LANCZOS))

    # ---- panel: a square atlas, corner | tile | corner; the slice is 2/7 of its side ----
    panel = Image.open(os.path.join(src, "panel.png")).convert("RGBA")
    assert panel.width == panel.height
    for name, corner in (("fk-panel", 30), ("fk-panel-sm", 22)):
        side3 = round(corner * 3 * panel.width / 120)            # the master's slice is 120 px of 420
        write_set(out, name, panel.resize((side3, side3), Image.LANCZOS))
        G[name.replace("fk-", "").replace("-", "_") + "_side"] = side3 / 3

    # ---- divider ----
    RAIL = 12
    for part in "lmr":
        im3, size = at_height(src, f"divider-{part}", RAIL)
        write_set(out, f"fk-divider-{part}", im3)
        G["divider_" + part] = size[0] / size[1]
    boss = Image.open(os.path.join(src, "divider-boss.png")).convert("RGBA")
    rail_px = Image.open(os.path.join(src, "divider-m.png")).height
    k = RAIL * 3 / rail_px
    write_set(out, "fk-divider-boss", boss.resize((round(boss.width * k), round(boss.height * k)), Image.LANCZOS))
    G["divider_boss_w"], G["divider_boss_h"] = boss.width / rail_px, boss.height / rail_px

    # ---- progress bar ----
    for part in "lmr":
        im3, size = at_height(src, f"bar-frame-{part}", 30)
        write_set(out, f"fk-bar-frame-{part}", im3)
        G["bar_" + part] = size[0] / size[1]
    for strip in ("fill", "bed"):
        im3, _ = at_height(src, f"bar-{strip}", 20)
        write_set(out, f"fk-bar-{strip}", im3)
    # a grey copy of the fill, for bars that are tinted in code (stamina, XP by tier …)
    fill = Image.open(os.path.join(src, "bar-fill.png")).convert("RGBA")
    grey = fill.convert("LA").convert("RGBA")
    lo, hi = grey.convert("L").getextrema()
    lut = [min(255, round(150 + (v - lo) * 105 / max(1, hi - lo))) for v in range(256)]   # keep the paint's relief, lift it to near white
    r, g, b, alpha = grey.split()
    grey = Image.merge("RGBA", (r.point(lut), g.point(lut), b.point(lut), alpha))
    h3 = 60
    write_set(out, "fk-bar-fill-neutral", grey.resize((round(grey.width * h3 / grey.height), h3), Image.LANCZOS))

    # ---- controls ----
    # The masters also hold a red stud and check / plus marks; they join when a view draws them.
    for name, pt in (("switch-on", 32), ("switch-off", 32), ("mark-cross", 24)):
        im3, size = at_height(src, name, pt)
        write_set(out, "fk-" + name, im3)
        if name == "switch-on":
            G["switch"] = size[0] / size[1]

    # ---- seal ----
    for part, ratio in SEAL.items():
        side3 = round(ratio * SEAL_PT * 3)
        im = Image.open(os.path.join(src, f"seal-{part}.png")).convert("RGBA")
        assert im.width == im.height, part
        write_set(out, f"fk-seal-{part}", im.resize((side3, side3), Image.LANCZOS))

    swift = f"""//
//  ForgedKitMetrics.swift
//  Hexbound
//
//  Generated by scripts/ui_kit_assets.py from the kit's masters — do not edit by hand.
//  Regenerate it together with Assets.xcassets/ForgedKit when the art changes.
//

import CoreGraphics

enum ForgedKitMetrics {{
    // MARK: Plates — every value ÷ the plate's height

    /// Width of an end cap's sprite. Its inner part fades out over the tile.
    static let plateCap: CGFloat = {G['plate_l']:.4f}
    /// How much of a cap is solid; the tile runs between the two solid parts.
    static let plateCapSolid: CGFloat = 0.6817
    /// Width of one tile of the plate's middle.
    static let plateTile: CGFloat = {G['plate_m']:.4f}
    /// The end rivets: distance from the plate's end, and their two heights.
    static let plateRivetX: CGFloat = 0.269
    static let plateRivetYs: [CGFloat] = [0.317, 0.672]
    /// The face inside the rim (top, bottom, each side).
    static let plateFaceTop: CGFloat = 0.115
    static let plateFaceBottom: CGFloat = 0.12
    static let plateFaceSide: CGFloat = 0.11
    /// The plates are drawn for this height; smaller sizes scale the same art.
    static let plateDesignHeight: CGFloat = {PLATE_PT}

    // MARK: Panel — points

    static let panelCorner: CGFloat = 30
    static let panelCornerSmall: CGFloat = 22

    // MARK: Divider — ÷ the rail's height

    static let dividerCap: CGFloat = {G['divider_l']:.4f}
    static let dividerCapSolid: CGFloat = 1.2409
    static let dividerTile: CGFloat = {G['divider_m']:.4f}
    static let dividerBossWidth: CGFloat = {G['divider_boss_w']:.4f}
    static let dividerBossHeight: CGFloat = {G['divider_boss_h']:.4f}
    static let dividerRailHeight: CGFloat = 12

    // MARK: Progress bar — ÷ the bar's height

    static let barCap: CGFloat = {G['bar_l']:.4f}
    static let barCapSolid: CGFloat = 0.9002
    static let barTile: CGFloat = {G['bar_m']:.4f}
    /// The frame's rails, and where its window starts at each end.
    static let barRimTop: CGFloat = 0.3504
    static let barRimBottom: CGFloat = 0.3321
    static let barHollowLeading: CGFloat = 0.4112
    static let barHollowTrailing: CGFloat = 0.4100

    // MARK: Switch

    static let switchAspect: CGFloat = {G['switch']:.4f}

    // MARK: Seal — every value ÷ the seal's height

    static let sealFrame: CGFloat = {SEAL['frame']:.4f}
    static let sealGear: CGFloat = {SEAL['gear']:.4f}
    static let sealDial: CGFloat = {SEAL['dial']:.4f}
    static let sealCore: CGFloat = {SEAL['core']:.4f}
    /// The six rivets stand on this circle, one at every corner of the hex.
    static let sealRivetRadius: CGFloat = {500 / 1496:.4f}
    static let sealGearTeeth = 24
}}
"""
    with open(a.swift, "w") as f:
        f.write(swift)
    print(f"{total['files']} files, {total['bytes'] / 1024:.0f} KB -> {out}")
    print("geometry ->", a.swift)


if __name__ == "__main__":
    main()
