#!/usr/bin/env python3
"""
The bag as a grid (2026-12-31): frames for things that take more than one cell.

A thing in the bag takes 1x1, 1x2, 2x1, 1x3, 2x2 or 2x3 cells (backend/src/lib/game/bag-grid.ts).
The one-cell frames are the painted item slots (Assets.xcassets/ItemSlots). This script makes the
bigger ones FROM them, so both are one art: the four corners are kept as painted, the rails between
them are repeated (mirrored every other time, so no seam shows) and fitted to the length.

The legendary frame has wings in the middle of its top rail and a laurel in the bottom one. They
are lifted off, the rails under them are rebuilt from the plain side rails, the frame is stretched
like the others, and the wings and the laurel are set back once, in the middle.

Usage:
  python3 scripts/bag_grid_assets.py [--check] [--sheet <png>]

  --check   write nothing; fail if the imagesets or the Swift file are missing or stale in name
  --sheet   also save a contact sheet of every frame, to look at

It also measures how every long picture of a thing lies (a sword is painted from the lower left
to the upper right): the bag stands a long thing upright in a column one cell wide, and along the
diagonal of a tile two cells wide. Run it again after new item art lands.

Reads:   Assets.xcassets/ItemSlots/slot-frame-<rarity>@3x.png, Theme/ItemSlotMetrics.swift,
         Assets.xcassets/Items/*.imageset
Writes:  Assets.xcassets/BagGrid/bag-frame-<rarity>-<w>x<h>.imageset (@1x/@2x/@3x)
         Theme/BagGridMetrics.swift

PNGs are palette-quantised with libimagequant (`pip install imagequant`), as the item slots are.
"""
import argparse
import json
import math
import os
import re
import sys

from PIL import Image, ImageChops

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "Hexbound", "Hexbound", "Resources", "Assets.xcassets")
SLOTS = os.path.join(ASSETS, "ItemSlots")
ITEMS = os.path.join(ASSETS, "Items")
OUT = os.path.join(ASSETS, "BagGrid")
SLOT_METRICS = os.path.join(ROOT, "Hexbound", "Hexbound", "Theme", "ItemSlotMetrics.swift")
SWIFT = os.path.join(ROOT, "Hexbound", "Hexbound", "Theme", "BagGridMetrics.swift")

try:
    import imagequant
except ImportError:
    imagequant = None

RARITIES = ["common", "uncommon", "rare", "epic", "legendary"]
# width x height in cells; the same list as footprintOf() in backend/src/lib/game/bag-grid.ts
SHAPES = [(1, 2), (2, 1), (1, 3), (2, 2), (2, 3)]

CELL_PT = 66        # a cell on the widest phone: six of them and five grooves across 408 pt
GAP_PT = 2          # the groove between two cells
SCALE = 3           # masters are @3x
CORNER = 0.30       # of a slot's side: what is kept as painted at each corner

# The legendary frame's ornaments, in fractions of the slot's side from its top-left corner.
WINGS_X = (0.20, 0.80)      # the wings and their gem
WINGS_BOTTOM = 0.178        # down to the lower edge of the top rail, above the corners' mitres
LAUREL_X = (0.30, 0.70)
LAUREL_TOP = 0.775
FEATHER = 0.035             # how far an ornament's block fades into the rail at its sides

LONG = 1.8                  # a picture this many times longer than wide is turned to fit its tile


def slot_metrics():
    """rarity -> (width, height, x, y) of its frame image in slot sides, from ItemSlotMetrics.swift."""
    text = open(SLOT_METRICS, encoding="utf-8").read()
    found = {}
    for name, w, h, x, y in re.findall(
        r"static let (\w+) = Frame\(width: ([\d.]+), height: ([\d.]+), x: ([\d.]+), y: ([\d.]+)\)", text
    ):
        found[name] = (float(w), float(h), float(x), float(y))
    missing = [r for r in RARITIES if r not in found]
    if missing:
        sys.exit(f"ItemSlotMetrics.swift has no frame for: {', '.join(missing)}")
    return found


def span(cells):
    return cells * CELL_PT + (cells - 1) * GAP_PT


