#!/usr/bin/env python3
"""
check_plate_lettering.py — do the words fit the piece they stand on?

The interface is painted: plates, tabs and boxes of a fixed height, with the
words set over them in code. Nothing in SwiftUI complains when the words need
more room than the piece has. They are simply drawn over its rim, and it is
found on a phone, by eye (Art, 2026-12-26, the dungeon plate on the world map:
"the level sticks out past the edge … such slips are frequent").

What this gate checks
---------------------
For every fixed height in the client (`.frame(height:)`, a kit button, a
button style that is given a height) it adds up what the content needs at
the least and compares it with the room:

1. Lettering on a painted plate. The face inside the rim is 76.5 % of the
   plate's height (`ForgedKitMetrics.plateFaceTop / plateFaceBottom`). The ink
   of the lines, from the top of the first capital to the last baseline, must
   leave at least PLATE_AIR points of that face free.
2. Lettering in any other fixed frame must leave at least FRAME_AIR points.
   On a plate, two lines or more are also checked at each edge: a stack of line
   boxes sits low, and its last line can stand on the rim while the sum still
   fits ("Rematch / Free, once a day", Art, 2026-12-28). RIM_AIR points between
   the ink and the rim, above and below.
3. Lines stacked with a picture, and kit buttons, must not be taller than the
   frame they are put in. A kit button keeps its own height whatever frame it
   is given, so `.buttonStyle(.primary)` followed by `.frame(height: 44)` is
   a 56 pt plate hanging out of a 44 pt slot. Art alone is left be: crests and
   end caps hang over their slots on purpose.

Text is measured with the game's own font files (ascent, descent and cap
height from `Resources/Fonts`), the sizes come from `Theme/*.swift`.

4. Two lines or more on a forged panel or well of any height: its rim takes 7 pt
   (8 on the big one), so words 8 pt from its edge touch it. PANEL_AIR points
   must stay between the last baseline (or the first capital) and the rim.

5. A line that can grow (anything but a short fixed word) and may not wrap
   (`.lineLimit(1)`) must be allowed to shrink before it is cut with "…".

How it reads the code
---------------------
A label or a style that a function of the same file makes (`buttonLabel(button)`,
`.buttonStyle(resolveButtonStyle(…))`) is followed into that function.
Swift is not parsed. Blocks are followed by their brackets, a `VStack` adds
its children up with its spacing, every other container takes the tallest
child, `if` / `switch` take the tallest branch, modifiers are applied in
order. Whatever the script cannot measure counts as zero: the need it reports
is a lower bound, so a finding is never a guess upwards, and a clean run does
not prove a screen (a height that is computed, a width, a long word are all
outside it). `.inkLine(capHeight)` (`Theme/ForgedKit.swift`) is read as a
line that needs exactly its cap height.

When it is wrong about a place, say so there, with the reason:

    .frame(height: 40)  // lettering: fits — the label scrolls

Usage
-----
    python3 scripts/check_plate_lettering.py            # fail on findings
    python3 scripts/check_plate_lettering.py --report   # everything measured, tightest first
"""
import ast
import bisect
import glob
import os
import re
import struct
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, 'Hexbound', 'Hexbound')
REPORT_ALL = '--report' in sys.argv

# Points of the face that must stay free around the ink, top and bottom together.
PLATE_AIR = 5.0
FRAME_AIR = 2.0
# Points between the ink of two lines or more and the plate's rim, at each edge.
RIM_AIR = 4.0
# The same for a panel or a well, measured on `fk-panel-sm` and `fk-panel`.
PANEL_AIR = 7.0
PANEL_RIM_SMALL, PANEL_RIM_BIG = 6.7, 8.3
# What the rim takes of a kit plate's height, and how much of that is on top.
PLATE_RIM = 0.235
PLATE_RIM_TOP = 0.115
# Drawn with a painted piece behind them.
PLATE_WORDS = re.compile(r'ForgedPlate|ForgedTag|ForgedIconPlate|ForgedBannerStrip|forgedWell|npcForgedPlate|fk-plate|PlateBed')
WAIVER = re.compile(r'//\s*lettering:\s*fits')


