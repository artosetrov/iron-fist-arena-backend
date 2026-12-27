#!/usr/bin/env python3
"""The boards of the deeds page (Hexbound/Hexbound/Resources/Deeds/js/levels.js).

Five puzzles are played on boards made here: queens (Standing Stones), zip (Pine
Trail), arrows (Root Burrow), sort (Lost Cart), rivets (Fallen Colossus). Each
has a deck of them, and core.js (`HX.deal`) hands out a new one every go. Every
board is solved before it is written, and kept about as hard as the one
board the prototype was tuned on.

The ten notches of difficulty (js/notches.js) have decks of their own in
js/notch-levels.js, one a notch; the third plays the old deck.

    python3 scripts/deeds_levels.py          # build the decks again (the same every time)
    python3 scripts/deeds_levels.py --check  # solve every board of both files, touch nothing
"""
import json
import random
import sys
from collections import Counter, deque
from itertools import permutations
from multiprocessing import Pool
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


# ---------- the notches ----------
NOTCH_OUT = OUT.with_name('notch-levels.js')
NOTCH_DECK = 16
NOTCH_HEAD = '// Built by scripts/deeds_levels.py: the boards of the ten notches (js/notches.js). The third plays the deck of levels.js.\nwindow.HX_NOTCH_LEVELS = '


def fighters(lands, stop=2):
    """The ways to stand one in every row, column and land, nobody touching, up to `stop` of them. -1 is a pit."""
    n, out = len(lands), []

    def go(r, cols, used, last, sol):
        if len(out) >= stop:
            return
        if r == n:
            out.append(sol)
            return
        for c in range(n):
            land = lands[r][c]
            if land < 0 or cols >> c & 1 or used >> land & 1 or abs(c - last) <= 1:
                continue
            go(r + 1, cols | 1 << c, used | 1 << land, c, sol + [c])
    go(0, 0, 0, -9, [])
    return out


def whole(cells):
    todo, seen = [next(iter(cells))], set()
    while todo:
        p = todo.pop()
        if p in cells and p not in seen:
            seen.add(p)
            todo += [(p[0] + y, p[1] + x) for y, x in STEP.values()]
    return seen == cells


def q_ok(b, n, least=2, pits=0, given=False):
    lands = b['lands']
    cells = [{(r, c) for r in range(n) for c in range(n) if lands[r][c] == k} for k in range(n)]
    return (b['n'] == n and all(len(c) >= least and whole(c) for c in cells) and sum(v < 0 for r in lands for v in r) == pits
            and fighters(lands) == [b['sol']] and ('given' in b) == given and ('void' in b) == (pits > 0))


def q_make(rng, n, least=2, pits=0, given=False):
    while True:
        sol, free = [], list(range(n))
        while len(sol) < n:  # one a row, nobody touching
            may = [c for c in free if not sol or abs(c - sol[-1]) > 1]
            if not may:
                sol, free = [], list(range(n))
                continue
            sol.append(rng.choice(may))
            free.remove(sol[-1])
        names = rng.sample(range(n), n)
        lands = [[None] * n for _ in range(n)]
        for r in range(n):
            lands[r][sol[r]] = names[r]
        for r, c in rng.sample([(r, c) for r in range(n) for c in range(n) if c != sol[r]], pits):
            lands[r][c] = -1
        for _ in range(20000):
            if not any(None in row for row in lands):
                break
            r, c = rng.randrange(n), rng.randrange(n)
            y, x = rng.choice(list(STEP.values()))
            if lands[r][c] is None and 0 <= r + y < n and 0 <= c + x < n and lands[r + y][c + x] not in (None, -1):
                lands[r][c] = lands[r + y][c + x]
        else:
            continue
        # Another answer is there: give one of its cells to a neighbour's land, until only ours is left.
        for _ in range(120):
            other = [a for a in fighters(lands) if a != sol]
            if not other:
                break
            r = rng.choice([r for r in range(n) if other[0][r] != sol[r]])
            c = other[0][r]
            near = [lands[r + y][c + x] for y, x in STEP.values() if 0 <= r + y < n and 0 <= c + x < n]
            near = [v for v in near if v >= 0 and v != lands[r][c]]
            if near:
                lands[r][c] = rng.choice(near)
        b = {'n': n, 'lands': lands, 'sol': sol}
        if pits:
            b['void'] = pits
        if given:  # the one whose land is the widest: the smallest is the easiest to find anyway
            size = Counter(v for row in lands for v in row)
            b['given'] = max(range(n), key=lambda r: size[lands[r][sol[r]]])
        if q_ok(b, n, least, pits, given):
            return b


