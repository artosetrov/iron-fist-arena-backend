#!/usr/bin/env python3
"""Cap the hub's small icons at the size the screen can show.

The rail icons (62 pt) and the padlock on every locked building were single
1280 px paintings: 6.6 MB each once unpacked, all in the city's first frame.
Their largest use is the padlock of the unlock ceremony, 112 pt.

    python3 scripts/small_icon_sizes.py          # rewrite what is too big
    python3 scripts/small_icon_sizes.py --check  # exit 1 if something is

Needs: pip install pillow
"""
import json
import sys
from pathlib import Path

from PIL import Image

ASSETS = Path(__file__).resolve().parent.parent / "Hexbound/Hexbound/Resources/Assets.xcassets"
SIDE = 128  # pt
NAMES = ["icon-padlock", "hud-inbox", "hud-daily-quests", "hud-daily-login"]


def main() -> int:
    check = "--check" in sys.argv
    too_big = 0
    for name in NAMES:
        folder = next(ASSETS.rglob(f"{name}.imageset"))
        biggest = max(folder.glob("*.png"), key=lambda p: Image.open(p).width)
        with Image.open(biggest) as source:
            if max(source.size) <= SIDE * 3:
                continue
            too_big += 1
            if check:
                print(f"{biggest.name}: {source.width}x{source.height}, cap {SIDE * 3}")
                continue
            art = source.convert("RGBA")
        before = biggest.stat().st_size
        biggest.unlink()
        images = []
        for scale in (1, 2, 3):
            ratio = SIDE * scale / max(art.size)
            size = (round(art.width * ratio), round(art.height * ratio))
            file = f"{name}{'' if scale == 1 else f'@{scale}x'}.png"
            # Premultiplied, or the transparent pixels' colour bleeds into the edge.
            art.convert("RGBa").resize(size, Image.Resampling.LANCZOS).convert("RGBA").save(folder / file, optimize=True)
            images.append({"filename": file, "idiom": "universal", "scale": f"{scale}x"})
        contents = json.loads((folder / "Contents.json").read_text())
        contents["images"] = images
        (folder / "Contents.json").write_text(json.dumps(contents, indent=2) + "\n")
        after = sum(p.stat().st_size for p in folder.glob("*.png"))
        print(f"{name}: {before // 1024} -> {after // 1024} KB")
    return 1 if check and too_big else 0


if __name__ == "__main__":
    sys.exit(main())