# ---------------------------------------------------------------- fonts
def font_metrics(path):
    """line, ascent, descent and cap height of a TrueType file, per point of size."""
    data = open(path, 'rb').read()
    count = struct.unpack('>H', data[4:6])[0]
    tables = {}
    for i in range(count):
        tag, _, offset, _ = struct.unpack('>4sIII', data[12 + 16 * i:28 + 16 * i])
        tables[tag.decode('latin-1')] = offset
    upm = struct.unpack('>H', data[tables['head'] + 18:tables['head'] + 20])[0]
    ascent, descent, gap = struct.unpack('>hhh', data[tables['hhea'] + 4:tables['hhea'] + 10])
    os2 = tables['OS/2']
    version = struct.unpack('>H', data[os2:os2 + 2])[0]
    cap = struct.unpack('>h', data[os2 + 88:os2 + 90])[0] if version >= 2 else int(ascent * 0.7)
    return dict(line=(ascent - descent + gap) / upm, asc=ascent / upm, desc=-descent / upm, cap=cap / upm)


FACE = {os.path.basename(f)[:-4]: font_metrics(f) for f in glob.glob(os.path.join(SRC, 'Resources', 'Fonts', '*.ttf'))}
# San Francisco, for `.system(size:)`.
SYSTEM = dict(line=1.193, asc=0.952, desc=0.241, cap=0.705)


# ---------------------------------------------------------------- source
def strip(src):
    """Comments and string contents blanked, positions kept."""
    out, i, n = [], 0, len(src)
    while i < n:
        if src.startswith('//', i):
            j = src.find('\n', i)
            j = n if j < 0 else j
            out.append(' ' * (j - i))
            i = j
        elif src.startswith('/*', i):
            j = src.find('*/', i)
            j = n if j < 0 else j + 2
            out.append(re.sub(r'[^\n]', ' ', src[i:j]))
            i = j
        elif src.startswith('"""', i):
            j = src.find('"""', i + 3)
            j = n if j < 0 else j + 3
            out.append('"' + re.sub(r'[^\n]', '_', src[i + 1:j - 1]) + '"')
            i = j
        elif src[i] == '"':
            j, depth = i + 1, 0
            while j < n and (src[j] != '"' or depth) and src[j] != '\n':
                if src.startswith('\\(', j):
                    depth += 1
                    j += 2
                    continue
                if depth and src[j] == '(':
                    depth += 1
                if depth and src[j] == ')':
                    depth -= 1
                j += 2 if src[j] == '\\' else 1
            out.append('"' + re.sub(r'[^\n]', '_', src[i + 1:j]) + '"')
            i = j + 1
        else:
            out.append(src[i])
            i += 1
    return ''.join(out)


OPEN, CLOSE = '({[', ')}]'


def match(src, i):
    """Index just past the bracket that closes src[i]."""
    depth = 0
    for j in range(i, len(src)):
        c = src[j]
        if c in OPEN:
            depth += 1
        elif c in CLOSE:
            depth -= 1
            if depth == 0:
                return j + 1
    return len(src)


# ---------------------------------------------------------------- numbers
CONST_RE = re.compile(r'(?:(?:private|fileprivate|static|nonisolated)\s+)*(?:let|var)\s+(\w+)\s*(?::\s*CGFloat)?\s*(?:=|\{\s*(?:return\s+)?)\s*([^\n{}"]+?)\s*\}?\s*$', re.M)
THEME_TYPES = ('LayoutConstants', 'DarkFantasyTheme', 'ForgedKitMetrics', 'HeraldMetrics', 'ItemSlotMetrics', 'MotionConstants')


