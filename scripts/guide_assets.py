#!/usr/bin/env python3
"""Guided tutorial kit (2026-12-21) — cut masters → Assets.xcassets/Guide.

Masters are the keyed, cut pieces of three Higgsfield nano_banana_3 sheets
(magenta key, same references as the «Плита» kit):
  6c86d7c0-9058-48e0-97e7-285d3e1ac48f  gauntlet, arrow, target ring
  fb7b8989-2229-425f-8949-bc634e3d7d49  four forged corner brackets
  8b1a704b-d519-460c-911c-673e1f7299b4  speech panel, portrait socket, name tab
plus `guide-veil.jpg`, a procedural dark smoke texture (no model).

Usage: python3 scripts/guide_assets.py <masters dir>
The masters dir holds: pointer_0.png pointer_1.png pointer_2.png,
frame_0.png … frame_3.png, dialog_0.png dialog_1.png dialog_2.png, veil.jpg.
Prompts and the cutting steps: docs/08_prompts/GUIDE_KIT_PROMPTS.md.
"""
import json
import os
import sys

from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..",
                    "Hexbound", "Hexbound", "Resources", "Assets.xcassets", "Guide")

# name: (master, width in points). Heights follow the master's aspect.
PIECES = {
    "guide-gauntlet": ("pointer_0.png", 50),
    "guide-arrow": ("pointer_1.png", 40),
    "guide-ring": ("pointer_2.png", 72),
    "guide-corner-tl": ("frame_0.png", 36),
    "guide-corner-tr": ("frame_1.png", 36),
    "guide-corner-bl": ("frame_2.png", 36),
    "guide-corner-br": ("frame_3.png", 36),
    # 9-slice: drawn with capInsets 22 pt (66 px of the 858 px @3x plate).
    "guide-panel": ("dialog_0.png", 286),
    "guide-socket": ("dialog_1.png", 84),
    # 3-slice: caps 30 pt.
    "guide-nametab": ("dialog_2.png", 150),
    # Full screen, scaledToFill.
    "guide-veil": ("veil.jpg", 402),
}


def write(name: str, src: Image.Image, width_pt: int) -> None:
    folder = os.path.join(ROOT, f"{name}.imageset")
    os.makedirs(folder, exist_ok=True)
    jpg = name == "guide-veil"
    ext = "jpg" if jpg else "png"
    images = []
    for scale in (1, 2, 3):
        w = width_pt * scale
        h = round(src.height * w / src.width)
        out = src.resize((w, h), Image.LANCZOS)
        fn = f"{name}.{ext}" if scale == 1 else f"{name}@{scale}x.{ext}"
        if jpg:
            out.convert("RGB").save(os.path.join(folder, fn), quality=82)
        else:
            out.save(os.path.join(folder, fn))
        images.append({"filename": fn, "idiom": "universal", "scale": f"{scale}x"})
    with open(os.path.join(folder, "Contents.json"), "w") as f:
        json.dump({"images": images, "info": {"author": "xcode", "version": 1}}, f, indent=2)
        f.write("\n")
    print(f"{name}: {width_pt} pt wide, {round(src.height * width_pt / src.width)} pt tall")


def main() -> None:
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    masters = sys.argv[1]
    os.makedirs(ROOT, exist_ok=True)
    with open(os.path.join(ROOT, "Contents.json"), "w") as f:
        json.dump({"info": {"author": "xcode", "version": 1}}, f, indent=2)
        f.write("\n")
    for name, (master, width) in PIECES.items():
        write(name, Image.open(os.path.join(masters, master)), width)


if __name__ == "__main__":
    main()
