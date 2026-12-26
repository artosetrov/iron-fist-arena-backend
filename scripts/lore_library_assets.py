#!/usr/bin/env python3
"""The Library's art for the app, from the site's own files (hexbound-landing, assets/v3/wiki/lib).

usage: lore_library_assets.py <path to hexbound-landing> [--things | --table]
       (--things: volume VIII only; --table: the candlestick, sheets and marks only)
needs: pillow, numpy, imagequant

Writes Assets.xcassets/LoreLibrary. The site's files are the masters: the @3x slot takes them
whole, nothing is enlarged. The eight ribbons are one ribbon in the eight dyes of the site.
"""
import json
import sys
from pathlib import Path

import imagequant
import numpy as np
from PIL import Image

LIB = Path(sys.argv[1]) / "assets/v3/wiki/lib"
OUT = Path(__file__).resolve().parent.parent / "Hexbound/Hexbound/Resources/Assets.xcassets/LoreLibrary"
INFO = {"info": {"author": "xcode", "version": 1}}


def write(name: str, image: Image.Image, jpeg: bool = False) -> None:
    folder = OUT / f"{name}.imageset"
    folder.mkdir(parents=True, exist_ok=True)
    images = []
    for scale in (1, 2, 3):
        size = (max(1, round(image.width * scale / 3)), max(1, round(image.height * scale / 3)))
        piece = image if scale == 3 else image.resize(size, Image.LANCZOS)
        file = name + ("" if scale == 1 else f"@{scale}x") + (".jpg" if jpeg else ".png")
        if jpeg:
            piece.convert("RGB").save(folder / file, quality=90)
        else:
            imagequant.quantize_pil_image(piece.convert("RGBA"), dithering_level=1.0, max_colors=256).save(folder / file)
        images.append({"filename": file, "idiom": "universal", "scale": f"{scale}x"})
    (folder / "Contents.json").write_text(json.dumps({"images": images, **INFO}, indent=2) + "\n")


def hue(deg):
    a = np.radians(deg)
    c, s = np.cos(a), np.sin(a)
    return np.array([[.213 + c * .787 - s * .213, .715 - c * .715 - s * .715, .072 - c * .072 + s * .928],
                     [.213 - c * .213 + s * .143, .715 + c * .285 + s * .140, .072 - c * .072 - s * .283],
                     [.213 - c * .213 - s * .787, .715 - c * .715 + s * .715, .072 + c * .928 + s * .072]])


def saturate(k):
    return np.array([[.213 + .787 * k, .715 - .715 * k, .072 - .072 * k],
                     [.213 - .213 * k, .715 + .285 * k, .072 - .072 * k],
                     [.213 - .213 * k, .715 - .715 * k, .072 + .928 * k]])


def sepia(k):
    full = np.array([[.393, .769, .189], [.349, .686, .168], [.272, .534, .131]])
    return np.eye(3) * (1 - k) + full * k


# The dyes of wiki.html (`DYE`), volume by volume.
DYES = [
    [],
    [hue(105), saturate(.75), np.eye(3) * .8],
    [hue(218), saturate(.85), np.eye(3) * .82],
    [saturate(0), np.eye(3) * .52],
    [hue(22), saturate(.7), np.eye(3) * .72],
    [saturate(0), sepia(.4), np.eye(3) * 1.75],
    [hue(282), saturate(.8), np.eye(3) * .8],
    [hue(30), saturate(1.05), np.eye(3) * .9],
]


def dyed(image: Image.Image, steps) -> Image.Image:
    a = np.asarray(image.convert("RGBA")).astype(np.float32) / 255
    rgb = a[..., :3]
    for m in steps:
        rgb = np.clip(rgb @ m.T.astype(np.float32), 0, 1)
    return Image.fromarray((np.concatenate([rgb, a[..., 3:]], -1) * 255).round().astype(np.uint8), "RGBA")


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "Contents.json").write_text(json.dumps(INFO, indent=2) + "\n")
    write("lore-room", Image.open(LIB / "room.jpg"), jpeg=True)
    for file, name in (("page", "lore-page"), ("rack", "lore-rack"), ("seal", "lore-seal"),
                       ("die1", "lore-die-1"), ("die2", "lore-die-2")):
        write(name, Image.open(LIB / f"{file}.webp"))
    table()
    # Volumes I-VII, then the four crafts: warrior, rogue, mage, tank.
    for i in range(7):
        write(f"lore-spine-{i}", Image.open(LIB / f"spine{i}.webp"))
    for i, craft in enumerate(("warrior", "rogue", "mage", "tank")):
        write(f"lore-spine-{craft}", Image.open(LIB / f"craft{i}.webp"))
        write(f"lore-emblem-{craft}", Image.open(LIB / f"em-{craft}.webp"))
        write(f"lore-cover-{craft}", Image.open(LIB / f"cover{7 + i}.webp"))
    for i in range(7):
        write(f"lore-cover-{i}", Image.open(LIB / f"cover{i}.webp"))
        write(f"lore-ribbon-{i}", dyed(Image.open(LIB / "ribbon.webp"), DYES[i]))
    things()


def things() -> None:
    """Volume VIII, the things: its own files on the site, and the eighth dye."""
    write("lore-spine-items", Image.open(LIB / "spine-items.webp"))
    write("lore-cover-items", Image.open(LIB / "cover-items.webp"))
    write("lore-ribbon-7", dyed(Image.open(LIB / "ribbon.webp"), DYES[7]))


def table() -> None:
    """The candlestick, three more sheets, and the marks of a page not read yet."""
    for file, name in (("candlestick", "lore-candlestick"), ("bookmark", "lore-bookmark"), ("newink", "lore-new-ink"),
                       ("page1", "lore-page-1"), ("page2", "lore-page-2"), ("page3", "lore-page-3")):
        write(name, Image.open(LIB / f"{file}.webp"))


if __name__ == "__main__":
    if "--things" in sys.argv:
        things()
    elif "--table" in sys.argv:
        table()
    else:
        main()
