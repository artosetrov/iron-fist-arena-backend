#!/usr/bin/env python3
"""The boards of the deeds page (Hexbound/Hexbound/Resources/Deeds/js/levels.js).

Five puzzles are played on boards made here: queens (Standing Stones), zip (Pine
Trail), arrows (Root Burrow), sort (Lost Cart), rivets (Fallen Colossus). Each
has a deck of them, and core.js (`HX.deal`) hands out a new one every go. Every
board is solved before it is written, and kept about as hard as the one
board the prototype was tuned on.

    python3 scripts/deeds_levels.py          # build the decks again (the same every time)
    python3 scripts/deeds_levels.py --check  # solve every board of levels.js, touch nothing
"""
import json
import random
import sys
from collections import Counter, deque
from itertools import permutations
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / 'Hexbound/Hexbound/Resources/Deeds/js/levels.js'
DECK = 40
HEAD = '// Built by scripts/deeds_levels.py: every board was solved before it was written. A deck a puzzle, a board a go.\nwindow.HX_LEVELS = '
STEP = {'U': (-1, 0), 'D': (1, 0), 'L': (0, -1), 'R': (0, 1)}


# ---------- Standing Stones ----------
def queens_answers(lands):
    n = len(lands)
    return [list(p) for p in permutations(range(n))
            if all(abs(p[i] - p[i + 1]) > 1 for i in range(n - 1)) and len({lands[r][p[r]] for r in range(n)}) == n]


def queens_ok(b):
    n, lands = b['n'], b['lands']
    for land in range(n):  # a land is one piece
        cells = {(r, c) for r in range(n) for c in range(n) if lands[r][c] == land}
        if len(cells) < 2:
            return False
        seen, todo = set(), [next(iter(cells))]
        while todo:
            p = todo.pop()
            if p in seen or p not in cells:
                continue
            seen.add(p)
            todo += [(p[0] + y, p[1] + x) for y, x in STEP.values()]
        if seen != cells:
            return False
    return queens_answers(lands) == [b['sol']]


def queens(rng):
    n = 5
    places = [p for p in permutations(range(n)) if all(abs(p[i] - p[i + 1]) > 1 for i in range(n - 1))]
    while True:
        sol, names = rng.choice(places), rng.sample(range(n), n)
        lands = [[None] * n for _ in range(n)]
        for r in range(n):
            lands[r][sol[r]] = names[r]
        while any(None in row for row in lands):
            r, c = rng.randrange(n), rng.randrange(n)
            y, x = rng.choice(list(STEP.values()))
            if lands[r][c] is None and 0 <= r + y < n and 0 <= c + x < n:
                lands[r][c] = lands[r + y][c + x]
        b = {'n': n, 'lands': lands, 'sol': list(sol)}
        if max(Counter(sum(lands, [])).values()) <= 9 and queens_ok(b):
            return b


# ---------- Pine Trail ----------
def zip_answers(b, stop=99):
    """Full trails that take the lanterns in order and end on the last."""
    n, path = b['n'], [tuple(p) for p in b['path']]
    mark = {path[i]: k for k, i in enumerate(b['marks'])}
    seen, found = {path[0]}, 0

    def go(p, nxt):
        nonlocal found
        if len(seen) == n * n:
            found += 1
            return
        for y, x in STEP.values():
            q = (p[0] + y, p[1] + x)
            if not (0 <= q[0] < n and 0 <= q[1] < n) or q in seen or found >= stop:
                continue
            m = mark.get(q)
            if m is not None and (m != nxt or (m == len(mark) - 1 and len(seen) < n * n - 1)):
                continue
            seen.add(q)
            go(q, nxt + (m is not None))
            seen.discard(q)
    go(path[0], 1)
    return found


def zip_ok(b):
    n, p = b['n'], [tuple(q) for q in b['path']]
    return (len(set(p)) == len(p) == n * n and all(abs(a[0] - c[0]) + abs(a[1] - c[1]) == 1 for a, c in zip(p, p[1:]))
            and b['marks'][0] == 0 and b['marks'][-1] == n * n - 1 and 1 <= zip_answers(b) <= 12)


def zip_board(rng):
    n = 5
    while True:
        path = [(rng.randrange(n), rng.randrange(n))]
        while True:
            y, x = path[-1]
            free = [(y + a, x + b) for a, b in STEP.values() if 0 <= y + a < n and 0 <= x + b < n and (y + a, x + b) not in path]
            if not free:
                break
            path.append(rng.choice(free))
        if len(path) < n * n:
            continue
        b = {'n': n, 'path': [list(p) for p in path], 'marks': [0, 6, 12, 18, 24]}
        turns = sum(path[i + 1][0] - path[i][0] != path[i][0] - path[i - 1][0] for i in range(1, 24))
        if turns >= 12 and zip_ok(b):
            return b


