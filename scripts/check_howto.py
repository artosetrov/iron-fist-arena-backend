#!/usr/bin/env python3
"""The rules in the Book (`LoreHowTo.swift`): every step has its picture, every picture its step,
every line both languages, and every spot of the world map that is a deed its rules."""
import json
import re
import sys
from pathlib import Path

APP = Path(__file__).resolve().parent.parent / 'Hexbound/Hexbound'
wrong = []
pages = set()
for folder in ('HowTo', 'Deeds/howto'):
    at = APP / 'Resources' / folder
    games = json.loads((at / 'howto.json').read_text())
    pages |= set(games)
    need = set()
    for page, game in games.items():
        lines = [game['goal'], game['win'], game['lose'], *game['tips']]
        for step in game['steps']:
            lines += [step['head'], step['text']]
            need |= {step['pic'] + end for end in (('-en.webp', '-ru.webp') if step.get('words') else ('.webp',))}
            if not step.get('ratio', 0) > 0: wrong.append(f'{page}: {step["pic"]} has no ratio')
        for line in lines:
            if not line.get('en', '').strip() or not line.get('ru', '').strip(): wrong.append(f'{page}: a line without both languages: {line}')
            if re.search('[а-яё]', line.get('en', ''), re.I): wrong.append(f'{page}: Russian in the English line: {line["en"]}')
    have = {f.name for f in at.glob('*.webp')}
    wrong += [f'{folder}: no picture {n}' for n in sorted(need - have)] + [f'{folder}: nobody shows {n}' for n in sorted(have - need)]

world = (APP / 'Views/Dungeon/OpenWorld/WorldMap.swift').read_text()
listed = (APP / 'Views/Achievements/Library/LoreDeedsPage.swift').read_text()
for name, art in re.findall(r'WorldSpot\("([^"]+)", "([^"]+)"', world):
    page = '-'.join(re.findall('[a-z0-9]+', name.lower().replace("'", '')))
    # Its line in the Library's list of the deeds (`LoreDeedWords`).
    deed = {'chest': 'wreck', 'dice': 'cross'}.get(art, art)
    if f'"{deed}": (' not in listed: wrong.append(f'{name}: no line in LoreDeedsPage.swift')
    # The Crossroads is the arena's duel, and shows its rules.
    if page not in pages and page != 'the-crossroads': wrong.append(f'{name}: no rules in the Book')

# The hero's Dice tab opens the Book at the runes.
at = int(re.search(r'runesStep = (\d+)', (APP / 'Views/Achievements/Library/LoreHowTo.swift').read_text())[1])
duel = json.loads((APP / 'Resources/HowTo/howto.json').read_text())['arena']['steps']
if at > len(duel) or duel[at - 1]['pic'] != 'duel-5': wrong.append(f'runesStep {at} is not the step about runes')

print('\n'.join(wrong) if wrong else f'ok: {len(pages)} games explained')
sys.exit(bool(wrong))