class Scope:
    """Named numbers: the theme's, a file's types', and where in the file we are."""

    def __init__(self):
        self.theme = {}
        self.types = {}
        self.spans = []
        self.here = 0

    def lookup(self, owner, name, seen):
        expr = None
        if owner in ('', 'Self'):
            best = None
            for start, end, consts in self.spans:
                if start <= self.here < end and name in consts and (best is None or start > best[0]):
                    best = (start, consts[name])
            expr = best[1] if best else None
        elif owner in self.types:
            expr = self.types[owner].get(name)
        if expr is None and (owner in THEME_TYPES or owner in ('', 'Self')):
            expr = self.theme.get(name)
        if expr is None or name in seen:
            return None
        return self.value(expr, seen | {name})

    def value(self, expr, seen=frozenset()):
        """A plain arithmetic expression over named numbers, or None."""
        expr = expr.strip()
        ternary = re.fullmatch(r'[^?]+\?\s*([^:]+):\s*(.+)', expr)
        if ternary:
            a, b = self.value(ternary[1], seen), self.value(ternary[2], seen)
            return max(a, b) if a is not None and b is not None else None

        def swap(m):
            owner = (m[1] or '').rstrip('.').split('.')[-1]
            v = self.lookup(owner, m[2], seen)
            return repr(v) if v is not None else '__unknown__'

        plain = re.sub(r'((?:[A-Za-z_]\w*\.)*)([A-Za-z_]\w*)', swap, expr)
        if '__unknown__' in plain or not re.fullmatch(r'[\d\s.+\-*/()e]+', plain):
            return None
        try:
            tree = ast.parse(plain, mode='eval')
            for node in ast.walk(tree):
                if not isinstance(node, (ast.Expression, ast.BinOp, ast.UnaryOp, ast.Constant, ast.Add, ast.Sub,
                                         ast.Mult, ast.Div, ast.USub, ast.UAdd)):
                    return None
            return float(eval(compile(tree, '<number>', 'eval')))
        except (SyntaxError, ZeroDivisionError, ValueError, TypeError):
            return None


SCOPE = Scope()
THEME_SRC = '\n'.join(strip(open(f).read()) for f in sorted(glob.glob(os.path.join(SRC, 'Theme', '*.swift'))))
for m in CONST_RE.finditer(THEME_SRC):
    SCOPE.theme.setdefault(m[1], m[2])
FACE_NAMES = dict(re.findall(r'static let (\w+) = "([\w-]+)"', '\n'.join(
    open(f).read() for f in glob.glob(os.path.join(SRC, 'Theme', '*.swift')))))

# The theme's fonts: token → (face, size expression).
FONT = {}
RAW_THEME = '\n'.join(open(f).read() for f in sorted(glob.glob(os.path.join(SRC, 'Theme', '*.swift'))))
for m in re.finditer(r'static (?:let|var) (\w+)(?:\s*:\s*Font)?\s*(?:=|\{)\s*(?:return\s+)?\.?(?:Font\.)?custom\(\s*([^,]+),\s*(?:size|fixedSize):\s*([^)]+)\)', RAW_THEME):
    face = m[2].strip().strip('"')
    FONT[m[1]] = (FACE_NAMES.get(face, face), m[3])
for m in re.finditer(r'static (?:let|var) (\w+)(?:\s*:\s*Font)?\s*(?:=|\{)\s*(?:return\s+)?\.?(?:Font\.)?system\(size:\s*([^,)]+)', RAW_THEME):
    FONT.setdefault(m[1], ('system', m[2]))


def font_of(expr):
    """(metrics, size, name) of a `.font(...)` argument, or None."""
    expr = expr.strip()
    m = re.match(r'(?:DarkFantasyTheme)?\.(\w+)', expr)
    if m and m[1] in FONT:
        face, size = FONT[m[1]]
        size = SCOPE.value(size)
        if size:
            return FACE.get(face, SYSTEM), size, m[1]
    m = re.match(r'(?:Font)?\.custom\(\s*([^,]+),\s*(?:size|fixedSize):\s*([^)]+)', expr)
    if m:
        face = m[1].strip().strip('"').split('.')[-1]
        face = FACE_NAMES.get(face, face)
        size = SCOPE.value(m[2])
        if size:
            return FACE.get(face, SYSTEM), size, f'{face} {size:g}'
    m = re.match(r'(?:Font)?\.system\(size:\s*([^,)]+)', expr)
    if m and SCOPE.value(m[1]):
        return SYSTEM, SCOPE.value(m[1]), f'system {SCOPE.value(m[1]):g}'
    return None


