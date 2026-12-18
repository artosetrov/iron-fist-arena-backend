#!/usr/bin/env python3
"""
Build the painted item-card frames and card face (docs/08_prompts/ITEM_CARD_FRAMES_PROMPTS.md).

Each keyed frame (1080 px wide, transparent outside the metalwork) is re-laid for a
370 pt card at @3x: the corners, the crest and the bottom ornament keep one scale, the
bars between them are filled from a plain column, and the side rails are the frame's own
plain middle section tiled with mirrored copies (no seam, no banding). The client
stretches only the rails and the plain bars (`Image.resizable(capInsets:)`), so the card
can be any height.

Usage:
  python3 scripts/item_card_frames.py <dir>

<dir> holds the keyed raws as frame-<rarity>.png (or .webp) and card-face.jpg (the raw
texture, 1080 x 1935). Writes
  Hexbound/Hexbound/Resources/Assets.xcassets/ItemCardFrames/item-frame-<rarity>.imageset
  Hexbound/Hexbound/Resources/Assets.xcassets/item-card-face.imageset
and prints the numbers `ItemModalCardStyle` needs (cap insets, crest rise, ornament drop).

New art: measure the piece positions again (PIECES below: corner widths, crest span,
plain columns, band heights, rail widths in source px) before running this.
"""
import json
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "Hexbound/Hexbound/Resources/Assets.xcassets")

CARD_W, NOM_H, S = 370, 620, 3   # card width in pt, nominal height in pt, scale
RAIL_PT = 26.0                   # every rarity's side rail is about 26 pt on screen

# Measured on the shipped raws (source px at 1080 wide).
PIECES = {
    "common": dict(tl=229, crestL=302, crestR=776, tr=849, tfx=265, topH=266,
                   bl=222, bcL=303, bcR=777, br=856, bfx=262, botH=254, railL=205, railR=205),
    "uncommon": dict(tl=323, crestL=426, crestR=650, tr=754, tfx=374, topH=243,
                     bl=325, bcL=537, bcR=542, br=754, bfx=431, botH=208, railL=189, railR=191),
    "rare": dict(tl=197, crestL=342, crestR=733, tr=881, tfx=269, topH=252,
                 bl=193, bcL=341, bcR=738, br=886, bfx=267, botH=196, railL=152, railR=153),
    "epic": dict(tl=202, crestL=198, crestR=880, tr=877, tfx=200, topH=419,
                 bl=381, bcL=441, bcR=637, br=698, bfx=411, botH=322, railL=129, railR=129),
    "legendary": dict(tl=342, crestL=349, crestR=727, tr=735, tfx=345, topH=303,
                      bl=239, bcL=411, bcR=666, br=841, bfx=325, botH=257, railL=98, railR=99),
}
# Keyed on green: pull the green spill out of the edges.
GREEN_KEYED = {"epic"}


def runs(column):
    out, start = [], None
    for i, v in enumerate(column):
        if v and start is None:
            start = i
        if not v and start is not None:
            out.append((start, i))
            start = None
    if start is not None:
        out.append((start, len(column)))
    return out


