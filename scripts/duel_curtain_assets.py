#!/usr/bin/env python3
"""The duel's curtains, one per race (Art, 2026-12-25), and the blood that hits the
glass before the arena's falls: cuts the paintings off their key and grades them.

usage: duel_curtain_assets.py <folder>

The folder holds <race>-l.png, <race>-r.png and <race>-v.png (both drapes painted as
the left one, and the valance, on magenta) and blood.png (on green); what is missing
is skipped. Job ids: docs/08_prompts/DUEL_STAGE_PROMPTS.md. `DuelDrapes` draws them.
"""
import json
import sys
from pathlib import Path

import imagequant
import numpy as np
from PIL import Image

from ingest_generated_sprite import bleed, key_out, to_image, unmix_key_haze

MAGENTA = (255, 0, 255)
ASSETS = Path(__file__).resolve().parent.parent / "Hexbound/Hexbound/Resources/Assets.xcassets"
RACES = ("human", "orc", "skeleton", "demon", "dogfolk")
# Saturation, then a share of red, green and blue: greasy and dim, but each in its own light.
GRADE = {"human": (0.80, 0.80, 0.79, 0.72), "orc": (0.92, 0.86, 0.86, 0.80),
         "skeleton": (0.95, 0.74, 0.77, 0.80), "demon": (1.0, 0.95, 0.90, 0.90),
         "dogfolk": (0.90, 0.84, 0.82, 0.78)}


def grade(image: Image.Image, race: str) -> Image.Image:
    rgba = np.asarray(image).astype(np.float32)
    rgb = rgba[..., :3] / 255
    # Crumbs of the key in threads and holes: magenta is in none of the paintings.
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    crumb = (np.minimum(r, b) - g > 0.05) & (b > 0.55 * r)
    rgb[crumb] = np.minimum(g[crumb], 0.12)[:, None]
    colour, *light = GRADE[race]
    grey = (rgb * (0.3, 0.59, 0.11)).sum(-1, keepdims=True)
    rgb = np.clip((grey + (rgb - grey) * colour) * light, 0, 1) ** 1.08
    return Image.fromarray(np.dstack([rgb * 255, rgba[..., 3]]).round().astype(np.uint8), "RGBA")


def save(image: Image.Image, name: str, at3x: tuple[int, int], group: str) -> None:
    folder = ASSETS / group / f"{name}.imageset"
    folder.mkdir(parents=True, exist_ok=True)
    images = []
    for scale in (1, 2, 3):
        file = f"{name}{'' if scale == 1 else f'@{scale}x'}.png"
        small = image.resize(tuple(round(side * scale / 3) for side in at3x), Image.LANCZOS)
        imagequant.quantize_pil_image(small, dithering_level=1.0, max_colors=256).save(folder / file, optimize=True)
        images.append({"filename": file, "idiom": "universal", "scale": f"{scale}x"})
    info = {"images": images, "info": {"author": "xcode", "version": 1}}
    (folder / "Contents.json").write_text(json.dumps(info, indent=2) + "\n")


def cut(path: Path, name: str, race: str, at3x: tuple[int, int], drape: bool) -> None:
    rgba = bleed(unmix_key_haze(key_out(Image.open(path), MAGENTA), MAGENTA))
    solid = rgba[..., 3] > 0.5
    ys = np.where(solid.mean(1) > 0.004)[0]
    # The drape's own right edge: not the rod's end, nor the scraps on the floor.
    tall = solid.shape[0]
    xs = np.where((solid[int(tall * 0.08): int(tall * 0.9)] if drape else solid).any(0))[0]
    box = (0 if drape else int(xs[0]), int(ys[0]), int(xs[-1]) + 1, int(ys[-1]) + 1)
    if not drape:  # drawn at its own height: antlers and horns stand over the rod
        at3x = (at3x[0], round(at3x[0] * (box[3] - box[1]) / (box[2] - box[0])))
    save(grade(to_image(rgba).crop(box), race), name, at3x, "DuelStage")
    print(name, box, f"ratio {(box[2] - box[0]) / (box[3] - box[1]):.3f} -> {at3x[0] / at3x[1]:.3f}")


if __name__ == "__main__":
    source = Path(sys.argv[1])
    for race in RACES:
        tail = "" if race == "human" else f"-{race}"
        for part, name, size in (("l", "duel-curtain", (750, 2560)), ("r", "duel-curtain-right", (750, 2560)),
                                 ("v", "duel-valance", (1170, 392))):
            if (path := source / f"{race}-{part}.png").exists():
                cut(path, name + tail, race, size, part != "v")
    if (path := source / "blood.png").exists():
        # Thin films let the green through: blood and its highlights have as much green
        # as blue, so whatever is over that is the background.
        rgb = np.asarray(Image.open(path).convert("RGB")).astype(np.float64) / 255
        through = np.clip((rgb[..., 1] - rgb[..., 2] - 0.03) / 0.95, 0, 1)
        alpha = 1 - through
        rgb[..., 1] -= through
        rgb = np.clip(rgb / np.maximum(alpha, 0.05)[..., None], 0, 1)
        rgb[..., 1] = np.minimum(rgb[..., 1], np.maximum(rgb[..., 0] * 0.95, rgb[..., 2]))
        alpha[alpha < 0.06] = 0
        # Darker than painted: clotted, not raspberry.
        rgb = rgb * (0.86, 0.72, 0.72)
        blood = Image.fromarray((np.dstack([rgb, alpha]) * 255).round().astype(np.uint8), "RGBA")
        save(blood, "arena-blood-splash", (1290, 2293), "ArenaPit")
        print("arena-blood-splash")