def z_ok(b, n, lanterns, logs=0):
    p, off = [tuple(q) for q in b['path']], [tuple(q) for q in b.get('logs', [])]
    return (b['n'] == n and len(set(p + off)) == len(p) + len(off) == n * n and len(off) == logs and len(b['marks']) == lanterns
            and all(abs(a[0] - c[0]) + abs(a[1] - c[1]) == 1 for a, c in zip(p, p[1:]))
            and b['marks'][0] == 0 and b['marks'][-1] == len(p) - 1 and b['marks'] == sorted(set(b['marks'])))


def z_make(rng, n, lanterns, logs=0):
    # A trail over the whole field, shaken by the backbite move until nothing is left of the snake it was.
    while True:
        p = [(r, c if r % 2 == 0 else n - 1 - c) for r in range(n) for c in range(n)]
        for _ in range(n * n * 60):
            if rng.random() < 0.5:
                p.reverse()
            y, x = p[-1]
            q = rng.choice([(y + a, x + b) for a, b in STEP.values() if 0 <= y + a < n and 0 <= x + b < n])
            k = p.index(q)
            if k < len(p) - 2:
                p[k + 1:] = p[k + 1:][::-1]
        # The fallen trunks are cut off its two ends: what is left is a trail still.
        head = logs // 2
        off, p = p[:head] + p[len(p) - (logs - head):] if logs else [], p[head:len(p) - (logs - head)] if logs else p
        last = len(p) - 1
        marks = [0] + [round(last * k / (lanterns - 1)) + rng.choice([-1, 0, 0, 1]) for k in range(1, lanterns - 1)] + [last]
        b = {'n': n, 'path': [list(q) for q in p], 'marks': marks}
        if off:
            b['logs'] = [list(q) for q in off]
        turns = sum(p[i + 1][0] - p[i][0] != p[i][0] - p[i - 1][0] for i in range(1, last))
        if turns >= last * 0.5 and z_ok(b, n, lanterns, logs):
            return b


def a_ok(b, w, h, roots, lives, first, waves):
    cells = [tuple(c) for r in b['roots'] for c in r['cells']]
    v = arrows_waves(b)
    return ((b['w'], b['h'], len(b['roots']), b['lives']) == (w, h, roots, lives) and len(cells) == len(set(cells))
            and v is not None and v[0] <= first and len(v) >= waves)


def a_make(rng, w, h, roots, lives, first, waves):
    while True:
        b, there = {'w': w, 'h': h, 'lives': lives, 'roots': []}, set()
        for _ in range(900):
            if len(b['roots']) == roots:
                break
            d, n = rng.choice('UDLR'), rng.choice([2, 2, 2, 3, 3, 4])
            y, x = rng.randrange(h), rng.randrange(w)
            cells = [(y + STEP[d][0] * k, x + STEP[d][1] * k) for k in range(n)]
            if any(not (0 <= r < h and 0 <= c < w) or (r, c) in there for r, c in cells):
                continue
            root = {'d': d, 'cells': [list(c) for c in cells]}
            if there & set(way(b, root)):
                continue
            b['roots'].append(root)
            there |= set(cells)
        if len(b['roots']) == roots and a_ok(b, w, h, roots, lives, first, waves):
            rng.shuffle(b['roots'])
            return b


def load_sorts(b):
    """A way to sort the load, by moving whole runs; enough to know there is one."""
    cap = b['cap']
    seen = set()

    def go(s, deep):
        if all(not c or (len(c) == cap and len(set(c)) == 1) for c in s):
            return True
        key = tuple(sorted(s))
        if key in seen or len(seen) > 60000 or deep > 90:
            return False
        seen.add(key)
        moves = []
        for i, a in enumerate(s):
            if not a or (len(a) == cap and len(set(a)) == 1):
                continue
            run = len(a) - len(''.join(map(str, a)).rstrip(str(a[-1])))
            for j, c in enumerate(s):
                if i == j or len(c) == cap or (c and c[-1] != a[-1]) or (not c and run == len(a)):
                    continue
                k = min(run, cap - len(c))
                moves.append((not c, k != run, i, j, k))
        for _, _, i, j, k in sorted(moves):
            t = list(s)
            t[i], t[j] = t[i][:-k], t[j] + t[i][-k:]
            if go(tuple(t), deep + 1):
                return True
        return False
    return go(tuple(tuple(c) for c in b['carts']), 0)