# Kit buttons of a fixed height: style → (height, caption font).
BUTTON = {}
STYLES = strip(open(os.path.join(SRC, 'Theme', 'ButtonStyles.swift')).read())
for m in re.finditer(r'struct (\w+): ButtonStyle \{', STYLES):
    body = STYLES[m.end():match(STYLES, m.end() - 1)]
    if 'ForgedButtonChrome' not in body:
        continue
    height = re.search(r'layout:\s*\.fullWidth\(height:\s*([^)]+)\)', body)
    font = re.search(r'font:\s*([\w.]+)', body)
    fixed = SCOPE.value(height[1]) if height else (None if 'layout:' in body else SCOPE.value('LayoutConstants.buttonHeightLG'))
    BUTTON[m[1]] = (fixed, font[1] if font else 'DarkFantasyTheme.buttonLabel')
SHORT = {}
for m in re.finditer(r'static (?:var|func) (\w+)[^{]*\{\s*(\w+)\(', STYLES):
    if m[2] in BUTTON:
        SHORT[m[1]] = m[2]


# ---------------------------------------------------------------- layout
class Need:
    """What a view asks for at the least. `top` and `bottom` are the empty parts of its
    first and last line box (above the capitals, below the baseline); None = not lettering."""
    __slots__ = ('h', 'why', 'lines', 'top', 'bottom', 'button')

    def __init__(self, h=0.0, why='', lines=0, top=None, bottom=None, button=False):
        self.h, self.why, self.lines, self.top, self.bottom, self.button = h, why, lines, top, bottom, button

    def boxed(self, h, why, button=False):
        """A thing of a set height: what is inside no longer counts as lettering."""
        return Need(h, why, button=button)


FINDINGS = []


def statements(src, start, end):
    """Top-level statements of a block body, as (start, end)."""
    spans, i, begin = [], start, None
    while i < end:
        c = src[i]
        if c in OPEN:
            if begin is None:
                begin = i
            i = min(match(src, i), end)
            continue
        if c == '\n':
            k = i + 1
            while k < end and src[k] in ' \t\n':
                k += 1
            rest = src[k:k + 48]
            goes_on = k < end and (src[k] in '.?:)]}+-*/&|,=' or rest.startswith('else') or re.match(r'\w+:\s*\{', rest))
            before = src[begin:i].rstrip() if begin is not None else ''
            if before.endswith((',', '(', '=', '?', '+', '-', '*', '&&', '||', '->')):
                goes_on = True
            if begin is not None and not goes_on:
                spans.append((begin, i))
                begin = None
            i += 1
            continue
        if c == ';':
            if begin is not None:
                spans.append((begin, i))
                begin = None
        elif begin is None and c not in ' \t':
            begin = i
        i += 1
    if begin is not None:
        spans.append((begin, end))
    return spans


HELPER = re.compile(r'(?:func|var)\s+(\w+)\s*(?:\([^{]*?\))?\s*(?:->|:)\s*some\s+(View|ButtonStyle)\s*\{')


def helpers(src):
    """What the file's own functions make: name → (kind, body start, body end)."""
    return {m[1]: (m[2], m.end(), match(src, m.end() - 1) - 1) for m in HELPER.finditer(src)}


def style_of(src, args, ctx):
    """The kit style a `.buttonStyle(...)` argument comes to, or None."""
    word = re.match(r'\s*\.?(\w+)', args)
    if not word:
        return None
    key = SHORT.get(word[1], word[1])
    if key in BUTTON:
        return key
    blob = args
    made = ctx.get('helpers', {}).get(word[1])
    if made and made[0] == 'ButtonStyle':
        blob = src[made[1]:made[2]]
    # AnyButtonStyle(PrimaryButtonStyle()), alone or in a switch: the lowest plate.
    found = [s for s in re.findall(r'AnyButtonStyle\(\s*(\w+)', blob) if s in BUTTON and BUTTON[s][0]]
    return min(found, key=lambda s: BUTTON[s][0]) if found else key


