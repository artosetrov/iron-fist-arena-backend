#!/usr/bin/env python3
"""The small painted pieces of the item card (2026-12-27), cut from pieces the game already has.

    python3 scripts/item_card_v2_assets.py

item-delta-up / -down   the arrows of the better / worse studs, without the stud
item-level-seal-red     the hero's level seal in red wax: the thing is above the hero's level
slot-mark-even          the round plate with both arrows: as good as the worn one
"""
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter, ImageOps

ASSETS = Path(__file__).resolve().parents[1] / "Hexbound/Hexbound/Resources/Assets.xcassets"
OUT = ASSETS / "ItemSlots"


def load(name: str) -> Image.Image:
    files = [p for p in ASSETS.glob(f"**/{name}.imageset/*") if p.suffix != ".json"]
    return Image.open(max(files, key=lambda p: Image.open(p).width)).convert("RGBA")


def trim(im: Image.Image) -> Image.Image:
    return im.crop(im.getchannel("A").getbbox())


def save(im: Image.Image, name: str, points: int) -> None:
    """`points` = the longer side on screen; written at 1x, 2x, 3x."""
    folder = OUT / f"{name}.imageset"
    folder.mkdir(exist_ok=True)
    images = []
    for scale in (1, 2, 3):
        k = points * scale / max(im.size)
        file = f"{name}{'' if scale == 1 else f'@{scale}x'}.png"
        im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS).save(folder / file)
        images.append({"filename": file, "idiom": "universal", "scale": f"{scale}x"})
    (folder / "Contents.json").write_text(json.dumps({"images": images, "info": {"author": "xcode", "version": 1}}, indent=2) + "\n")


def arrow(stud: str, is_ink) -> Image.Image:
    """The stud's arrow alone: its colour, inside the middle of the plate."""
    im = load(stud)
    im = im.resize((im.width * 3, im.height * 3), Image.LANCZOS)
    px = np.array(im).astype(int)
    mask = is_ink(px[..., 0], px[..., 1], px[..., 2])
    yy, xx = np.mgrid[: im.height, : im.width]
    mask &= (yy - im.height / 2) ** 2 + (xx - im.width / 2) ** 2 < (im.height * 0.35) ** 2
    m = Image.fromarray((mask * 255).astype(np.uint8))
    # close the pinholes, drop the specks, keep a rim of the painted outline
    m = m.filter(ImageFilter.MaxFilter(13)).filter(ImageFilter.MinFilter(13))
    m = m.filter(ImageFilter.MinFilter(7)).filter(ImageFilter.MaxFilter(17)).filter(ImageFilter.GaussianBlur(1.6))
    im.putalpha(m)
    return trim(im)


up = arrow("slot-mark-better", lambda r, g, b: (g > 1.35 * r) & (g > 70))
down = arrow("slot-mark-worse", lambda r, g, b: (r > 1.7 * g) & (r > 90))
save(up, "item-delta-up", 26)
save(down, "item-delta-down", 26)

seal = load("hero-level-seal")
red = ImageOps.colorize(seal.convert("L"), (40, 0, 0), (255, 140, 130), (190, 35, 35)).convert("RGBA")
red.putalpha(seal.getchannel("A"))
save(red, "item-level-seal-red", 46)

plate = load("fk-icon-round").resize((174, 174), Image.LANCZOS)
for im, x in ((up, 38), (down, 88)):
    im = im.resize((48, round(im.height * 48 / im.width)), Image.LANCZOS)
    plate.alpha_composite(im, (x, (174 - im.height) // 2))
save(plate, "slot-mark-even", 58)