def knots(b):
    """How often a piece lies on another kind: what has to be taken apart."""
    return sum(a != c for cart in b['carts'] for a, c in zip(cart, cart[1:]))


def s_ok(b, kinds, spare, least, most, dark=False):
    full = [c for c in b['carts'] if c]
    return (len(full) == kinds and len(b['carts']) == kinds + spare and Counter(sum(full, [])) == {k: 4 for k in range(kinds)}
            and all(len(set(c)) > 1 for c in full) and least <= knots(b) <= most and ('dark' in b) == dark and load_sorts(b))


def s_make(rng, kinds, spare, least, most, dark=False):
    while True:
        load = list(range(kinds)) * 4
        rng.shuffle(load)
        b = {'cap': 4, 'carts': [load[k * 4:k * 4 + 4] for k in range(kinds)] + [[] for _ in range(spare)]}
        if dark:
            b['dark'] = 1
        if s_ok(b, kinds, spare, least, most, dark):
            return b


def r_ok(b, plates, masters, tray, rust=0):
    count = Counter(q['c'] for q in b['rivets'])
    return (len(b['plates']) == plates and len(b['rivets']) == plates * 3 and set(count) == set(range(masters)) and b['tray'] == tray
            and all(v % 3 == 0 for v in count.values()) and sum('rust' in q for q in b['rivets']) == rust and Rivets(b).solvable())


def r_make(rng, plates, masters, tray, low, high, rust=0):
    W, H = 300, 330
    sizes = [(110, 110), (170, 72), (150, 84), (170, 72), (150, 84), (170, 72), (110, 110), (150, 84)][:plates]
    while True:
        got, rv = [], []
        for z, (w, h) in enumerate(rng.sample(sizes, plates)):
            for _ in range(300):
                q = {'x': rng.randint(16, W - 16 - w), 'y': rng.randint(16, H - 16 - h), 'w': w, 'h': h, 'z': z}
                spots = [(x, y) for x in (q['x'] + 20, q['x'] + w - 20) for y in (q['y'] + 20, q['y'] + h - 20)]
                new = [{'x': x, 'y': y, 'p': z} for x, y in rng.sample(spots, 3)]
                if any(over(q, r, 12) and not over(q, r, -2) for r in rv):
                    continue
                if any((a['x'] - c['x']) ** 2 + (a['y'] - c['y']) ** 2 < 34 ** 2 for a in new for c in rv):
                    continue
                got.append(q)
                rv += new
                break
            else:
                break
        if len(got) < plates:
            continue
        b = {'w': W, 'h': H, 'tray': tray, 'plates': got, 'rivets': [{**r, 'c': 0} for r in rv]}
        if sum(1 for k in Rivets(b).lid if k) < plates:
            continue
        for _ in range(10):
            colours = (list(range(masters)) * plates)[:plates]
            colours = [c for c in colours for _ in range(3)]
            rng.shuffle(colours)
            for r, c in zip(b['rivets'], colours):
                r['c'] = c
            g = Rivets(b)
            if low <= g.hasty(rng) <= high and g.solvable():
                for r in rng.sample(b['rivets'], rust):
                    r['rust'] = 1
                return b