# ---------- Root Burrow ----------
def way(b, root):
    y, x = root['cells'][-1]
    dy, dx = STEP[root['d']]
    out = []
    while True:
        y, x = y + dy, x + dx
        if not (0 <= y < b['h'] and 0 <= x < b['w']):
            return out
        out.append((y, x))


def arrows_waves(b):
    """How many roots are free at once, wave after wave; None when some never come out."""
    left, waves = dict(enumerate(b['roots'])), []
    while left:
        there = {tuple(c) for r in left.values() for c in r['cells']}
        free = [i for i, r in left.items() if not there & set(way(b, r))]
        if not free:
            return None
        waves.append(len(free))
        for i in free:
            del left[i]
    return waves


def arrows_ok(b):
    cells = [tuple(c) for r in b['roots'] for c in r['cells']]
    w = arrows_waves(b)
    return len(cells) == len(set(cells)) and w is not None and w[0] <= 5 and len(w) >= 3


def arrows(rng):
    W, H = 6, 7
    while True:
        b, there = {'w': W, 'h': H, 'roots': []}, set()
        for _ in range(500):  # laid backwards: the one laid last comes out first
            d, n = rng.choice('UDLR'), rng.choice([2, 2, 2, 3, 3, 4])
            y, x = rng.randrange(H), rng.randrange(W)
            cells = [(y + STEP[d][0] * k, x + STEP[d][1] * k) for k in range(n)]
            if any(not (0 <= r < H and 0 <= c < W) or (r, c) in there for r, c in cells):
                continue
            root = {'d': d, 'cells': [list(c) for c in cells]}
            if there & set(way(b, root)):
                continue
            b['roots'].append(root)
            there |= set(cells)
        if 12 <= len(b['roots']) <= 14 and len(there) >= 30 and arrows_ok(b):
            rng.shuffle(b['roots'])
            return b


# ---------- Lost Cart ----------
def sort_best(b):
    """The fewest moves that sort the carts, or None."""
    cap = b['cap']
    start = tuple(sorted(tuple(c) for c in b['carts']))
    done = lambda s: all(not c or (len(c) == cap and len(set(c)) == 1) for c in s)
    seen, todo = {start}, deque([(start, 0)])
    while todo:
        s, n = todo.popleft()
        if done(s):
            return n
        for i, a in enumerate(s):
            for j, c in enumerate(s):
                if i != j and a and len(c) < cap and (not c or c[-1] == a[-1]):
                    t = list(s)
                    t[i], t[j] = a[:-1], c + a[-1:]
                    t = tuple(sorted(t))
                    if t not in seen:
                        seen.add(t)
                        todo.append((t, n + 1))
    return None


def sort_ok(b):
    full = [c for c in b['carts'] if c]
    return sort_best(b) == b['best'] and 10 <= b['best'] <= 13 and all(len(set(c)) > 1 for c in full)


def sort_board(rng):
    while True:
        load = [0, 1, 2] * 4
        rng.shuffle(load)
        b = {'cap': 4, 'carts': [load[0:4], load[4:8], load[8:12], []]}
        b['best'] = sort_best(b)
        if b['best'] and sort_ok(b):
            return b


# ---------- Fallen Colossus ----------
def over(q, r, by):
    return q['x'] - by < r['x'] < q['x'] + q['w'] + by and q['y'] - by < r['y'] < q['y'] + q['h'] + by


class Rivets:
    def __init__(self, b):
        self.b, self.n = b, len(b['rivets'])
        self.on = [[i for i, r in enumerate(b['rivets']) if r['p'] == p] for p in range(len(b['plates']))]
        # the plates that lie on a rivet, by the game's own rule (g-misc.js, `covered`)
        self.lid = [[k for k, q in enumerate(b['plates']) if q['z'] > b['plates'][r['p']]['z'] and over(q, r, 6)] for r in b['rivets']]

    def open(self, gone):
        off = [all(i in gone for i in on) for on in self.on]
        return [i for i in range(self.n) if i not in gone and all(off[k] for k in self.lid[i])]

    def put(self, tray, i):
        c = self.b['rivets'][i]['c']
        t = tray + (c,)
        return tuple(v for v in t if v != c) if t.count(c) == 3 else tuple(sorted(t))

    def solvable(self):
        seen = set()

        def go(gone, tray):
            if len(gone) == self.n:
                return True
            if (gone, tray) in seen:
                return False
            seen.add((gone, tray))
            for i in sorted(self.open(gone), key=lambda i: -tray.count(self.b['rivets'][i]['c'])):
                t = self.put(tray, i)
                if len(t) < self.b['tray'] and go(gone | {i}, t):
                    return True
            return False
        return go(frozenset(), ())

    def hasty(self, rng, goes=300):
        """How often a hand gets through that takes what matches the tray and never thinks ahead."""
        won = 0
        for _ in range(goes):
            gone, tray = frozenset(), ()
            while len(gone) < self.n:
                there = self.open(gone)
                most = max(tray.count(self.b['rivets'][i]['c']) for i in there)
                i = rng.choice([i for i in there if tray.count(self.b['rivets'][i]['c']) == most])
                gone, tray = gone | {i}, self.put(tray, i)
                if len(tray) >= self.b['tray']:
                    break
            else:
                won += 1
        return won / goes