def render(rarity, src):
    p = PIECES[rarity]
    W, H = src.size
    alpha = np.array(src)[:, :, 3] > 128
    top_runs = [r for r in runs(alpha[:, p["tfx"] + 3]) if r[0] < H / 2]
    bot_runs = [r for r in runs(alpha[:, p["bfx"] + 3]) if r[0] > H / 2]
    bar_top0, bar_bot1 = top_runs[0][0], bot_runs[-1][1]
    mid = alpha[H // 2, :]
    xs = np.where(mid)[0]
    rail = ((xs[xs < W / 2].max() + 1 - xs.min()) + (xs.max() + 1 - xs[xs > W / 2].min())) / 2
    k = RAIL_PT / rail
    K = k * S
    rise, drop = bar_top0 * k, (H - bar_bot1) * k
    Wo, Ho = CARD_W * S, round((NOM_H + rise + drop) * S)
    out = Image.new("RGBA", (Wo, Ho), (0, 0, 0, 0))
    tb, bb = round(p["topH"] * K), round(p["botH"] * K)

    def piece(box, size):
        return src.crop(box).resize((max(1, round(size[0])), max(1, round(size[1]))), Image.LANCZOS)

    # Rails: the plain middle section at native scale, tiled with mirrored copies.
    for side in ("L", "R"):
        box = (0, p["topH"], p["railL"], H - p["botH"]) if side == "L" else (W - p["railR"], p["topH"], W, H - p["botH"])
        strip = src.crop(box)
        strip = strip.resize((round(strip.size[0] * K), round(strip.size[1] * K)), Image.LANCZOS)
        need = Ho - tb - bb
        tile = Image.new("RGBA", (strip.size[0], need + 2 * strip.size[1]), (0, 0, 0, 0))
        y, flip = 0, False
        while y < need:
            tile.alpha_composite(strip.transpose(Image.FLIP_TOP_BOTTOM) if flip else strip, (0, y))
            y += strip.size[1]
            flip = not flip
        tile = tile.crop((0, 0, strip.size[0], need))
        out.alpha_composite(tile, (0 if side == "L" else Wo - tile.size[0], tb))

    def band(y0, y1, left_end, cL, cR, right_start, fx, dest_y, dest_h):
        column = src.crop((fx, y0, fx + 6, y1))
        lw, cw, rw = left_end * K, (cR - cL) * K, (W - right_start) * K
        cx0 = (Wo - cw) / 2
        for x0, x1 in ((lw - 2, cx0 + 2), (cx0 + cw - 2, Wo - rw + 2)):
            if x1 - x0 > 0:
                out.alpha_composite(column.resize((round(x1 - x0), dest_h), Image.LANCZOS), (round(x0), dest_y))
        out.alpha_composite(piece((0, y0, left_end, y1), (lw, dest_h)), (0, dest_y))
        out.alpha_composite(piece((right_start, y0, W, y1), (rw, dest_h)), (round(Wo - rw), dest_y))
        out.alpha_composite(piece((cL, y0, cR, y1), (cw, dest_h)), (round(cx0), dest_y))

    band(0, p["topH"], p["tl"], p["crestL"], p["crestR"], p["tr"], p["tfx"], 0, tb)
    band(H - p["botH"], H, p["bl"], p["bcL"], p["bcR"], p["br"], p["bfx"], Ho - bb, bb)

    if rarity in GREEN_KEYED:
        a = np.array(out).astype(np.int16)
        m = np.maximum(a[..., 0], a[..., 2])
        a[..., 1] = np.where(a[..., 1] > m, m, a[..., 1])
        out = Image.fromarray(a.clip(0, 255).astype(np.uint8), "RGBA")

    caps = dict(top=tb / S, leading=round(p["railL"] * K) / S, bottom=bb / S, trailing=round(p["railR"] * K) / S)
    return out, caps, round(rise, 1), round(drop, 1)


def write_imageset(folder, name, im3, ext):
    d = os.path.join(folder, f"{name}.imageset")
    os.makedirs(d, exist_ok=True)
    try:
        import imagequant  # optional: palette PNGs at a third of the size
    except ImportError:
        imagequant = None
    images = []
    W, H = im3.size
    for scale in (1, 2, 3):
        im = im3 if scale == 3 else im3.resize((round(W * scale / 3), round(H * scale / 3)), Image.LANCZOS)
        filename = f"{name}{'' if scale == 1 else f'@{scale}x'}.{ext}"
        path = os.path.join(d, filename)
        if ext == "png":
            if imagequant is not None:
                im = imagequant.quantize_pil_image(im, dithering_level=1.0, max_quality=95, min_quality=70)
            im.save(path, optimize=True)
        else:
            im.convert("RGB").save(path, quality=82, optimize=True)
        images.append({"filename": filename, "idiom": "universal", "scale": f"{scale}x"})
    with open(os.path.join(d, "Contents.json"), "w") as f:
        json.dump({"images": images, "info": {"author": "xcode", "version": 1}}, f, indent=2)


def card_face(raw):
    """The texture with its arcane circle centred behind the art; mirrored below."""
    W, H = 318 * S, 700 * S
    cx, cy = W // 2, 123 * S          # art centre, 123 pt below the face's top edge
    out = Image.new("RGB", (W, H))
    ox, oy = cx - raw.size[0] // 2, cy - round(raw.size[1] * 0.4796)
    out.paste(raw, (ox, oy))
    out.paste(raw.transpose(Image.FLIP_TOP_BOTTOM), (ox, oy + raw.size[1]))
    return out


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    src_dir = sys.argv[1]
    frames_dir = os.path.join(ASSETS, "ItemCardFrames")
    os.makedirs(frames_dir, exist_ok=True)
    with open(os.path.join(frames_dir, "Contents.json"), "w") as f:
        json.dump({"info": {"author": "xcode", "version": 1}, "properties": {"provides-namespace": False}}, f, indent=2)
    for rarity in PIECES:
        path = next((os.path.join(src_dir, f"frame-{rarity}.{e}") for e in ("png", "webp")
                     if os.path.exists(os.path.join(src_dir, f"frame-{rarity}.{e}"))), None)
        if path is None:
            print(f"skip {rarity}: no frame-{rarity}.png/.webp")
            continue
        im, caps, rise, drop = render(rarity, Image.open(path).convert("RGBA"))
        write_imageset(frames_dir, f"item-frame-{rarity}", im, "png")
        print(f"{rarity}: capInsets {caps}  crestRise {rise}  ornamentDrop {drop}")
    face = os.path.join(src_dir, "card-face.jpg")
    if os.path.exists(face):
        write_imageset(ASSETS, "item-card-face", card_face(Image.open(face).convert("RGB")), "jpg")
        print("card face written")


if __name__ == "__main__":
    main()