def modifiers(src, start, end):
    """`.name(args) { closure }` calls of a statement, in order."""
    mods, i = [], start
    while i < end:
        c = src[i]
        if c in OPEN:
            i = match(src, i)
            continue
        if c == '.' and i + 1 < end and (src[i + 1].isalpha() or src[i + 1] == '_'):
            m = re.match(r'\.(\w+)', src[i:end])
            name, j, args, closures = m[1], i + m.end(), '', []
            if j < end and src[j] == '(':
                k = match(src, j)
                args, j = src[j + 1:k - 1], k
            while True:
                k = j
                while k < end and src[k] in ' \t':
                    k += 1
                if k < end and src[k] == '{':
                    e = match(src, k)
                    closures.append((k + 1, e - 1))
                    j = e
                else:
                    break
            mods.append((name, args, closures, i))
            i = j
            continue
        i += 1
    return mods


def combine(needs, mode, spacing):
    needs = [n for n in needs if n is not None]
    if not needs:
        return Need()
    if mode == 'v':
        shown = [n for n in needs if n.h > 0]
        if not shown:
            return Need()
        why = ' + '.join(n.why for n in shown if n.why)
        if spacing and len(shown) > 1:
            why += f' (spacing {spacing:g})'
        return Need(sum(n.h for n in shown) + spacing * (len(shown) - 1), why, sum(n.lines for n in shown),
                    shown[0].top, shown[-1].bottom, any(n.button for n in shown))
    return max(needs, key=lambda n: n.h)


def measure_block(src, start, end, ctx):
    return [measure(src, s, e, ctx) for s, e in statements(src, start, end)]


CONTAINERS = ('HStack', 'LazyHStack', 'ZStack', 'Group', 'Button', 'NavigationLink', 'ForEach', 'Section', 'Label')
SKIP = ('let', 'var', 'case', 'default', 'else', 'func', 'struct', 'private', 'static', 'import', 'enum', 'extension',
        'class', 'init', 'guard', 'return', 'for', 'while', 'do', 'try', 'await', 'defer', 'throw')


