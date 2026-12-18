#!/usr/bin/env python3
"""
Talent tree art (2026-12-18): cut the painted kit into Assets.xcassets/TalentTree and print the
socket geometry `TalentNodeFrame` needs.

Input: a folder of keyed masters (alpha PNGs at ~4096-px sheet scale, one piece per file) as
made from the Higgsfield jobs listed in docs/08_prompts/TALENT_TREE_PROMPTS.md:

  frame-stat.png  frame-talent.png  frame-keystone.png  frame-ultimate.png
  banner-<class>-<lane>.png   (warrior: resilience faith exec berserk; rogue: asn duel sab;
                               mage: pyro arc cryo; tank: prot ward jug)
  vault.png                   (the backdrop, opaque)

Usage:
  python3 scripts/talent_tree_assets.py <masters dir> [--out Hexbound/Hexbound/Resources/Assets.xcassets/TalentTree]

Writes @1x/@2x/@3x imagesets:
  talent-frame-{stat,talent,keystone,ultimate}   node frames, width = display pt below
  talent-banner-<class>-<lane>                   lane banners, 46 pt wide
  talent-vault-bg                                JPG backdrop, 402 pt wide
"""
import argparse, glob, json, os
import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "Hexbound", "Hexbound", "Resources", "Assets.xcassets", "TalentTree")
FRAMES = {"stat": 54, "talent": 62, "keystone": 74, "ultimate": 100}   # display width, pt
BANNER_W = 46
VAULT_W = 402


def lanczos(im, w, h):
    return im.resize((max(1, round(w)), max(1, round(h))), Image.LANCZOS)


def trim(im):
    a = np.array(im)[..., 3]
    ys, xs = np.where(a > 8)
    return im.crop((xs.min(), ys.min(), xs.max() + 1, ys.max() + 1))


def write_set(out, name, im3, jpg=False):
    """im3 is the @3x image; @2x and @1x are downscaled from it."""
    d = os.path.join(out, f"{name}.imageset")
    os.makedirs(d, exist_ok=True)
    ext = "jpg" if jpg else "png"
    images = []
    for scale in (1, 2, 3):
        im = im3 if scale == 3 else lanczos(im3, im3.width * scale / 3, im3.height * scale / 3)
        fn = f"{name}.{ext}" if scale == 1 else f"{name}@{scale}x.{ext}"
        if jpg:
            im.convert("RGB").save(os.path.join(d, fn), quality=82, optimize=True, progressive=True)
        else:
            im.save(os.path.join(d, fn))
        images.append({"filename": fn, "idiom": "universal", "scale": f"{scale}x"})
    with open(os.path.join(d, "Contents.json"), "w") as f:
        json.dump({"images": images, "info": {"author": "xcode", "version": 1}}, f, indent=2)


def socket(im):
    """The frame's opening: the transparent hole enclosed by the ring (centre and diameter as
    fractions of the frame's width / height)."""
    a = np.array(im)[..., 3] < 24
    lab, n = ndimage.label(a)
    border = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]])))
    best = None
    for i in range(1, n + 1):
        if i in border:
            continue
        area = (lab == i).sum()
        if best is None or area > best[1]:
            best = (i, area)
    ys, xs = np.where(lab == best[0])
    h, w = a.shape
    return {
        "cx": round((xs.min() + xs.max() + 1) / 2 / w, 3),
        "cy": round((ys.min() + ys.max() + 1) / 2 / h, 3),
        "d": round((xs.max() + 1 - xs.min()) / w, 3),
        "aspect": round(h / w, 3),
    }


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("masters")
    ap.add_argument("--out", default=OUT)
    args = ap.parse_args()
    os.makedirs(args.out, exist_ok=True)
    with open(os.path.join(args.out, "Contents.json"), "w") as f:
        json.dump({"info": {"author": "xcode", "version": 1}}, f, indent=2)

    geom = {}
    for kind, pt in FRAMES.items():
        im = trim(Image.open(os.path.join(args.masters, f"frame-{kind}.png")).convert("RGBA"))
        geom[kind] = socket(im)
        w3 = pt * 3
        write_set(args.out, f"talent-frame-{kind}", lanczos(im, w3, im.height * w3 / im.width))

    for path in sorted(glob.glob(os.path.join(args.masters, "banner-*.png"))):
        name = os.path.basename(path)[len("banner-"):-4]
        im = trim(Image.open(path).convert("RGBA"))
        w3 = BANNER_W * 3
        write_set(args.out, f"talent-banner-{name}", lanczos(im, w3, im.height * w3 / im.width))

    vault = Image.open(os.path.join(args.masters, "vault.png")).convert("RGB")
    w3 = VAULT_W * 3
    write_set(args.out, "talent-vault-bg", lanczos(vault, w3, vault.height * w3 / vault.width), jpg=True)

    print("Frame sockets (TalentNodeFrame.socket):")
    for kind, g in geom.items():
        print(f"  {kind:<9} centre ({g['cx']}, {g['cy']})  opening {g['d']} of the width  height/width {g['aspect']}")


if __name__ == "__main__":
    main()
