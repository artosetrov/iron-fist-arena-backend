#!/usr/bin/env python3
"""Cap the hub's building paintings at the size the screen can show.

The biggest building is 0.30 of the map's height: about 860 px on the tallest
@3x iPhone. The paintings were 1536 px, so a new hero's first look at the city
decoded ~90 MB of buildings. The locked ones were also the only true-colour
PNGs, three times heavier than the rest.

    python3 scripts/hub_building_sizes.py          # rewrite what is too big
    python3 scripts/hub_building_sizes.py --check  # exit 1 if something is

Needs: pip install pillow imagequant
"""
import sys
from pathlib import Path

from PIL import Image

ASSETS = Path(__file__).resolve().parent.parent / "Hexbound/Hexbound/Resources/Assets.xcassets"
CAPS = {"@3x": 900, "@2x": 600, "": 300}


def cap_for(path: Path) -> int:
    return next((cap for mark, cap in CAPS.items() if mark and mark in path.stem), CAPS[""])


def main() -> int:
    check = "--check" in sys.argv
    too_big = 0
    for folder in sorted(ASSETS.glob("building-*.imageset")):
        if folder.name.startswith("building-dungeon-") and folder.name != "building-dungeon-locked.imageset":
            continue  # the dungeon map's sprites, already 600 px
        for path in sorted(folder.glob("*.png")):
            cap = cap_for(path)
            with Image.open(path) as source:
                if max(source.size) <= cap:
                    continue
                too_big += 1
                if check:
                    print(f"{path.name}: {source.size[0]}x{source.size[1]}, cap {cap}")
                    continue
                art = source.convert("RGBA")
            ratio = cap / max(art.size)
            size = (round(art.width * ratio), round(art.height * ratio))
            # Premultiplied, or the transparent pixels' colour bleeds into the edge.
            art = art.convert("RGBa").resize(size, Image.Resampling.LANCZOS).convert("RGBA")
            import imagequant

            small = imagequant.quantize_pil_image(art, dithering_level=1.0, max_colors=256, min_quality=0, max_quality=100)
            before = path.stat().st_size
            small.save(path, optimize=True)
            print(f"{path.name}: {size[0]}x{size[1]}, {before // 1024} -> {path.stat().st_size // 1024} KB")
    return 1 if check and too_big else 0


if __name__ == "__main__":
    sys.exit(main())