def measure(src, s, e, ctx):
    SCOPE.here = s
    head = re.match(r'\s*(?:return\s+)?([\w.]+)', src[s:e])
    if not head:
        return None
    word = head[1]

    if word in ('if', 'switch'):
        needs, i = [], s
        if word == 'switch':
            b = src.find('{', s, e)
            if b < 0:
                return None
            j = match(src, b)
            pos = b + 1
            for part in re.split(r'\n[ \t]*(?:case\b[^\n]*:|default:)', src[b + 1:j - 1]):
                at = src.find(part, pos) if part else pos
                needs.append(combine(measure_block(src, at, at + len(part), ctx), ctx['mode'], ctx['spacing']))
                pos = at + len(part)
        else:
            while i < e:
                if src[i] == '{':
                    j = match(src, i)
                    needs.append(combine(measure_block(src, i + 1, j - 1, ctx), ctx['mode'], ctx['spacing']))
                    i = j
                elif src[i] in '([':
                    i = match(src, i)
                else:
                    i += 1
        return max(needs, key=lambda n: n.h) if needs else None
    if word in SKIP:
        return None

    # name(args) { closure } label: { closure }
    i, args, closures = s + head.end(), '', []
    if i < e and src[i] == '(':
        j = match(src, i)
        args, i = src[i + 1:j - 1], j
    while True:
        k = i
        while k < e and src[k] in ' \t\n':
            k += 1
        label = re.match(r'(\w+):\s*', src[k:e])
        name = None
        if label and k + label.end() < e and src[k + label.end()] == '{':
            name, k = label[1], k + label.end()
        if k < e and src[k] == '{':
            j = match(src, k)
            closures.append((name, k + 1, j - 1))
            i = j
        else:
            break
    mods = modifiers(src, i, e)

    inner = dict(ctx)
    for name, a, _, _ in mods:
        if name == 'font':
            inner['font'] = font_of(a) or inner.get('font')
        elif name == 'buttonStyle':
            style = style_of(src, a, ctx)
            if style in BUTTON:
                inner['font'] = font_of(BUTTON[style][1]) or inner.get('font')

    base = word.split('.')[-1]
    need = Need()
    if base == 'Text' and word in ('Text', 'SwiftUI.Text'):
        font, shrink, ink = inner.get('font'), 1.0, None
        for name, a, _, _ in mods:
            if name == 'font':
                font = font_of(a) or font
            elif name == 'minimumScaleFactor':
                shrink = SCOPE.value(a) or 1.0
            elif name == 'inkLine':
                ink = SCOPE.value(a)
        if ink:
            need = Need(ink, f'ink {ink:.1f}', 1, 0.0, 0.0)
        elif font:
            face, size, token = font
            size *= shrink
            need = Need(face['line'] * size, f'{token} {face["line"] * size:.1f}', 1,
                        (face['asc'] - face['cap']) * size, face['desc'] * size)
    elif base in ('VStack', 'LazyVStack'):
        spacing = re.search(r'spacing:\s*([^,]+)', args)
        spacing = (SCOPE.value(spacing[1]) or 0.0) if spacing else 0.0
        inner['mode'], inner['spacing'] = 'v', spacing
        if closures:
            need = combine(measure_block(src, closures[-1][1], closures[-1][2], inner), 'v', spacing)
    elif base in CONTAINERS:
        inner['mode'], inner['spacing'] = 'z', 0.0
        body = None
        if base == 'Button':
            for name, a, b in closures:
                if name == 'label':
                    body = (a, b)
            if body is None and closures and re.search(r'\baction:', args):
                body = closures[-1][1:]
        elif closures:
            body = closures[-1][1:]
        if body:
            need = combine(measure_block(src, body[0], body[1], inner), 'z', 0.0)

    elif word == base and ctx.get('helpers', {}).get(base, ('',))[0] == 'View' and base not in ctx.get('inside', ()):
        _, a, b = ctx['helpers'][base]
        inner['mode'], inner['spacing'] = 'z', 0.0
        inner['inside'] = (*ctx.get('inside', ()), base)
        need = combine(measure_block(src, a, b, inner), 'z', 0.0)
        SCOPE.here = s

    blob = ' '.join(a + ' ' + ' '.join(src[x:y] for x, y in cls) for _, a, cls, _ in mods)
    painted = bool(PLATE_WORDS.search(blob))
    # Free space over and under the content, as paddings and heights add it.
    words, over, under = need, 0.0, 0.0
    for name, a, _, pos in mods:
        if name == 'padding' and need.h:
            a = a.strip()
            edges = re.match(r'(\[[^\]]*\]|\.\w+)\s*(?:,\s*(.+))?$', a)
            if not a:
                add = 32.0
            elif edges:
                value = SCOPE.value(edges[2]) if edges[2] else 16.0
                sides = 2 if ('.vertical' in edges[1] or edges[1] == '.all') else len(re.findall(r'\.top|\.bottom', edges[1]))
                add = (value or 0.0) * sides
            else:
                add = 2 * (SCOPE.value(a) or 0.0)
            sides = edges[1] if edges else '.vertical'
            step = (SCOPE.value(edges[2]) if edges[2] else 16.0) if edges else (SCOPE.value(a) if a else 16.0)
            over += (step or 0.0) * ('.vertical' in sides or '.top' in sides or sides == '.all')
            under += (step or 0.0) * ('.vertical' in sides or '.bottom' in sides or sides == '.all')
            if add > 0:
                need = Need(need.h + add, need.why + f' + padding {add:g}', need.lines, need.top, need.bottom, need.button)
        elif name == 'frame':
            fixed = re.search(r'(?<![a-zA-Z])height:\s*([^,]+(?:\?[^,]+:[^,]+)?)', a)
            least = re.search(r'minHeight:\s*([^,]+)', a)
            room = SCOPE.value(fixed[1]) if fixed else None
            tall = room if room is not None else (SCOPE.value(least[1]) if least else None)
            if tall and tall > need.h:
                over, under = over + (tall - need.h) / 2, under + (tall - need.h) / 2
            if room is not None:
                judge(ctx, pos, need, room, painted, 'frame')
                need = need.boxed(room, f'[{room:g}]')
            elif least and (SCOPE.value(least[1]) or 0) > need.h:
                need = need.boxed(SCOPE.value(least[1]), f'[at least {SCOPE.value(least[1]):g}]')
        elif name in ('forgedPanel', 'forgedWell') or (name == 'background' and 'ForgedPanel(' in a):
            if words.lines > 1 and words.top is not None and words.bottom is not None:
                small = name == 'forgedWell' or 'small: true' in a
                rim = PANEL_RIM_SMALL if small else PANEL_RIM_BIG
                top, bottom = over + words.top - rim, under + words.bottom - rim
                spare = min(top, bottom)
                FINDINGS.append(dict(file=ctx['file'], pos=pos, bad=spare < PANEL_AIR, spare=spare, why=words.why, what=name,
                                     lines=words.lines, says=f'{top:.1f} pt between the rim and the first capitals, '
                                     f'{bottom:.1f} under the last baseline, {PANEL_AIR:g} wanted'))
        elif name == 'buttonStyle':
            style = re.match(r'\s*\.?(\w+)', a)
            key = style_of(src, a, ctx)
            if key in BUTTON and BUTTON[key][0]:
                judge(ctx, pos, need, BUTTON[key][0], True, f'kit button .{style[1]}')
                need = need.boxed(BUTTON[key][0], f'[.{style[1]} {BUTTON[key][0]:g}]', button=True)
            else:
                given = re.search(r'(?<![a-zA-Z])height:\s*(.+?)\)?\s*$', a)
                room = SCOPE.value(given[1].rstrip(')')) if given else None
                if room is not None and style:
                    own = re.search(r'struct ' + re.escape(style[1]) + r'\b[^{]*\{', src)
                    plate = bool(own and PLATE_WORDS.search(src[own.end():match(src, own.end() - 1)]))
                    judge(ctx, pos, need, room, plate, f'{style[1]}')
                    need = need.boxed(room, f'[{room:g}]')
    return need


