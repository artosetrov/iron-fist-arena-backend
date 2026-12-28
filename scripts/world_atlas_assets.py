#!/usr/bin/env python3
"""Packs the atlas (the map of the whole world, `WorldAtlasView`) into the catalog.

    python3 scripts/world_atlas_assets.py <painting> <water> <lights> <lands a> <lands b>

`painting`: the finished map, 560 x 996 parts of a map point (docs/08_prompts/WORLD_ATLAS_PROMPTS.md).
The four masks are RGB of one size: water (open sea, all water, hide and lands), lights (blood,
fire, crystals), lands a (sky, spine, dry), lands b (wood, scream, height).

Writes three data sets the shader reads (`WorldAtlas.metal`):
    atlas-map     the painting
    atlas-ground  R closed lands, G height, B hide
    atlas-water   R open sea without what floats in it, G all water, B blood
    atlas-glow    R fire, G crystals
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parent.parent / "Hexbound/Hexbound/Resources/Assets.xcassets/OpenWorld"
WIDTH = 1800


def save(image: Image.Image, name: str, kind: str, **options) -> None:
    folder = OUT / f"{name}.dataset"
    folder.mkdir(parents=True, exist_ok=True)
    file = folder / f"{name}.{kind}"
    image.save(file, **options)
    (folder / "Contents.json").write_text(json.dumps({
        "data": [{"filename": file.name, "idiom": "universal"}],
        "info": {"author": "xcode", "version": 1},
    }, indent=2) + "\n")
    print(name, image.size, f"{file.stat().st_size / 1024:.0f} KB")


def main() -> None:
    painting = Image.open(sys.argv[1]).convert("RGB")
    water, lights, a, b = (np.asarray(Image.open(path).convert("RGB")) for path in sys.argv[2:6])
    height = round(painting.height * WIDTH / painting.width)
    save(painting.resize((WIDTH, height), Image.LANCZOS), "atlas-map", "webp", quality=88, method=6)
    closed = np.maximum(a.max(axis=2), b[..., :2].max(axis=2))
    blank = np.zeros_like(closed)
    save(Image.fromarray(np.dstack([closed, b[..., 2], water[..., 2]])), "atlas-ground", "png", optimize=True)
    save(Image.fromarray(np.dstack([water[..., 0], water[..., 1], lights[..., 0]])), "atlas-water", "png", optimize=True)
    save(Image.fromarray(np.dstack([lights[..., 1], lights[..., 2], blank])), "atlas-glow", "png", optimize=True)


if __name__ == "__main__":
    main()
