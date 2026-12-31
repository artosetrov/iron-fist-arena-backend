#!/usr/bin/env python3
"""
world_russian.py — the Russian of every name the game keeps in English.

The server names things, beasts, places and quests in English, and the app's own tables do too:
a name there is also a key (a boss's page in the Book, his portrait, a place's deed). So the name
stays English in the data and is looked up when it is shown: `boss.name.tr`, `GameLanguage.city`.

  python3 scripts/l10n/world_russian.py           writes Hexbound/Hexbound/Localization/WorldRussian.swift
  python3 scripts/l10n/world_russian.py --check   fails when the file is stale or a thing has no Russian name

The words are in world_russian.json beside this script, grouped by what they name. A new thing in
scripts/items/catalog.json or a new boss needs its line there, then run this.
"""
import json, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, 'Hexbound', 'Hexbound', 'Localization', 'WorldRussian.swift')


def swift(s):
    return '"' + s.replace('\\', '\\\\').replace('"', '\\"') + '"'


def build():
    groups = json.load(open(os.path.join(HERE, 'world_russian.json'), encoding='utf-8'))
    seen, lines = set(), []
    for group, words in groups.items():
        lines.append(f'        // {group}')
        for en, ru in words.items():
            if en in seen:
                continue
            seen.add(en)
            lines.append(f'        {swift(en)}: {swift(ru)},')
    head = '''// Written by scripts/l10n/world_russian.py from scripts/l10n/world_russian.json. Do not edit by hand.

/// The Russian of the names the server and the game's own tables keep in English: things, beasts,
/// places, keepers, runes. A name there is also a key, so it is translated only where it is shown:
/// `boss.name.tr`. `GameLanguage.city` looks here after the talk of the city.
enum WorldRussian {
    static let names: [String: String] = [
'''
    return head + '\n'.join(lines) + '\n    ]\n}\n', seen


def missing_things(seen):
    things = [i['item_name'] for i in json.load(open(os.path.join(ROOT, 'scripts', 'items', 'catalog.json')))]
    fallen = open(os.path.join(ROOT, 'backend', 'src', 'lib', 'game', 'fallen-hundred.ts'), encoding='utf-8').read()
    things += [n.replace("\\'", "'") for n in re.findall(r"name: '((?:[^'\\]|\\.)*)'", fallen)]
    return sorted(set(things) - seen)


if __name__ == '__main__':
    text, seen = build()
    lost = missing_things(seen)
    if lost:
        print('No Russian name in scripts/l10n/world_russian.json for:', *lost, sep='\n  ')
        sys.exit(1)
    if '--check' in sys.argv:
        if not os.path.exists(OUT) or open(OUT, encoding='utf-8').read() != text:
            print('WorldRussian.swift is stale: run python3 scripts/l10n/world_russian.py')
            sys.exit(1)
        print(f'WorldRussian.swift is current: {len(seen)} names.')
    else:
        open(OUT, 'w', encoding='utf-8').write(text)
        print(f'Wrote {len(seen)} names.')
