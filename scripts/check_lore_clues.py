#!/usr/bin/env python3
"""Every lead of `LoreTrail.swift` is still in the Book, word for word, in both languages.

usage: check_lore_clues.py [folder with book-full.json and book-full-ru.json]
       without a folder the live site is read
"""
import json
import re
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent / "Hexbound/Hexbound/Views"
SITE = "https://www.hexboundapp.com/assets/v3/wiki"
CLUE = re.compile(r'LoreClue\("([^"]+)", \.(\w+)(?:\("([^"]+)"\))?, "([^"]+)", "([^"]+)"\)')
swift = (ROOT / "Achievements/Library/LoreTrail.swift").read_text()
world = (ROOT / "Dungeon/OpenWorld/WorldMap.swift").read_text()
city = (ROOT / "Hub/CityBuildingConfig.swift").read_text()
spots = set(re.findall(r'WorldSpot\("([^"]+)"', world))
dungeons = set(re.findall(r'^\s+place\("([a-z_]+)"', world, re.M))
buildings = set(re.findall(r'id: "([a-z-]+)"', city))


def book(name: str) -> dict:
    if len(sys.argv) > 1:
        data = (Path(sys.argv[1]) / name).read_text()
    else:
        data = urllib.request.urlopen(f"{SITE}/{name}").read()
    return {e["id"]: e for e in json.loads(data)["entries"]}


books = {"en": book("book-full.json"), "ru": book("book-full-ru.json")}
bad = []
clues = CLUE.findall(swift)
if len(clues) != swift.count("LoreClue(\""):
    bad.append(f"read {len(clues)} leads of {swift.count('LoreClue(' + chr(34))}")
for entry, kind, name, en, ru in clues:
    known = {"spot": spots, "dungeon": dungeons, "building": buildings, "page": set(books["en"]), "dragon": {""}}[kind]
    if name not in known:
        bad.append(f"{entry}: no such {kind}: {name}")
    for lang, words in (("en", en), ("ru", ru)):
        page = books[lang].get(entry)
        text = [re.sub(r"\[\[[^|\]]+\|([^\]]+)\]\]", r"\1", t) for t in (page or {}).get("text", [])]
        if not any(words in t for t in text):
            bad.append(f"{entry} [{lang}]: not on the page: {words}")
homes = re.findall(r'"([a-z0-9-]+)": \.(\w+)(?:\("([^"]+)"\))?', swift[swift.index("homes: ["):swift.index("var entryId")])
for entry, kind, name in homes:
    if entry not in books["en"]:
        bad.append(f"home of an entry that is not in the Book: {entry}")
    if name and name not in {"dungeon": dungeons, "building": buildings}[kind]:
        bad.append(f"{entry}: no such {kind}: {name}")
pages = {re.sub(r"[^a-z0-9]+", "-", s.lower().replace("'", "")).strip("-") for s in spots}
bad += [f"no page for the spot {p}" for p in sorted(pages - set(books["en"]))]
print("\n".join(bad) if bad else f"OK: {len(clues)} leads, {len(homes)} homes, {len(spots)} spots")
sys.exit(bool(bad))
