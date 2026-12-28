#!/usr/bin/env python3
"""English for the deeds page (Hexbound/Hexbound/Resources/Deeds).

The page is the "Beyond the Wall" prototype and is written in Russian. The app
shows it in the game's language (`WorldDeedView` passes `HX_EMBED.lang`), so its
English is made here: every Russian string of js/*.js is looked up in
scripts/deeds_english.json and the files are written again to js/en/. The
Russian files stay as the prototype left them; index.html picks the folder.

    python3 scripts/deeds_english.py          # write js/en
    python3 scripts/deeds_english.py --check  # fail when js/en is stale or a string has no English

A new or changed Russian string: add its English to the json (the script names
what is missing), run the script, commit js/en with it.

The bottom line of a game ("Moves: 3. Found 1 of 6.") is cut into number plates
by a pattern in core.js: a part that reads `Words: 3` or `Words 3 of 6` becomes a
plate, anything else stays a hint. Keep that shape in English, and keep a hint
from reading like a plate (an apostrophe or a unit after the number is enough).
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PAGE = ROOT / 'Hexbound/Hexbound/Resources/Deeds'
WORDS = Path(__file__).with_suffix('.json')
# The files with words in them. The rest of js/ is the same in both languages.
FILES = ['data', 'core', 'win', 'show', 'rules', 'demo', 'notches', 'g-dice', 'g-grid', 'g-misc']
CYRILLIC = re.compile('[А-Яа-яЁё]')

# What is not a string: the pattern that cuts the bottom line into plates, and
# the quotation marks around a liar's words.
BY_HAND = {
    'core': [(r"/^([А-ЯЁ][а-яё ]*?):?\s(\d+)(?:\sиз\s(\d+))?\.?$/",
              r"/^([A-Z][a-z ]*?):?\s(\d+)(?:\sof\s(\d+))?\.?$/")],
    'g-misc': [("'«' + text + '»'", "'\"' + text + '\"'")],
}

REGEX_AFTER = set('(,=:[!&|?{};+-*%<>~^')
REGEX_AFTER_WORD = ('return', 'typeof', 'case', 'in', 'of', 'delete', 'void', 'throw', 'new', 'else')


def lex(src):
    """Yields (kind, start, end) for strings, templates, regexes and comments.
    Enough for the page's own code; not a JavaScript parser."""
    i, n = 0, len(src)
    last, word = '', ''
    while i < n:
        c = src[i]
        if c in ' \t\r\n':
            i += 1
        elif src.startswith('//', i):
            j = src.find('\n', i)
            j = n if j < 0 else j
            yield 'comment', i, j
            i = j
        elif src.startswith('/*', i):
            j = src.find('*/', i + 2)
            j = n if j < 0 else j + 2
            yield 'comment', i, j
            i = j
        elif c in '\'"':
            j = i + 1
            while j < n and src[j] != c:
                j += 2 if src[j] == '\\' else 1
            yield ('single' if c == "'" else 'double'), i, j + 1
            i, last, word = j + 1, c, ''
        elif c == '`':
            j, depth = i + 1, 0
            while j < n:
                if src[j] == '\\':
                    j += 2
                    continue
                if src[j] == '`' and depth == 0:
                    break
                if src.startswith('${', j):
                    depth += 1
                    j += 2
                    continue
                if src[j] == '}' and depth > 0:
                    depth -= 1
                j += 1
            yield 'template', i, j + 1
            i, last, word = j + 1, '`', ''
        elif c == '/' and (last == '' or last in REGEX_AFTER or word in REGEX_AFTER_WORD):
            j, in_class = i + 1, False
            while j < n and src[j] != '\n':
                if src[j] == '\\':
                    j += 2
                    continue
                if src[j] == '[':
                    in_class = True
                elif src[j] == ']':
                    in_class = False
                elif src[j] == '/' and not in_class:
                    break
                j += 1
            j += 1
            while j < n and src[j].isalpha():
                j += 1
            yield 'regex', i, j
            i, last, word = j, '/', ''
        elif c.isalnum() or c in '_$':
            j = i
            while j < n and (src[j].isalnum() or src[j] in '_$'):
                j += 1
            i, last, word = j, 'a', src[i:j]
        else:
            i, last, word = i + 1, c, ''


def english(name, src, words, missing):
    out, at = [], 0
    for kind, a, b in lex(src):
        text = src[a:b]
        if kind == 'comment' or not CYRILLIC.search(text):
            continue
        if kind != 'single':
            # Handled by hand below, or the check at the end says so.
            continue
        russian = text[1:-1]
        if russian not in words:
            missing.append((name, russian))
            continue
        out.append(src[at:a])
        out.append("'" + words[russian].replace('\\', '\\\\').replace("'", "\\'") + "'")
        at = b
    out.append(src[at:])
    made = ''.join(out)
    for old, new in BY_HAND.get(name, []):
        if made.count(old) < 1:
            sys.exit(f'{name}.js: the piece changed by hand is gone: {old}')
        made = made.replace(old, new)
    return made


def main():
    check = '--check' in sys.argv[1:]
    words = json.loads(WORDS.read_text(encoding='utf-8'))
    missing, stale, used = [], [], set()
    for name in FILES:
        src = (PAGE / 'js' / f'{name}.js').read_text(encoding='utf-8')
        used.update(src[a + 1:b - 1] for kind, a, b in lex(src) if kind == 'single')
        made = english(name, src, words, missing)
        left = [made[a:b] for kind, a, b in lex(made) if kind != 'comment' and CYRILLIC.search(made[a:b])]
        if left and not missing:
            sys.exit(f'{name}.js: Russian left outside the strings: {left[:3]}')
        target = PAGE / 'js' / 'en' / f'{name}.js'
        if check:
            if not target.exists() or target.read_text(encoding='utf-8') != made:
                stale.append(name)
        else:
            target.parent.mkdir(exist_ok=True)
            target.write_text(made, encoding='utf-8')
    for name, russian in missing:
        print(f'no English for a string of {name}.js: {russian}')
    unused = [russian for russian in words if russian not in used]
    if unused:
        print(f'{len(unused)} entries of {WORDS.name} are no longer on the page, e.g. {unused[0]!r}')
    if missing:
        sys.exit(1)
    if stale:
        sys.exit('js/en is stale, run python3 scripts/deeds_english.py: ' + ', '.join(stale))
    print('deeds page: English is in step' if check else f'deeds page: js/en written, {len(FILES)} files')


if __name__ == '__main__':
    main()