def rivets_ok(b):
    r = Rivets(b)
    return all(v % 3 == 0 for v in Counter(q['c'] for q in b['rivets']).values()) and r.solvable()


def rivets(rng):
    W, H = 300, 330
    while True:
        plates, rv = [], []
        for z, (w, h) in enumerate(rng.sample([(110, 110), (170, 72), (150, 84), (170, 72), (150, 84), (170, 72)], 6)):
            for _ in range(200):
                q = {'x': rng.randint(20, W - 20 - w), 'y': rng.randint(20, H - 20 - h), 'w': w, 'h': h, 'z': z}
                spots = [(x, y) for x in (q['x'] + 20, q['x'] + w - 20) for y in (q['y'] + 20, q['y'] + h - 20)]
                new = [{'x': x, 'y': y, 'p': z} for x, y in rng.sample(spots, 3)]
                # No rivet with a plate's edge across its middle, no two rivets under one finger.
                if any(over(q, r, 12) and not over(q, r, -2) for r in rv):
                    continue
                if any((a['x'] - c['x']) ** 2 + (a['y'] - c['y']) ** 2 < 34 ** 2 for a in new for c in rv):
                    continue
                plates.append(q)
                rv += new
                break
            else:
                break
        if len(plates) < 6 or max(p['y'] + p['h'] for p in plates) - min(p['y'] for p in plates) < 230:
            continue
        b = {'w': W, 'h': H, 'tray': 5, 'plates': plates, 'rivets': [{**r, 'c': 0} for r in rv]}
        if not 7 <= sum(1 for k in Rivets(b).lid if k) <= 11:
            continue
        for _ in range(8):
            colours = [0, 1, 2] * 6
            rng.shuffle(colours)
            for r, c in zip(b['rivets'], colours):
                r['c'] = c
            g = Rivets(b)
            if 0.06 <= g.hasty(rng) <= 0.3 and g.solvable():
                return b


GAMES = {'queens': (queens, queens_ok), 'zip': (zip_board, zip_ok), 'arrows': (arrows, arrows_ok),
         'sort': (sort_board, sort_ok), 'rivets': (rivets, rivets_ok)}
def read():
    s = OUT.read_text()
    return json.loads(s[s.index('{'):s.rindex('}') + 1])


def face(game, b):
    """What the player sees, to tell two boards apart."""
    if game == 'sort':
        return json.dumps(sorted(b['carts']))
    if game == 'zip':
        return json.dumps([b['path'][i] for i in b['marks']])
    return json.dumps({k: v for k, v in b.items() if k not in ('sol', 'best')})


def check(decks):
    bad = []
    for game, (_, ok) in GAMES.items():
        deck = decks.get(game) or []
        if len(deck) < DECK:
            bad.append(f'{game}: {len(deck)} boards, wants {DECK}')
        if len({face(game, b) for b in deck}) != len(deck):
            bad.append(f'{game}: a board is there twice')
        bad += [f'{game} #{i}: not solvable, or not as hard as it should be' for i, b in enumerate(deck) if not ok(b)]
    return bad


def main():
    if '--check' not in sys.argv:
        decks = {}
        for game, (make, _) in GAMES.items():
            rng = random.Random('hexbound ' + game)
            deck, seen = [], set()
            while len(deck) < DECK:
                b = make(rng)
                if face(game, b) not in seen:
                    seen.add(face(game, b))
                    deck.append(b)
            decks[game] = deck
            print(game, len(deck), flush=True)
        OUT.write_text(HEAD + json.dumps(decks, separators=(',', ':')) + ';\n')
    bad = check(read())
    print('\n'.join(bad) or f'Every board can be solved: {len(GAMES)} decks of {DECK}.')
    sys.exit(1 if bad else 0)


if __name__ == '__main__':
    main()
