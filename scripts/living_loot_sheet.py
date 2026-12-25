#!/usr/bin/env python3
"""The things that lie in a slain boss's room, on one sheet for all living dungeons:
`lw-shared-loot` and its map in `shared.json`.

usage: living_loot_sheet.py <chest shut> <chest open> <sack> <crystal>   (cut out, with alpha)

Shut chest, sack and crystal are the app's own (`GoldMine/mine-chest-closed`,
`shop-gold-tier2`, `shop-gems-tier1`); the empty open chest is Higgsfield
`63f35259-30bb-4893-ba5a-d143ab4e5acd`.
"""
import json
import sys
from pathlib import Path

from PIL import Image

HOME = Path(__file__).resolve().parent.parent / "Hexbound/Hexbound/Resources"
SET = HOME / "Assets.xcassets/LivingWorlds/shared/lw-shared-loot.dataset"
WIDTHS = {"chest": 300, "chestOpen": 300, "sack": 240, "gem": 160}

x, places, cut = 2, {}, []
for (name, width), path in zip(WIDTHS.items(), sys.argv[1:], strict=True):
    art = Image.open(path).convert("RGBA")
    art = art.crop(art.getchannel("A").point(lambda a: 255 if a > 12 else 0).getbbox())
    art = art.resize((width, round(art.height * width / art.width)), Image.LANCZOS)
    places[name] = [x, 2, *art.size]
    cut.append(art)
    x += art.width + 6
sheet = Image.new("RGBA", (x, max(a.height for a in cut) + 4))
for art, place in zip(cut, places.values()):
    sheet.paste(art, place[:2])
SET.mkdir(exist_ok=True)
sheet.save(SET / "lw-shared-loot.webp", quality=90, method=6)
(SET / "Contents.json").write_text((SET.parent / "lw-shared-life.dataset/Contents.json").read_text().replace("life", "loot"))
shared = HOME / "LivingWorlds/shared.json"
numbers = json.loads(shared.read_text())
numbers["loot"] = {**places, "_": list(sheet.size)}
shared.write_text(json.dumps(numbers, separators=(",", ":")))
print(sheet.size, places)
