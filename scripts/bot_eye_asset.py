#!/usr/bin/env python3
"""
Cut the eye over a rival into Assets.xcassets/HeroIcons: the bot's, drowned in
blue blood, or the living player's, open
(he is in the game) or shut (he is away).

The master is the raw Higgsfield PNG on flat green; job id and prompt:
docs/08_prompts/HERO_ICONS_PROMPTS.md, "The bot's eye".

    pip install numpy pillow imagequant
    python3 scripts/bot_eye_asset.py <master.png>          # icon-bot-eye
    python3 scripts/bot_eye_asset.py <master.png> living   # icon-living-eye, shut: icon-shut-eye
"""
import os, sys, tempfile
import numpy as np
from PIL import Image
import imagequant
from hero_icon_assets import OUT, cut, write

POINTS = 48       # the largest it is drawn is 44 pt, on a profile


def key_green(path):
    rgb = np.asarray(Image.open(path).convert("RGB")).astype(np.float32)
    other = np.maximum(rgb[..., 0], rgb[..., 2])
    alpha = 1 - np.clip((rgb[..., 1] - other - 10) / 150, 0, 1)
    rgb[..., 1] = np.minimum(rgb[..., 1], other + 8)      # no green rim
    return Image.fromarray(np.dstack([rgb, alpha * 255]).round().astype(np.uint8), "RGBA")


def main(master, whose="bot"):
    NAME = f"icon-{whose}-eye"
    folder = os.path.join(OUT, NAME + ".imageset")
    os.makedirs(folder, exist_ok=True)
    images = []
    with tempfile.TemporaryDirectory() as tmp:
        keyed = os.path.join(tmp, "eye.png")
        key_green(master).save(keyed)
        for scale in (1, 2, 3):
            file = NAME + ("" if scale == 1 else f"@{scale}x") + ".png"
            art = imagequant.quantize_pil_image(cut(keyed, POINTS * scale), dithering_level=0.8,
                                                max_colors=256, min_quality=70, max_quality=98)
            art.save(os.path.join(folder, file), optimize=True)
            images.append({"filename": file, "idiom": "universal", "scale": f"{scale}x"})
    write(os.path.join(folder, "Contents.json"), {
        "images": images, "info": {"author": "xcode", "version": 1},
        "properties": {"template-rendering-intent": "original"},
    })


if __name__ == "__main__":
    main(*sys.argv[1:3])
