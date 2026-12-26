#!/usr/bin/env python3
"""The places of the living dungeons for screens that draw no world: whose room it
is called and its one line of story, out of `worlds/<id>.js` into `places.json`.

usage: living_places.py [--check]
"""
import json
import re
import sys
from pathlib import Path

HOME = Path(__file__).resolve().parent.parent / "Hexbound/Hexbound/Resources/LivingWorlds"
TEXT = r"('(?:[^'\\]|\\.)*'|\"(?:[^\"\\]|\\.)*\")"


def said(quoted: str) -> str:
    return re.sub(r"\\(.)", r"\1", quoted[1:-1])


places = {}
for world in sorted((HOME / "worlds").glob("*.js")):
    found = re.findall(r"^ +place: " + TEXT + r",\s*lore:\s*" + TEXT, world.read_text(), re.M)
    if len(found) != 10:
        sys.exit(f"{world.name}: {len(found)} places, not ten")
    places[world.stem] = [{"place": said(place), "lore": said(lore)} for place, lore in found]

text = json.dumps(places, ensure_ascii=False, indent=1) + "\n"
target = HOME / "places.json"
if "--check" in sys.argv:
    if not target.exists() or target.read_text() != text:
        sys.exit("places.json is old: run python3 scripts/living_places.py")
    print("places.json agrees with the worlds")
else:
    target.write_text(text)