def judge(ctx, pos, need, room, painted, what):
    if need.h <= 0:
        return
    lettering = need.top is not None and need.bottom is not None
    if lettering:
        face = room * (1 - PLATE_RIM) if painted else room
        used = need.h - need.top - need.bottom
        air = PLATE_AIR if painted else FRAME_AIR
        spare = face - used
        bad = spare < air
        edge = ''
        if painted and need.lines > 1:
            # The content is centred in the plate, its ink need not be.
            gap = (room - need.h) / 2
            over = gap + need.top - room * PLATE_RIM_TOP
            under = gap + need.bottom - room * (PLATE_RIM - PLATE_RIM_TOP)
            if min(over, under) < RIM_AIR:
                bad, spare = True, min(spare, over, under)
                edge = f'; {over:.1f} over the ink, {under:.1f} under it, {RIM_AIR:g} wanted at each edge'
        says = (f'{need.lines} line{"s" if need.lines != 1 else ""} of ink need {used:.1f} pt, '
                + (f'the plate\'s face is {face:.1f} of its {room:g}' if painted else f'the frame is {room:g}')
                + f': {face - used:.1f} to spare, {air:g} wanted{edge}')
    elif need.lines or need.button:
        # Lines with a picture over or under them, or a kit button: no ink to
        # count from, the boxes themselves must fit.
        spare = room - need.h
        bad = spare < -0.5
        says = f'{need.h:.1f} pt of content in a frame of {room:g}'
    else:
        # Art alone may hang over its slot on purpose (crests, end caps).
        return
    FINDINGS.append(dict(file=ctx['file'], pos=pos, bad=bad, spare=spare, says=says, why=need.why, what=what,
                         lines=need.lines))


SHORT_WORDS = re.compile(r'"[^"\\]{1,14}"')


