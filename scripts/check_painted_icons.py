#!/usr/bin/env python3
"""
check_painted_icons.py — no system symbols on a player's screen.

Art, 2026-12-28, over the shop's "Failed to Load": "all icons are custom". Views
draw icons with `GameGlyph`, which looks the art up in `GameIcon.painted`
(Theme/GameIcon.swift). This gate fails when

1. a view asks for a system symbol itself: `systemName:`, `systemImage:`;
2. a name given to `GameGlyph`, or any string in the client written like a
   symbol's name ("bolt.slash.fill"), has no art: it would fall back to the symbol;
3. the art an icon points to is not in the asset catalogue: it would draw nothing.

Developer screens (Views/Dev) are left be.
"""
import os
import re
import sys

ROOT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'Hexbound', 'Hexbound')
TABLE = os.path.join(ROOT, 'Theme', 'GameIcon.swift')

# Words symbols are made of. A dotted name counts as a symbol when its first or its
# last word is one of these; keys of the game's own ("tavern.hand.open") are not.
WORDS = set("""fill slash circle square triangle circlepath clockwise counterclockwise badge seal shield bolt
 person figure arrow chevron xmark checkmark plus minus star heart flame drop leaf moon sun cloud clock calendar bell book
 bookmark envelope tray lock key eye hand face hammer wrench gear gearshape gearshape2 house building map mappin flag tag
 cart bag gift cube shippingbox crown trophy medal scroll hourglass wifi server creditcard banknote chart speaker
 music mic camera photo pencil trash folder doc link globe magnifyingglass questionmark exclamationmark info ellipsis
 line lines rectangle hexagon pentagon diamond oval capsule sparkles wand snowflake wind tornado hurricane laurel
 leading trailing traditional fencing checkered backpack mug cup fork flask cross pawprint ant tortoise hare bird fish
 lizard ladybug dice gamecontroller puzzlepiece bubble quote text burst scope target shoe ring brain lungs
 waveform play pause stop forward backward repeat shuffle power battery lightbulb paintbrush paintpalette""".split())
OWN = re.compile(r'^(tavern|tank|warrior|rogue|mage|chronicle|city|mine|quest|combat|hub|arena|shop)\.')
FILES = re.compile(r'\.(json|png|jpe?g|webp|html|js|css|mp3|m4a|wav|caf|mp4|metal|plist|txt|gif|svg|ttf|otf)$')

table = open(TABLE, encoding='utf-8').read()
painted = dict(re.findall(r'^\s+"([a-z0-9.]+)": "([^"]+)"', table, re.M))
assets = {d[:-len('.imageset')] for _, dirs, _ in os.walk(os.path.join(ROOT, 'Resources', 'Assets.xcassets'))
          for d in dirs if d.endswith('.imageset')}
problems = []


def has_art(name):
    return (name if '-' in name else painted.get(name)) in assets


def looks_like_symbol(name):
    parts = name.split('.')
    return len(parts) > 1 and not OWN.match(name) and not FILES.search(name) and (parts[0] in WORDS and parts[-1] in WORDS | {
        'up', 'down', 'left', 'right', 'open', 'stand', 'walk', 'run', 'columns', 'vial', 'case', 'and', 'xaxis', 'xyaxis',
        'profile', 'rack', 'stars', 'filled', 'fill', 'stack', 'lefthalf', 'righthalf', 'dashed', '2x2', '90', 'saucer', 'sword', '3', '2'})


for folder, dirs, files in os.walk(ROOT):
    dirs[:] = [d for d in dirs if d not in ('Dev', 'Resources')]
    for file in files:
        path = os.path.join(folder, file)
        if not file.endswith('.swift') or path == TABLE:
            continue
        for number, line in enumerate(open(path, encoding='utf-8'), 1):
            code = re.sub(r'(^|\s)//.*', '', line)
            where = f'{os.path.relpath(path, os.path.dirname(os.path.dirname(ROOT)))}:{number}'
            if re.search(r'\bsystem(Name|Image):', code):
                problems.append(f'{where}: a system symbol, use GameGlyph')
            names = set(re.findall(r'GameGlyph\("([^"\\]+)"', code)) | set(re.findall(r'menuIcon\("([^"\\]+)"', code))
            names |= {n for n in re.findall(r'"([a-z0-9]+(?:\.[a-z0-9]+)+)"', code) if looks_like_symbol(n)}
            problems += [f'{where}: "{n}" has no art in GameIcon.painted' for n in sorted(names) if not has_art(n)]
problems += [f'GameIcon.painted: "{name}" points to {asset}, which is not in the catalogue'
             for name, asset in painted.items() if asset not in assets]

if problems:
    print('\n'.join(problems))
    sys.exit(f'{len(problems)} icons are not the game\'s own')
print(f'Every icon is painted: {len(painted)} names, no system symbols.')