def odd_count(length, target):
    """How many times a rail is repeated: odd, so both ends meet their corners the way they were painted."""
    return min((1, 3, 5, 7, 9, 11), key=lambda n: abs(math.log(max(1e-6, n * length / max(1, target)))))


def run(strip, count, target, horizontal):
    """A rail repeated `count` times, every other one mirrored, then fitted to `target` px along its run."""
    w, h = strip.size
    flip = strip.transpose(Image.FLIP_LEFT_RIGHT if horizontal else Image.FLIP_TOP_BOTTOM)
    if horizontal:
        out = Image.new("RGBA", (w * count, h))
        for i in range(count):
            out.paste(strip if i % 2 == 0 else flip, (i * w, 0))
        return out.resize((max(1, round(target)), h), Image.LANCZOS)
    out = Image.new("RGBA", (w, h * count))
    for i in range(count):
        out.paste(strip if i % 2 == 0 else flip, (0, i * h))
    return out.resize((w, max(1, round(target))), Image.LANCZOS)


def faded(block, feather_px):
    """The block with its left and right edges fading out, so it sits on a rail without a seam."""
    w, h = block.size
    f = max(1, min(int(feather_px), w // 2))
    ramp = Image.new("L", (w, 1), 255)
    px = ramp.load()
    for x in range(f):
        a = round(255 * (x + 0.5) / f)
        px[x, 0] = a
        px[w - 1 - x, 0] = a
    out = block.copy()
    out.putalpha(ImageChops.multiply(out.getchannel("A"), ramp.resize((w, h))))
    return out


class Master:
    """A one-cell frame as painted, with the slot's place inside its image."""

    def __init__(self, rarity, metrics):
        self.rarity = rarity
        self.im = Image.open(os.path.join(SLOTS, f"slot-frame-{rarity}.imageset", f"slot-frame-{rarity}@3x.png")).convert("RGBA")
        mw, _mh, mx, my = metrics[rarity]
        self.side = self.im.width / mw          # the slot's side in master pixels
        self.ox = mx * self.side
        self.oy = my * self.side
        self.wings = None
        self.laurel = None
        if rarity == "legendary":
            self._lift_ornaments()

    def px(self, fx, fy):
        return round(self.ox + fx * self.side), round(self.oy + fy * self.side)

    def _lift_ornaments(self):
        """Takes the wings and the laurel off and leaves plain rails where they were."""
        im, s = self.im, self.side
        W, H = im.size
        # the wings: everything over the top rail between WINGS_X, up to the image's top edge
        x1, _ = self.px(WINGS_X[0], 0)
        x2, yb = self.px(WINGS_X[1], WINGS_BOTTOM)
        self.wings = (faded(im.crop((x1, 0, x2, yb)), FEATHER * s), x1 - self.ox, 0 - self.oy)
        lx1, ly = self.px(LAUREL_X[0], LAUREL_TOP)
        lx2, _ = self.px(LAUREL_X[1], 1)
        self.laurel = (faded(im.crop((lx1, ly, lx2, H)), FEATHER * s), lx1 - self.ox, ly - (self.oy + s))

        clean = im.copy()
        c = CORNER
        # a plain stretch of the left and of the right rail, between the corners
        _, ry1 = self.px(0, c)
        _, ry2 = self.px(0, 1 - c)
        rail_w = round(0.215 * s)
        left = im.crop((round(self.ox - 0.02 * s), ry1, round(self.ox - 0.02 * s) + rail_w, ry2))
        right = im.crop((round(self.ox + s + 0.02 * s) - rail_w, ry1, round(self.ox + s + 0.02 * s), ry2))
        # the left rail turned a quarter clockwise is a top rail (its outer edge up),
        # the right rail turned the same way is a bottom rail (its outer edge down)
        top = left.transpose(Image.ROTATE_270)
        bottom = right.transpose(Image.ROTATE_270)
        tx1, _ = self.px(c - 0.06, 0)
        tx2, _ = self.px(1 - c + 0.06, 0)
        width = tx2 - tx1
        top = top.resize((width, top.height), Image.LANCZOS)
        bottom = bottom.resize((width, bottom.height), Image.LANCZOS)
        # wipe the wings (they rise above the body and overlap the corners' tips) and lay the plain rail
        wx1, _ = self.px(WINGS_X[0] - 0.01, 0)
        wx2, wyb = self.px(WINGS_X[1] + 0.01, 0.0)
        clean.paste((0, 0, 0, 0), (wx1, 0, wx2, max(0, wyb - round(0.012 * s))))
        clean.paste((0, 0, 0, 0), (tx1, round(self.oy - 0.02 * s), tx2, round(self.oy - 0.02 * s) + top.height))
        clean.alpha_composite(top, (tx1, round(self.oy - 0.02 * s)))
        by = round(self.oy + s + 0.02 * s) - bottom.height
        clean.paste((0, 0, 0, 0), (tx1, by, tx2, by + bottom.height))
        clean.alpha_composite(bottom, (tx1, by))
        # the corners go back on top of the new rails: they overlap the rails' ends
        for fx, fy in ((0, 0), (1 - c + 0.045, 0), (0, 1 - c + 0.045), (1 - c + 0.045, 1 - c + 0.045)):
            cx1, cy1 = self.px(fx, fy)
            cx2, cy2 = self.px(fx + c - 0.045, fy + c - 0.045)
            cx1 = 0 if fx == 0 else cx1
            cy1 = 0 if fy == 0 else cy1
            cx2 = W if fx > 0 else cx2
            cy2 = H if fy > 0 else cy2
            piece = im.crop((cx1, cy1, cx2, cy2))
            if fy == 0:
                # the top corners carry the wings' tips above the body: only the body's part comes back
                keep_from = max(0, round(self.oy - 0.012 * s) - cy1)
                mask = Image.new("L", piece.size, 0)
                mask.paste(255, (0, keep_from, piece.width, piece.height))
                # the tips also cross the corner near the rail: keep what lies left/right of the wings
                edge = self.px(WINGS_X[0] if fx == 0 else WINGS_X[1], 0)[0] - cx1
                if fx == 0:
                    mask.paste(255, (0, 0, max(0, edge - round(0.01 * s)), keep_from))
                else:
                    mask.paste(255, (min(piece.width, edge + round(0.01 * s)), 0, piece.width, keep_from))
                alpha = piece.getchannel("A")
                piece.putalpha(Image.composite(alpha, Image.new("L", piece.size, 0), mask))
                # only the diamond plate itself is opaque enough to cover the rail under it
            clean.alpha_composite(piece, (cx1, cy1))
        self.im = clean


def build(master, w, h):
    """The frame for w x h cells: (image @3x, body origin in px)."""
    im, s, ox, oy = master.im, master.side, master.ox, master.oy
    W, H = im.size
    k = CELL_PT * SCALE / s                     # master px -> output px
    c = CORNER * s
    x1, x2 = round(ox + c), round(ox + s - c)
    y1, y2 = round(oy + c), round(oy + s - c)
    tx = round(span(w) * SCALE / k - (x1 - ox) - (ox + s - x2))
    ty = round(span(h) * SCALE / k - (y1 - oy) - (oy + s - y2))
    out = Image.new("RGBA", (x1 + tx + (W - x2), y1 + ty + (H - y2)))
    out.paste(im.crop((0, 0, x1, y1)), (0, 0))
    out.paste(im.crop((x2, 0, W, y1)), (x1 + tx, 0))
    out.paste(im.crop((0, y2, x1, H)), (0, y1 + ty))
    out.paste(im.crop((x2, y2, W, H)), (x1 + tx, y1 + ty))
    top, bottom = im.crop((x1, 0, x2, y1)), im.crop((x1, y2, x2, H))
    left, right = im.crop((0, y1, x1, y2)), im.crop((x2, y1, W, y2))
    nx, ny = odd_count(x2 - x1, tx), odd_count(y2 - y1, ty)
    out.paste(run(top, nx, tx, True), (x1, 0))
    out.paste(run(bottom, nx, tx, True), (x1, y1 + ty))
    out.paste(run(left, ny, ty, False), (0, y1))
    out.paste(run(right, ny, ty, False), (x1 + tx, y1))
    body_w, body_h = (x1 - ox) + tx + (ox + s - x2), (y1 - oy) + ty + (oy + s - y2)
    if master.wings:
        block, dx, dy = master.wings
        centre = ox + body_w / 2
        out.alpha_composite(block, (round(centre - block.width / 2), round(oy + dy)))
    if master.laurel:
        block, dx, dy = master.laurel
        centre = ox + body_w / 2
        out.alpha_composite(block, (round(centre - block.width / 2), round(oy + body_h + dy)))
    size = (round(out.width * k), round(out.height * k))
    return out.resize(size, Image.LANCZOS), (ox * k, oy * k)


def lie(im):
    """How a picture lies: (degrees its long axis leans right of upright, length / width), or None."""
    alpha = im.getchannel("A")
    alpha.thumbnail((96, 96))
    w, h = alpha.size
    px = alpha.load()
    total = sx = sy = 0.0
    points = []
    for y in range(h):
        for x in range(w):
            a = px[x, y]
            if a > 50:
                points.append((x, y, a))
                total += a
                sx += a * x
                sy += a * y
    if len(points) < 20:
        return None
    cx, cy = sx / total, sy / total
    cxx = cyy = cxy = 0.0
    for x, y, a in points:
        dx, dy = x - cx, y - cy
        cxx += a * dx * dx
        cyy += a * dy * dy
        cxy += a * dx * dy
    cxx, cyy, cxy = cxx / total, cyy / total, cxy / total
    # the bigger eigenvalue of the covariance and its direction
    mean, diff = (cxx + cyy) / 2, (cxx - cyy) / 2
    root = math.hypot(diff, cxy)
    big, small = mean + root, max(1e-6, mean - root)
    vx, vy = (big - cyy, cxy) if abs(cxy) > 1e-9 else ((1.0, 0.0) if cxx >= cyy else (0.0, 1.0))
    if vy > 0:
        vx, vy = -vx, -vy               # the end that is higher in the picture stays up
    return math.degrees(math.atan2(vx, -vy)), math.sqrt(big / small)


def lies():
    """image key -> (lean, long) for every long picture in Assets.xcassets/Items."""
    found = {}
    if not os.path.isdir(ITEMS):
        return found
    for d in sorted(os.listdir(ITEMS)):
        if not d.endswith(".imageset"):
            continue
        files = [f for f in os.listdir(os.path.join(ITEMS, d)) if f.lower().endswith(".png")]
        if not files:
            continue
        best = max(files, key=lambda f: os.path.getsize(os.path.join(ITEMS, d, f)))
        measured = lie(Image.open(os.path.join(ITEMS, d, best)).convert("RGBA"))
        if measured and measured[1] >= LONG:
            found[d[:-len(".imageset")]] = measured
    return found


def quantise(im):
    if imagequant is None or im.mode != "RGBA":
        return im
    return imagequant.quantize_pil_image(im, dithering_level=0.7, max_colors=256, min_quality=0, max_quality=100)


def write_set(name, im3):
    """im3 is the @3x image; @2x and @1x are downscaled from it. Returns bytes written."""
    d = os.path.join(OUT, f"{name}.imageset")
    os.makedirs(d, exist_ok=True)
    images, total = [], 0
    for scale in (1, 2, 3):
        im = im3 if scale == 3 else im3.resize(
            (max(1, round(im3.width * scale / 3)), max(1, round(im3.height * scale / 3))), Image.LANCZOS)
        fn = f"{name}@{scale}x.png" if scale > 1 else f"{name}.png"
        path = os.path.join(d, fn)
        quantise(im).save(path, optimize=True)
        total += os.path.getsize(path)
        images.append({"filename": fn, "idiom": "universal", "scale": f"{scale}x"})
    with open(os.path.join(d, "Contents.json"), "w") as f:
        json.dump({"images": images, "info": {"author": "xcode", "version": 1}}, f, indent=2)
        f.write("\n")
    return total


def swift(metrics, long_things):
    lines = [
        "// Generated by scripts/bag_grid_assets.py — do not edit by hand.",
        "// Geometry of the frames of the bag's grid (Assets.xcassets/BagGrid), in units of a cell's side.",
        "",
        "import CoreGraphics",
        "",
        "enum BagGridMetrics {",
        "    /// The groove between two cells, in cell sides. The frames are cut for this groove:",
        "    /// the grid draws it at exactly this share of a cell.",
        f"    static let gap: CGFloat = {GAP_PT / CELL_PT:.4f}",
        "",
        "    /// A frame's image: its size, and where the thing's top-left corner sits inside it.",
        "    struct Frame: Sendable {",
        "        let width: CGFloat",
        "        let height: CGFloat",
        "        let x: CGFloat",
        "        let y: CGFloat",
        "    }",
        "",
        "    /// `\"<rarity>-<w>x<h>\"` → the frame `bag-frame-<rarity>-<w>x<h>`.",
        "    static let frames: [String: Frame] = [",
    ]
    for key in sorted(metrics):
        w, h, x, y = metrics[key]
        lines.append(f"        \"{key}\": Frame(width: {w:.4f}, height: {h:.4f}, x: {x:.4f}, y: {y:.4f}),")
    lines += [
        "    ]",
        "",
        "    /// How a long picture of a thing lies: degrees its long axis leans to the right of upright",
        "    /// (the end that is higher in the picture stays up), and how many times longer than wide it is.",
        "    struct Lie: Sendable {",
        "        let lean: CGFloat",
        "        let long: CGFloat",
        "    }",
        "",
        "    /// Image key → how it lies. Only the long ones: anything else is drawn as it is painted.",
        "    static let lies: [String: Lie] = [",
    ]
    for key in sorted(long_things):
        lean, long = long_things[key]
        lines.append(f"        \"{key}\": Lie(lean: {lean:.1f}, long: {long:.2f}),")
    lines += ["    ]", "}", ""]
    return "\n".join(lines)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--sheet")
    args = ap.parse_args()

    names = [f"bag-frame-{r}-{w}x{h}" for r in RARITIES for (w, h) in SHAPES]
    if args.check:
        problems = [n for n in names if not all(
            os.path.exists(os.path.join(OUT, f"{n}.imageset", f"{n}{s}.png")) for s in ("", "@2x", "@3x"))]
        text = open(SWIFT, encoding="utf-8").read() if os.path.exists(SWIFT) else ""
        problems += [f"BagGridMetrics.swift: {n[len('bag-frame-'):]}" for n in names if f"\"{n[len('bag-frame-'):]}\"" not in text]
        if problems:
            print("bag grid frames are missing: " + ", ".join(problems), file=sys.stderr)
            sys.exit(1)
        print(f"bag grid frames: {len(names)} imagesets and their metrics are in place")
        return

    if imagequant is None:
        print("note: imagequant is not installed — writing unquantised PNGs", file=sys.stderr)
    slots = slot_metrics()
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, "Contents.json"), "w") as f:
        json.dump({"info": {"author": "xcode", "version": 1}}, f, indent=2)
        f.write("\n")

    metrics, total, tiles = {}, 0, []
    cell = CELL_PT * SCALE
    for rarity in RARITIES:
        master = Master(rarity, slots)
        for (w, h) in SHAPES:
            im, (ox, oy) = build(master, w, h)
            total += write_set(f"bag-frame-{rarity}-{w}x{h}", im)
            metrics[f"{rarity}-{w}x{h}"] = (im.width / cell, im.height / cell, ox / cell, oy / cell)
            tiles.append((f"{rarity} {w}x{h}", im))
    long_things = lies()
    if not long_things:
        sys.exit("no item art found in Assets.xcassets/Items: the table of how long things lie would be empty")
    with open(SWIFT, "w", encoding="utf-8") as f:
        f.write(swift(metrics, long_things))
    print(f"wrote {len(metrics)} frames ({total / 1024:.0f} KB in {len(metrics) * 3} files), "
          f"{len(long_things)} long things and {os.path.relpath(SWIFT, ROOT)}")

    if args.sheet:
        per_row = len(SHAPES)
        pad = 24
        col_w = max(t.width for _, t in tiles) + pad
        row_h = max(t.height for _, t in tiles) + pad
        rows = math.ceil(len(tiles) / per_row)
        sheet = Image.new("RGBA", (col_w * per_row + pad, row_h * rows + pad), (28, 28, 36, 255))
        for i, (_, t) in enumerate(tiles):
            sheet.alpha_composite(t, (pad + (i % per_row) * col_w, pad + (i // per_row) * row_h))
        sheet.convert("RGB").save(args.sheet)


if __name__ == "__main__":
    main()