# What each notch asks of a board: the maker and the check take the same words.
NOTCHES = {
    'queens': (q_make, q_ok, {1: dict(n=5, given=True), 2: dict(n=5), 4: dict(n=5, least=3), 5: dict(n=6), 6: dict(n=6, least=3), 7: dict(n=7),
                              8: dict(n=7, least=3), 9: dict(n=7, least=4), 10: dict(n=7, least=3, pits=5)}),
    'zip': (z_make, z_ok, {1: dict(n=4, lanterns=3), 2: dict(n=4, lanterns=5), 4: dict(n=5, lanterns=4), 5: dict(n=6, lanterns=6), 6: dict(n=6, lanterns=5),
                           7: dict(n=6, lanterns=4), 8: dict(n=7, lanterns=9), 9: dict(n=7, lanterns=6), 10: dict(n=7, lanterns=8, logs=5)}),
    'arrows': (a_make, a_ok, {1: dict(w=5, h=5, roots=6, lives=4, first=6, waves=2), 2: dict(w=5, h=6, roots=9, lives=4, first=6, waves=3),
                              4: dict(w=6, h=7, roots=13, lives=3, first=4, waves=5), 5: dict(w=6, h=8, roots=15, lives=3, first=5, waves=5),
                              6: dict(w=6, h=8, roots=15, lives=2, first=5, waves=5), 7: dict(w=7, h=8, roots=16, lives=2, first=6, waves=5),
                              8: dict(w=7, h=9, roots=18, lives=2, first=6, waves=6), 9: dict(w=7, h=9, roots=19, lives=2, first=6, waves=6),
                              10: dict(w=7, h=9, roots=20, lives=1, first=7, waves=6)}),
    'sort': (s_make, s_ok, {1: dict(kinds=3, spare=2, least=4, most=6), 2: dict(kinds=3, spare=2, least=8, most=9), 4: dict(kinds=4, spare=2, least=8, most=12),
                            5: dict(kinds=5, spare=2, least=10, most=12), 6: dict(kinds=5, spare=2, least=14, most=15), 7: dict(kinds=6, spare=2, least=12, most=14),
                            8: dict(kinds=6, spare=2, least=16, most=16), 9: dict(kinds=6, spare=2, least=18, most=18), 10: dict(kinds=6, spare=2, least=14, most=18, dark=True)}),
    'rivets': (r_make, r_ok, {1: dict(plates=4, masters=2, tray=5, low=0.9, high=1), 2: dict(plates=5, masters=3, tray=5, low=0.4, high=0.8),
                              4: dict(plates=7, masters=3, tray=5, low=0.05, high=0.2), 5: dict(plates=6, masters=4, tray=6, low=0.1, high=0.35),
                              6: dict(plates=7, masters=4, tray=6, low=0.06, high=0.2), 7: dict(plates=8, masters=4, tray=6, low=0.03, high=0.12),
                              8: dict(plates=7, masters=5, tray=7, low=0.08, high=0.3), 9: dict(plates=8, masters=5, tray=7, low=0.04, high=0.18),
                              10: dict(plates=8, masters=5, tray=7, low=0.08, high=0.35, rust=5)}),
}


GAMES = {'queens': (queens, queens_ok), 'zip': (zip_board, zip_ok), 'arrows': (arrows, arrows_ok),
         'sort': (sort_board, sort_ok), 'rivets': (rivets, rivets_ok)}
def read(path=OUT):
    s = path.read_text()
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


def notch_deck(job):
    game, notch = job
    make, _, asks = NOTCHES[game]
    rng = random.Random(f'hexbound {game} notch {notch}')
    deck, seen = [], set()
    while len(deck) < NOTCH_DECK:
        b = make(rng, **asks[notch])
        if face(game, b) not in seen:
            seen.add(face(game, b))
            deck.append(b)
    print(game, 'notch', notch, flush=True)
    return deck


def make_notches():
    jobs = [(game, notch) for game, (_, _, asks) in NOTCHES.items() for notch in asks]
    decks = {game: {} for game in NOTCHES}
    with Pool() as pool:
        for (game, notch), deck in zip(jobs, pool.map(notch_deck, jobs, 1)):
            decks[game][str(notch)] = deck
    return decks


def check_notches(decks):
    bad = []
    for game, (_, ok, asks) in NOTCHES.items():
        for notch, ask in asks.items():
            ask = {k: v for k, v in ask.items() if k not in ('low', 'high')}
            deck = decks.get(game, {}).get(str(notch)) or []
            if len(deck) < NOTCH_DECK or len({face(game, b) for b in deck}) != len(deck):
                bad.append(f'{game} notch {notch}: {len(deck)} boards, wants {NOTCH_DECK} different ones')
            bad += [f'{game} notch {notch} #{i}: not solvable, or not what the notch asks' for i, b in enumerate(deck) if not ok(b, **ask)]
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
        NOTCH_OUT.write_text(NOTCH_HEAD + json.dumps(make_notches(), separators=(',', ':')) + ';\n')
    bad = check(read()) + check_notches(read(NOTCH_OUT))
    print('\n'.join(bad) or f'Every board can be solved: {len(GAMES)} decks of {DECK}, and {NOTCH_DECK} a notch.')
    sys.exit(1 if bad else 0)


if __name__ == '__main__':
    main()