def cut_lines(src, raw):
    """Positions of one-line texts that are cut before they shrink."""
    for m in re.finditer(r'(?<![\w.])Text\(', src):
        i = match(src, m.end() - 1)
        words = raw[m.end():i - 1].strip()
        given = {}
        while True:
            k = re.match(r'\s*\.(\w+)', src[i:])
            if not k:
                break
            i, args = i + k.end(), ''
            if i < len(src) and src[i] == '(':
                j = match(src, i)
                args, i = src[i + 1:j - 1], j
            while re.match(r'[ \t]*\{', src[i:]):
                i = match(src, src.index('{', i))
            given[k[1]] = args.strip()
        if given.get('lineLimit') != '1' or given.keys() & {'minimumScaleFactor', 'fixedSize', 'inkLine'}:
            continue
        # A short fixed word, or a choice between such words, cannot grow.
        choice = re.fullmatch(r'[^"?]*\?\s*(".*")\s*:\s*(".*")', words)
        if all(SHORT_WORDS.fullmatch(w) for w in (choice.groups() if choice else (words,))):
            continue
        yield m.start(), words


def main():
    files = sorted(glob.glob(os.path.join(SRC, '**', '*.swift'), recursive=True))
    out = []
    for path in files:
        rel = os.path.relpath(path, ROOT)
        if os.sep + 'Dev' + os.sep in rel:
            continue
        raw = open(path).read()
        src = strip(raw)
        breaks = [m.start() for m in re.finditer('\n', raw)]
        lines = raw.split('\n')
        SCOPE.types, SCOPE.spans = {}, []
        for m in re.finditer(r'\b(?:struct|enum|class|extension|actor)\s+(\w+)[^{\n]*\{', src):
            end = match(src, m.end() - 1)
            consts = {c[1]: c[2] for c in CONST_RE.finditer(src[m.end():end])}
            SCOPE.spans.append((m.end(), end, consts))
            SCOPE.types.setdefault(m[1], {}).update(consts)
        before = len(FINDINGS)
        made = helpers(src)
        try:
            for m in re.finditer(r'(?:var \w+: some View|func \w+\([^)]*\)\s*->\s*some View)\s*\{', src):
                end = match(src, m.end() - 1)
                measure_block(src, m.end(), end - 1, dict(file=rel, mode='z', spacing=0.0, helpers=made))
        except RecursionError:
            print(f'{rel}: too deep to follow, skipped', file=sys.stderr)
        for pos, words in cut_lines(src, raw):
            FINDINGS.append(dict(file=rel, pos=pos, bad=True, spare=0.0, what='Text', lines=1, why=' '.join(words.split())[:80],
                                 says='one line that is cut with "…" before it shrinks: add .minimumScaleFactor(0.75) or let it wrap'))
        for f in FINDINGS[before:]:
            f['line'] = bisect.bisect_right(breaks, f['pos']) + 1
            near = '\n'.join(lines[max(0, f['line'] - 2):f['line']])
            f['waived'] = bool(WAIVER.search(near))
            out.append(f)

    seen, unique = set(), []
    for f in out:
        key = (f['file'], f['line'], f['says'])
        if key not in seen:
            seen.add(key)
            unique.append(f)

    bad = [f for f in unique if f['bad'] and not f['waived']]
    if REPORT_ALL:
        for f in sorted(unique, key=lambda f: f['spare']):
            mark = 'FAIL' if f['bad'] and not f['waived'] else ('said to fit' if f['bad'] else 'ok')
            print(f"{mark:11s} {f['file']}:{f['line']}  {f['what']}: {f['says']}\n            {f['why']}")
        print(f'\n{len(unique)} fixed heights measured in {len(files)} files, {len(bad)} do not fit.')
        return 0
    for f in sorted(bad, key=lambda f: f['spare']):
        print(f"{f['file']}:{f['line']}  {f['what']}: {f['says']}\n    {f['why']}")
    if bad:
        print(f'\n{len(bad)} place(s) where the words do not fit the piece they stand on.\n'
              'Give the piece the room, or set the lines by their ink (`.inkLine`, Theme/ForgedKit.swift).\n'
              'If the script is wrong about a place: `// lettering: fits — why` on that line.')
        return 1
    print(f'Lettering fits: {len(unique)} places measured.')
    return 0


if __name__ == '__main__':
    sys.exit(main())
