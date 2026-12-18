#!/usr/bin/env python3
"""
Forged HP bars (2026-12-18): cut the painted kit into Assets.xcassets/HPBars and print the
geometry `ForgedHPBarStyle` needs.

Input: a folder of keyed masters (alpha PNGs, 4096 px wide) as made from the Higgsfield jobs
listed in docs/08_prompts/HP_BARS_PROMPTS.md, plus `frames_geom.json` (per frame: bbox, rail
top/bottom, Lc..Rc = the plain rail that may stretch, window rect). On Art's Mac:
`User/HPBars/masters/`.

Usage:
  python3 scripts/hp_bar_assets.py <masters dir> [--out Hexbound/Hexbound/Resources/Assets.xcassets/HPBars]

Writes @1x/@2x/@3x imagesets:
  frames   hp-frame-{hero,foe,boss,boss-enraged,compact}   3-slice: the end caps never stretch
  fills    hp-fill-{blood,blood-low,empty,neutral,steel}    JPG, 20 pt tall, cross-faded so copies tile
  cracks   hp-cracks                                        ink cracks over the window (low HP)
  strips   hp-fx-{frost-top,frost-bottom,ooze-top,ooze-bottom,burn-top,bleed-bottom}  20 pt tall
  badges   hp-status-{poison,bleed,burn,freeze,stun,taunt,guard,regen}               28 pt
  notch    hp-boss-notch                                    50 pt tall
"""
import argparse, json, os
import numpy as np
from PIL import Image, ImageOps
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "Hexbound", "Hexbound", "Resources", "Assets.xcassets", "HPBars")
RAILS = {"hero": 30, "foe": 30, "boss": 34, "boss-enraged": 34}
geom_swift = {}


def lanczos(im, w, h):
    return im.resize((max(1, round(w)), max(1, round(h))), Image.LANCZOS)


def write_set(name, im3, jpg=False):
    """im3 is the @3x image; @2x and @1x are downscaled from it."""
    d = os.path.join(OUT, f"{name}.imageset")
    os.makedirs(d, exist_ok=True)
    for old in os.listdir(d):
        if old.endswith((".png", ".jpg")):
            os.remove(os.path.join(d, old))
    ext = "jpg" if jpg else "png"
    images = []
    for scale in (1, 2, 3):
        im = im3 if scale == 3 else lanczos(im3, im3.width * scale / 3, im3.height * scale / 3)
        fn = f"{name}@{scale}x.{ext}" if scale > 1 else f"{name}.{ext}"
        if jpg:
            im.convert("RGB").save(os.path.join(d, fn), quality=88, optimize=True)
        else:
            im.save(os.path.join(d, fn), optimize=True)
        images.append({"filename": fn, "idiom": "universal", "scale": f"{scale}x"})
    json.dump({"images": images, "info": {"author": "xcode", "version": 1}},
              open(os.path.join(d, "Contents.json"), "w"), indent=2)


