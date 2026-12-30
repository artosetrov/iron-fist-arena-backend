#!/usr/bin/env python3
"""Puts the finished art of living dungeons into the app's catalog.

usage: living_worlds_art.py <prototype folder> <dungeon_id> [<dungeon_id> ...]

In:  <prototype>/w/<dungeon_id>/{geo.json,i/*,a/*} and <prototype>/common/{life.webp,life.json,hero.webp,pick-*.webp}
     (what the art pipeline writes: docs/08_prompts/LIVING_DUNGEONS_PROMPTS.md)
Out: Assets.xcassets/LivingWorlds/<dungeon-id>/lw-<dungeon-id>-*.dataset  pictures and sounds, byte for byte
     Assets.xcassets/LivingWorlds/<dungeon-id>/lw-<dungeon-id>-pip-{lit,dark}.imageset
     Assets.xcassets/LivingWorlds/<dungeon-id>/lw-<dungeon-id>-door.dataset  its picture while it is downloaded
     Assets.xcassets/LivingWorlds/shared/lw-shared-{life,hero}.dataset
     Resources/LivingWorlds/worlds/<dungeon_id>.json, Resources/LivingWorlds/shared.json

Training Camp is in the app: every hero goes there first. The art of every other
world carries the On-Demand Resources tag `world-<dungeon-id>` (`LivingPacks`). Its
two marks of progress stay in the app, they tell `LivingWorlds.isReady` that the
world exists, and so does the picture on its door. So does its theme: the map plays
it while the dungeon's card is up, long before the pack is fetched.

Not copied: `loot-*` and `hosts.json`. Names, health and loot come from the server.
"""
import json
import shutil
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent / "Hexbound/Hexbound/Resources"
ART, NUMBERS = ROOT / "Assets.xcassets/LivingWorlds", ROOT / "LivingWorlds"
INFO = {"author": "xcode", "version": 1}
IN_THE_APP = {"training_camp"}
SOUNDS_IN_THE_APP = {"theme"}


def write(path: Path, value: dict) -> None:
    path.write_text(json.dumps(value, indent=2) + "\n")


def folder(path: Path) -> Path:
    path.mkdir(parents=True, exist_ok=True)
    write(path / "Contents.json", {"info": INFO})
    return path


def data_set(home: Path, name: str, source: Path, tag: str | None) -> int:
    place = home / f"{name}.dataset"
    place.mkdir(parents=True, exist_ok=True)
    file = place / f"{name}{source.suffix}"
    shutil.copyfile(source, file)
    contents = {"data": [{"filename": file.name, "idiom": "universal"}], "info": INFO}
    if tag:
        contents["properties"] = {"on-demand-resource-tags": [tag]}
    write(place / "Contents.json", contents)
    return file.stat().st_size


def marks(home: Path, name: str, source: Path) -> None:
    """One picture, the burning light on the left and the dead one on the right."""
    sheet = Image.open(source).convert("RGBA")
    half = sheet.width // 2
    for part, x in (("lit", 0), ("dark", half)):
        place = home / f"{name}-{part}.imageset"
        place.mkdir(parents=True, exist_ok=True)
        file = place / f"{name}-{part}.png"
        sheet.crop((x, 0, x + half, sheet.height)).save(file)
        write(place / "Contents.json", {"images": [{"filename": file.name, "idiom": "universal"}], "info": INFO})


def door(home: Path, name: str, source: Path) -> None:
    place = home / f"{name}.dataset"
    place.mkdir(parents=True, exist_ok=True)
    file = place / f"{name}.webp"
    picture = Image.open(source).convert("RGB")
    picture.resize((720, round(720 * picture.height / picture.width)), Image.LANCZOS).save(file, quality=80, method=6)
    write(place / "Contents.json", {"data": [{"filename": file.name, "idiom": "universal"}], "info": INFO})


def main() -> None:
    source, worlds = Path(sys.argv[1]), sys.argv[2:]
    if not worlds:
        sys.exit(__doc__)
    folder(ART)
    shared = folder(ART / "shared")
    for name in ("life", "hero"):
        data_set(shared, f"lw-shared-{name}", source / f"common/{name}.webp", None)
    write_numbers(NUMBERS / "shared.json", {"life": json.loads((source / "common/life.json").read_text())})

    for world in worlds:
        slug = world.replace("_", "-")
        tag = None if world in IN_THE_APP else f"world-{slug}"
        home = ART / slug
        if home.exists():
            shutil.rmtree(home)
        folder(home)
        total = 0
        for file in sorted((source / "w" / world / "i").iterdir()):
            if file.name == "pip.webp":
                marks(home, f"lw-{slug}-pip", file)
            elif not file.name.startswith("loot-"):
                total += data_set(home, f"lw-{slug}-{file.stem}", file, tag)
        if tag:
            door(home, f"lw-{slug}-door", source / f"common/pick-{world}.webp")
        for file in sorted((source / "w" / world / "a").iterdir()):
            total += data_set(home, f"lw-{slug}-a-{file.stem}", file,
                              None if file.stem in SOUNDS_IN_THE_APP else tag)
        write_numbers(NUMBERS / f"worlds/{world}.json", json.loads((source / "w" / world / "geo.json").read_text()))
        print(f"{world}: {total / 1e6:.1f} MB, {'in the app' if tag is None else tag}")


def write_numbers(path: Path, value: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, separators=(",", ":")) + "\n")


if __name__ == "__main__":
    main()
