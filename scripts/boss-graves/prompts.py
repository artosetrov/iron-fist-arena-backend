#!/usr/bin/env python3
"""Writes the image requests for the boss graves (Higgsfield, nano_banana_3).

usage: prompts.py [dungeon ...] > requests.json      all dungeons without arguments

One picture holds the closed grave on the left and the same grave opened on the
right; scripts/boss_graves.py cuts it. The reference is the room of the boss.
"""
import json
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOMS = HERE.parent.parent / "docs/08_prompts/LIVING_DUNGEONS_PROMPTS.md"
PROMPT = """Pen and ink illustration of the remains of {who}, bold black ink outlines on every element, colored with {tones}, {closed}, lit by one key light from the upper left, warm bone-coloured key, cool slate-grey shadows, no cast shadow on the ground, isolated on a flat {key} background, centred with margin, one subject only, comic book lineart style, crisp sharp black outlines, fantasy RPG rulebook illustration, not a painting, not concept art, not a 3D render, no blur, no glow, no fog, no text, letters or logos, no particles

SHEET: the image shows the SAME object twice, side by side, same size, same angle, same position in its half. LEFT HALF: the remains CLOSED and undisturbed. RIGHT HALF: the very same remains OPENED like a treasure chest: {opened}. The opened hollow is clearly visible, dark and EMPTY: no treasure, no coins, no items in it. A wide empty {key} gutter separates the two; nothing crosses the middle; margin on all sides.
VIEW: three-quarter view from slightly above, as an object lying on the ground a few steps in front of the viewer. Low and wide shape, wider than tall. It must read at once at small size as what is left of this one monster.
The background is one flat pure {key} {code} everywhere, also between the parts. No ground plane, no floor, no scenery.
REFERENCE: image 1 is the room where it lies. Match its ink line, crosshatching and muted colours. Do not copy the room itself."""


def rooms() -> dict[str, list[str]]:
    found, dungeon = {}, None
    for line in ROOMS.read_text().splitlines():
        if head := re.match(r"### .*\(`(\w+)`\)", line):
            dungeon = head[1]
        elif line.startswith("| rooms 1–10") and dungeon:
            found[dungeon] = re.findall(r"[0-9a-f]{8}-[0-9a-f-]{27}", line)
    return found


def main() -> None:
    wanted, room, out = sys.argv[1:], rooms(), []
    for line in (HERE / "graves.txt").read_text().splitlines():
        if line.startswith("#"):
            continue
        dungeon, boss, key, who, tones, closed, opened = line.split("|")
        if wanted and dungeon not in wanted:
            continue
        green = key == "G"
        out.append({"index": int(boss), "params": {
            "model": "nano_banana_3", "aspect_ratio": "16:9", "resolution": "2k", "thinking_level": "high", "use_case": "illustration",
            "medias": [{"role": "image_references", "value": room[dungeon][int(boss) - 1]}],
            "prompt": PROMPT.format(who=who, tones=tones, closed=closed, opened=opened,
                                    key="green" if green else "magenta", code="#00FF00" if green else "#FF00FF"),
        }})
    json.dump({"requests": out}, sys.stdout, ensure_ascii=False)


main()
