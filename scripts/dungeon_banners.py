#!/usr/bin/env python3
"""The banner of a dungeon's page: its living land (ground, ways, places) put together
from `Assets.xcassets/LivingWorlds` and cut to 393 x 330 pt. Needs Pillow.

usage: dungeon_banners.py
"""
import json
from pathlib import Path

from PIL import Image

RESOURCES = Path(__file__).resolve().parent.parent / "Hexbound/Hexbound/Resources"
WORLDS = RESOURCES / "Assets.xcassets/LivingWorlds"
OUT = RESOURCES / "Assets.xcassets/DungeonBanners"
SCALE = 0.6
WIDTH, HEIGHT = 393, 330
INFO = {"author": "xcode", "version": 1}
# The window on the land, in its scaled pixels: left, top, width.
WINDOWS = {
    "training_camp": (0, 120, 1800),
    "desecrated_catacombs": (0, 1560, 1080),
    "clockwork_citadel": (120, 30, 2100),
    "frozen_abyss": (478, 0, 2072),
    "fungal_grotto": (0, 1900, 1452),
    "infernal_throne": (120, 90, 1800),
    "realm_of_light": (40, 90, 1660),
    "scorched_mines": (60, 130, 1440),
    "shadow_realm": (0, 30, 1980),
    "volcanic_forge": (0, 480, 1680),
}


def art(folder: str, name: str) -> Image.Image:
    files = [f for f in (WORLDS / folder / f"lw-{folder}-{name}.dataset").iterdir() if f.suffix != ".json"]
    return Image.open(files[0]).convert("RGBA")


def land(world: str, folder: str) -> Image.Image:
    numbers = json.loads((RESOURCES / f"LivingWorlds/worlds/{world}.json").read_text())
    geo, cuts = numbers["geo"], numbers["pack"].get("ways", {})
    size = tuple(int(side * SCALE) for side in numbers["size"])
    picture = art(folder, "abyss").resize(size, Image.LANCZOS)
    ways = art(folder, "ways") if cuts else None
    places = sorted((key for key in geo if key[0] == "c"), key=lambda key: geo[key][1])
    for key in [key for key in geo if key[0] == "w" and key in cuts] + places:
        x, y, width, height = geo[key][:4]
        if key[0] == "w":
            left, top, across, down = cuts[key][:4]
            piece = ways.crop((left, top, left + across, top + down))
        else:
            piece = art(folder, key)
        piece = piece.resize((int(width * SCALE), int(height * SCALE)), Image.LANCZOS)
        picture.alpha_composite(piece, (max(0, int(x * SCALE)), max(0, int(y * SCALE))))
    return picture.convert("RGB")


OUT.mkdir(exist_ok=True)
(OUT / "Contents.json").write_text(json.dumps({"info": INFO}, indent=2))
for world, (left, top, width) in WINDOWS.items():
    folder = world.replace("_", "-")
    picture = land(world, folder)
    height = round(width * HEIGHT / WIDTH)
    top = min(top, picture.height - height)
    window = picture.crop((left, top, left + width, top + height))
    name = f"dungeon-banner-{folder}"
    target = OUT / f"{name}.imageset"
    target.mkdir(exist_ok=True)
    images = []
    for scale in (1, 2, 3):
        file = name + ("" if scale == 1 else f"@{scale}x") + ".jpg"
        window.resize((WIDTH * scale, HEIGHT * scale), Image.LANCZOS).save(target / file, quality=80, subsampling=0)
        images.append({"filename": file, "idiom": "universal", "scale": f"{scale}x"})
    (target / "Contents.json").write_text(json.dumps({"images": images, "info": INFO}, indent=2))
