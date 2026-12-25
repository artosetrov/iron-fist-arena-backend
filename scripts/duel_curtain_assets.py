#!/usr/bin/env python3
"""The duel's filthy curtain (Art, 2026-12-25): cuts the two drapes and the
valance off their magenta and grades them down to old, dirty velvet.

usage: duel_curtain_assets.py <drape-left.png> <drape-right.png> <valance.png>

Job ids: docs/08_prompts/DUEL_STAGE_PROMPTS.md. Both drapes are painted as the
left one; DuelStage.swift mirrors `duel-curtain-right`.
"""
import json
import sys
from pathlib import Path

import imagequant
import numpy as np
from PIL import Image

from ingest_generated_sprite import bleed, key_out, to_image, unmix_key_haze

KEY = (255, 0, 255)
OUT = Path(__file__).resolve().parent.parent / "Hexbound/Hexbound/Resources/Assets.xcassets/DuelStage"


def grade(image: Image.Image) -> Image.Image:
    """Less red, less light: grease and soot over the velvet."""
    rgba = np.asarray(image).astype(np.float32)
    rgb = rgba[..., :3] / 255
    # Crumbs of the key in threads and holes: magenta is in neither velvet nor iron.
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    crumb = (np.minimum(r, b) - g > 0.05) & (b > 0.55 * r)
    rgb[crumb] = np.minimum(g[crumb], 0.12)[:, None]
    grey = (rgb * (0.3, 0.59, 0.11)).sum(-1, keepdims=True)
    rgb = grey + (rgb - grey) * 0.80
    rgb = np.clip(rgb * (0.80, 0.79, 0.72), 0, 1) ** 1.08
    return Image.fromarray(np.dstack([rgb * 255, rgba[..., 3]]).round().astype(np.uint8), "RGBA")


def cut(path: str, name: str, at3x: tuple[int, int], drape: bool) -> None:
    rgba = bleed(unmix_key_haze(key_out(Image.open(path), KEY), KEY))
    solid = rgba[..., 3] > 0.5
    ys = np.where(solid.mean(1) > 0.004)[0]
    # The drape's own right edge, not the scraps lying on the floor beside it.
    xs = np.where((solid[: int(solid.shape[0] * 0.9)] if drape else solid).any(0))[0]
    box = (0 if drape else int(xs[0]), int(ys[0]), int(xs[-1]) + 1, int(ys[-1]) + 1)
    image = grade(to_image(rgba).crop(box))
    folder = OUT / f"{name}.imageset"
    folder.mkdir(exist_ok=True)
    images = []
    for scale in (1, 2, 3):
        file = f"{name}{'' if scale == 1 else f'@{scale}x'}.png"
        size = tuple(round(side * scale / 3) for side in at3x)
        small = image.resize(size, Image.LANCZOS)
        imagequant.quantize_pil_image(small, dithering_level=1.0, max_colors=256).save(folder / file, optimize=True)
        images.append({"filename": file, "idiom": "universal", "scale": f"{scale}x"})
    info = {"images": images, "info": {"author": "xcode", "version": 1}}
    (folder / "Contents.json").write_text(json.dumps(info, indent=2) + "\n")
    print(name, box, f"ratio {(box[2] - box[0]) / (box[3] - box[1]):.3f} -> {at3x[0] / at3x[1]:.3f}")


cut(sys.argv[1], "duel-curtain", (750, 2560), True)
cut(sys.argv[2], "duel-curtain-right", (750, 2560), True)
cut(sys.argv[3], "duel-valance", (1170, 392), False)