def to_img(rgb, alpha=None):
    a = np.ones(rgb.shape[:2]) if alpha is None else alpha
    return Image.fromarray((np.clip(np.dstack([rgb, a]), 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA")


def frames(src, G):
    for kind, rail_pt in RAILS.items():
        g = G[f"frame-{kind}"]
        im = Image.open(os.path.join(src, f"frame-{kind}.png"))
        x0, y0, x1, y1 = g["bbox"]
        pad = 6
        cx0, cy0, cx1, cy1 = x0 - pad, y0 - pad, x1 + pad, y1 + pad
        s = rail_pt * 3 / (g["railBot"] - g["railTop"])
        img = lanczos(im.crop((cx0, cy0, cx1, cy1)), (cx1 - cx0) * s, (cy1 - cy0) * s)
        write_set(f"hp-frame-{kind}", img)
        k = s / 3
        wx0, wy0, wx1, wy1 = g["win"]
        geom_swift[kind] = dict(
            w=img.width / 3, h=img.height / 3, capL=(g["Lc"] - cx0) * k, capR=(cx1 - g["Rc"]) * k,
            winL=(wx0 - cx0) * k, winT=(wy0 - cy0) * k, winR=(cx1 - wx1) * k, winB=(cy1 - wy1) * k,
            railT=(g["railTop"] - cy0) * k, railB=(g["railBot"] - cy0) * k)
    # compact: the hero rails with its small end plate on both ends
    g = G["frame-hero"]
    im = Image.open(os.path.join(src, "frame-hero.png"))
    x1 = g["bbox"][2]
    yt, yb = g["railTop"] - 6, g["railBot"] + 6
    capR = im.crop((g["Rc"], yt, x1 + 4, yb))
    mid = im.crop((g["Lc"] + 60, yt, g["Lc"] + 960, yb))
    capL = ImageOps.mirror(capR)
    strip = Image.new("RGBA", (capL.width + mid.width + capR.width, yb - yt), (0, 0, 0, 0))
    strip.paste(capL, (0, 0)); strip.paste(mid, (capL.width, 0)); strip.paste(capR, (capL.width + mid.width, 0))
    s = 16 * 3 / (g["railBot"] - g["railTop"])
    img = lanczos(strip, strip.width * s, strip.height * s)
    write_set("hp-frame-compact", img)
    k = s / 3
    wend = g["win"][2] - g["Rc"]
    geom_swift["compact"] = dict(
        w=img.width / 3, h=img.height / 3, capL=capL.width * k, capR=capR.width * k,
        winL=(capL.width - wend) * k, winT=(g["win"][1] - yt) * k, winR=(capR.width - wend) * k,
        winB=(yb - g["win"][3]) * k, railT=6 * k, railB=(g["railBot"] - yt) * k)


def seamless(rgb, n):
    L = rgb.shape[1]
    out = rgb[:, :L - n].copy()
    t = np.linspace(0, 1, n)[None, :, None]
    out[:, :n] = rgb[:, L - n:] * (1 - t) + rgb[:, :n] * t
    return out


def fills(src):
    F = np.asarray(Image.open(os.path.join(src, "sheet-fills.png"))).astype(np.float64) / 255.0
    H3 = 60  # 20 pt at @3x

    def tex(rgb, name):
        im = to_img(rgb)
        write_set(name, lanczos(im, im.width * H3 / im.height, H3), jpg=True)
    blood = seamless(F[113:311, 160:3940, :3], 320)
    steel = seamless(F[413:613, 160:3940, :3], 320)
    tex(blood, "hp-fill-blood")
    tex(steel, "hp-fill-steel")
    lum = (blood * [0.299, 0.587, 0.114]).sum(-1)
    p2, p99 = np.percentile(lum, 2), np.percentile(lum, 99.5)
    ln = np.clip((lum - p2) / (p99 - p2), 0, 1)
    neutral = (0.40 + 0.60 * ln ** 0.85)[..., None].repeat(3, -1)
    tex(neutral, "hp-fill-neutral")                                   # tinted in code (.colorMultiply)
    tex(neutral * np.array([0.15, 0.095, 0.10]) + np.array([0.012, 0.008, 0.01]), "hp-fill-empty")
    tex(np.clip(blood * np.array([0.90, 0.66, 0.66]), 0, 1), "hp-fill-blood-low")
    c = F[690:930]
    ys, xs = np.where(c[..., 3] > 0.05)
    c = c[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    im = to_img(c[..., :3] * 0 + 0.04, c[..., 3])
    write_set("hp-cracks", lanczos(im, im.width * H3 / im.height, H3))
    geom_swift["fillAspect"] = blood.shape[1] / blood.shape[0]


STRIPS = [("sheet-frost", 100, 332, "hp-fx-frost-top"), ("sheet-frost", 718, 975, "hp-fx-frost-bottom"),
          ("sheet-poison", 115, 377, "hp-fx-ooze-top"), ("sheet-poison", 669, 965, "hp-fx-ooze-bottom"),
          ("sheet-bleed-burn", 115, 472, "hp-fx-burn-top"), ("sheet-bleed-burn", 617, 940, "hp-fx-bleed-bottom")]


def strips(src):
    for sheet, y0, y1, name in STRIPS:
        A = np.asarray(Image.open(os.path.join(src, f"{sheet}.png"))).astype(np.float64) / 255.0
        sub = A[y0:y1]
        ys, xs = np.where(sub[..., 3] > 0.05)
        sub = sub[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
        im = to_img(sub[..., :3], sub[..., 3])
        im = lanczos(im, im.width * 60 / im.height, 60)
        write_set(name, im)
        geom_swift[name] = im.width / im.height


def badges(src):
    B = np.asarray(Image.open(os.path.join(src, "badges.png"))).astype(np.float64) / 255.0
    lab, _ = ndimage.label(ndimage.binary_closing(B[..., 3] > 0.3, iterations=4))
    objs = [o for o in ndimage.find_objects(lab) if (o[0].stop - o[0].start) > 200]
    objs.sort(key=lambda o: (round(o[0].start / 300), o[1].start))
    names = ["poison", "bleed", "burn", "freeze", "stun", "taunt", "guard", "regen"]
    assert len(objs) == 8, f"expected 8 badges, found {len(objs)}"
    for nm, o in zip(names, objs):
        sub = B[o[0].start - 6:o[0].stop + 6, o[1].start - 6:o[1].stop + 6]
        im = to_img(sub[..., :3], sub[..., 3])
        write_set(f"hp-status-{nm}", lanczos(im, 84, 84 * im.height / im.width))


def notch(src):
    N = np.asarray(Image.open(os.path.join(src, "notch.png"))).astype(np.float64) / 255.0
    ys, xs = np.where(N[..., 3] > 0.05)
    sub = N[ys.min() - 4:ys.max() + 5, xs.min() - 4:xs.max() + 5]
    im = to_img(sub[..., :3], sub[..., 3])
    im = lanczos(im, im.width * 150 / im.height, 150)
    write_set("hp-boss-notch", im)
    geom_swift["notchAspect"] = im.width / im.height


def main():
    global OUT
    ap = argparse.ArgumentParser()
    ap.add_argument("masters")
    ap.add_argument("--out", default=OUT)
    a = ap.parse_args()
    OUT = a.out
    os.makedirs(OUT, exist_ok=True)
    json.dump({"info": {"author": "xcode", "version": 1}}, open(os.path.join(OUT, "Contents.json"), "w"), indent=2)
    G = json.load(open(os.path.join(a.masters, "frames_geom.json")))
    frames(a.masters, G)
    fills(a.masters)
    strips(a.masters)
    badges(a.masters)
    notch(a.masters)
    print("// ForgedHPBarStyle.Art — generated by scripts/hp_bar_assets.py")
    for kind in ("hero", "foe", "boss", "compact"):
        g = geom_swift[kind]
        print(f"// {kind}: size {g['w']:.2f}×{g['h']:.2f}, caps {g['capL']:.2f}/{g['capR']:.2f}, "
              f"window L{g['winL']:.2f} T{g['winT']:.2f} R{g['winR']:.2f} B{g['winB']:.2f}, rails {g['railT']:.2f}..{g['railB']:.2f}")
    print("// aspects:", {k: round(v, 3) for k, v in geom_swift.items() if not isinstance(v, dict)})


if __name__ == "__main__":
    main()
