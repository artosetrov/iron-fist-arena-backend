#!/usr/bin/env python3
"""
Cut the arena spoils card's sheet into its three painted pieces.

The sheet (docs/08_prompts/ARENA_SPOILS_PROMPTS.md) holds, on a flat green key:
a blank bounty notice on two nails (left half), a cross slashed in blood (top
right) and a blank wax seal (bottom right). This keys it with the steps of
ingest_generated_sprite.py, cuts the three, and writes

  Assets.xcassets/RewardArt/reward-bounty-notice   200 x 283 pt
  Assets.xcassets/RewardArt/reward-bounty-cross    160 x 159 pt
  Assets.xcassets/RewardArt/reward-seal-blank       60 x  60 pt

each at @1x / @2x / @3x. The notice's portrait window is measured on the cut
and printed: its shares of the painting are ArenaSpoilsLayout.window* in
Views/Components/ArenaSpoils.swift. If a new sheet moves the window, paste
the printed shares there.

Usage:
  python3 scripts/arena_spoils_assets.py <sheet.png> [--out <RewardArt folder>]
"""
import argparse, json, os, sys
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ingest_generated_sprite as ing  # noqa: E402

try:
    import imagequant
except ImportError:
    imagequant = None

KEY = (0, 255, 0)
SHEET = (4992, 3328)
# name -> (region of the sheet, width of the keyed master in px, points wide at @1x)
PIECES = {
    "reward-bounty-notice": ((0, 0, 2700, 3328), 690, 200),
    "reward-bounty-cross": ((2800, 0, 4992, 1760), 560, 160),
    "reward-seal-blank": ((2800, 1800, 4992, 3328), 320, 60),
}
MARGIN = 10  # px of clear margin round each master


def keyed_master(sheet, box, width, bloody):
    """One piece, keyed and cropped to its content, `width` px wide plus the margin."""
    sx, sy = sheet.width / SHEET[0], sheet.height / SHEET[1]
    region = sheet.crop((round(box[0] * sx), round(box[1] * sy), round(box[2] * sx), round(box[3] * sy)))
    rgba = ing.key_out(region, KEY)
    rgba = ing.unmix_key_haze(rgba, KEY)
    if bloody:
        # Fine droplets come out olive (blood blended into the green key): the
        # same repair as the duel's blood marks (DUEL_BLOOD_MARKS_PROMPTS.md).
        r, g, b, a = (rgba[..., i] for i in range(4))
        opaque = a > 0.05
        olive = opaque & (g >= 0.75 * r) & (b <= 0.7 * g) & (np.maximum(r, g) > 70 / 255)
        blood = opaque & (r > 0.25) & (g < 0.45 * r)
        if olive.any() and blood.any():
            colour = np.median(rgba[blood][:, :3], axis=0)
            light = (0.5 * r + 0.5 * g)[olive]
            rgba[olive, :3] = np.clip(colour[None, :] * (light[:, None] / max(colour.mean(), 1e-3)) * 0.9, 0, 1)
            print(f"  olive droplets recoloured: {int(olive.sum())} px")
    rgba = ing.bleed(rgba)
    ys, xs = np.where(rgba[..., 3] > 0.02)
    if len(ys) == 0:
        sys.exit("nothing left after keying: is the background the green key?")
    crop = ing.to_image(rgba[ys.min():ys.max() + 1, xs.min():xs.max() + 1])
    px = np.asarray(crop).astype(float) / 255
    residue = (px[..., 3] > 0.5) & (px[..., 1] > 0.55) & (np.maximum(px[..., 0], px[..., 2]) < 0.35)
    if residue.sum() / max(1, (px[..., 3] > 0.5).sum()) > 0.01:
        print("  WARNING: the background was not flat (key-coloured pixels survive): regenerate the sheet")
    scaled = crop.resize((width, round(crop.height * width / crop.width)), Image.LANCZOS)
    master = Image.new("RGBA", (scaled.width + 2 * MARGIN, scaled.height + 2 * MARGIN), (0, 0, 0, 0))
    master.paste(scaled, (MARGIN, MARGIN))
    return master


def window_shares(master):
    """The notice's portrait window: inside its inner ink line, as shares of the painting."""
    a = np.asarray(master).astype(int)
    dark = (a[..., :3].sum(-1) < 200) & (a[..., 3] > 200)
    w, h = master.size
    cols = dark[h // 5: 3 * h // 5].sum(0)
    rows = dark[:, w // 4: 3 * w // 4].sum(1)
    strong_cols = [i for i, v in enumerate(cols) if v > 0.35 * (2 * h // 5)]
    strong_rows = [i for i, v in enumerate(rows) if v > 0.35 * (w // 2)]
    left = [c for c in strong_cols if w * 0.08 < c < w * 0.3]
    right = [c for c in strong_cols if w * 0.7 < c < w * 0.92]
    top = [r for r in strong_rows if h * 0.08 < r < h * 0.3]
    bottom = [r for r in strong_rows if h * 0.5 < r < h * 0.8]
    if not (left and right and top and bottom):
        print("  the window's ink line was not found: measure it by hand")
        return
    x0, x1, y0, y1 = max(left) + 2, min(right) - 2, max(top) + 2, min(bottom) - 2
    print(f"  portrait window: x {x0}..{x1}, y {y0}..{y1} of {w} x {h}")
    print(f"  ArenaSpoilsLayout: windowLeft {x0}/{w}, windowTop {y0}/{h}, "
          f"windowWidth {x1 - x0}/{w}, windowHeight {y1 - y0}/{h}")


def write_imageset(master, name, points, out):
    folder = os.path.join(out, f"{name}.imageset")
    os.makedirs(folder, exist_ok=True)
    images = []
    for scale in (1, 2, 3):
        width = points * scale
        picture = master.resize((width, round(master.height * width / master.width)), Image.LANCZOS)
        if imagequant is not None:
            try:
                picture = imagequant.quantize_pil_image(picture, dithering_level=1.0, max_colors=256,
                                                        min_quality=70, max_quality=95)
            except RuntimeError:
                print(f"  {name} @{scale}x: palette below the quality floor, kept lossless")
        filename = f"{name}.png" if scale == 1 else f"{name}@{scale}x.png"
        picture.save(os.path.join(folder, filename))
        images.append({"filename": filename, "idiom": "universal", "scale": f"{scale}x"})
        print(f"  {filename}: {picture.width} x {picture.height}")
    with open(os.path.join(folder, "Contents.json"), "w") as f:
        json.dump({"images": images, "info": {"author": "xcode", "version": 1}}, f, indent=2)
        f.write("\n")


def main():
    here = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    default_out = os.path.join(here, "Hexbound", "Hexbound", "Resources", "Assets.xcassets", "RewardArt")
    ap = argparse.ArgumentParser()
    ap.add_argument("sheet")
    ap.add_argument("--out", default=default_out)
    args = ap.parse_args()
    if imagequant is None:
        print("note: imagequant is not installed, the PNGs stay lossless (pip install imagequant)")

    sheet = Image.open(args.sheet).convert("RGB")
    for name, (box, width, points) in PIECES.items():
        print(name)
        master = keyed_master(sheet, box, width, bloody=name != "reward-bounty-notice")
        if name == "reward-bounty-notice":
            window_shares(master)
        write_imageset(master, name, points, args.out)


if __name__ == "__main__":
    main()
