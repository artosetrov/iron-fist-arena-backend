#!/usr/bin/env python3
"""The living tavern's pictures: the hall, its moving pieces, blinks, close-ups,
the rented rooms with their mannequins, the trophy wall.

    python3 scripts/tavern_assets.py <source dir>

The source dir holds the Higgsfield masters (job ids in docs/08_prompts/TAVERN_PROMPTS.md):
  pano_v3.png              the hall, 4672 x 3504, clean plates baked under the pieces
  piece_<n>.png            the pieces that move (RGBA, hall pixels)
  bl_<n>.png, parts_jobs.json   the blink inpaints and where they go
  clean<t>_full.png        each room without its mannequin, 1530 x 2720
  room<t>_<j>.png          the same room with the mannequin of set j in its corner
  corner.json              where each room's mannequin stands
  ref_<set>.png            each set on the mannequin, close (the talk's picture)
  m51.png, j4.png, plaques.json   the trophy board, empty and full, and the plaques

Writes Assets.xcassets/Tavern/tavern-* (@1x/@2x/@3x) and Views/Minigames/TavernArt.swift.
Never edit TavernArt.swift by hand.

    python3 scripts/tavern_assets.py --alive <source dir>

The living hall (2026-12-30) repaints parts of the finished hall: hall_v4.png (3840 x 2880, the
@3x itself) and drink_1..5.png. Writes the hall, the glow of its blue blood, the close-ups cut
from it and the drinks; the pieces, the blinks, the rooms and TavernArt.swift stay as they are.
Run it after the full run, which still paints the hall of 2026-12-27.
"""
import json, os, sys, shutil
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CAT = os.path.join(ROOT, 'Hexbound/Hexbound/Resources/Assets.xcassets/Tavern')
SWIFT = os.path.join(ROOT, 'Hexbound/Hexbound/Views/Minigames/TavernArt.swift')
ALIVE = sys.argv[1] == '--alive'
SRC = sys.argv[-1]
KEEP = {'tavern-npc-trickster.imageset', 'tavern-npc-fortuna.imageset'}  # the wagering games still use them
SETS = ['sand', 'city', 'rot', 'frost', 'eclipse']
HALL = (4672, 3504)
F_HALL = 3840 / HALL[0]           # @3x of the hall
F_ROOM = 1.0                      # @3x of a room (1530 x 2720)
F_BOARD = 1200 / 1752             # @3x of the trophy board


def src(name):
    return os.path.join(SRC, name)


def imageset(name, im, f3, jpg=False, quality=82):
    """Writes @3x at f3 of the master, @2x and @1x below it."""
    d = os.path.join(CAT, name + '.imageset')
    os.makedirs(d, exist_ok=True)
    ext = 'jpg' if jpg else 'png'
    images = []
    for scale, k in (('1x', f3 / 3), ('2x', f3 * 2 / 3), ('3x', f3)):
        w, h = max(1, round(im.width * k)), max(1, round(im.height * k))
        fn = f'{name}{"" if scale == "1x" else "@" + scale}.{ext}'
        out = im.resize((w, h), Image.LANCZOS)
        if jpg:
            out.convert('RGB').save(os.path.join(d, fn), quality=quality, progressive=True)
        else:
            out.save(os.path.join(d, fn))
        images.append({'filename': fn, 'idiom': 'universal', 'scale': scale})
    json.dump({'images': images, 'info': {'author': 'xcode', 'version': 1}}, open(os.path.join(d, 'Contents.json'), 'w'), indent=2)


def rect(x, y, w, h):
    return f'CGRect(x: {x}, y: {y}, width: {w}, height: {h})'


def things(pano, k, only=None):
    """Close-ups of the things, for their talk. `k`: the painting's pixels to one hall pixel."""
    crops = {'mug': (1230, 1200, 1680, 1540), 'ledger': (1370, 1950, 1740, 2200), 'basin': (2010, 1370, 2340, 1800),
             'barrels': (2310, 1490, 2950, 2040), 'vials': (2040, 1840, 2420, 2110), 'slab': (2020, 2360, 3660, 3220),
             'shards': (2330, 2330, 2930, 2660), 'gold': (2900, 2240, 3400, 2560),
             'box': (0, 2700, 300, 2960), 'helm': (590, 2220, 870, 2450), 'portrait': (560, 190, 990, 790),
             'tapestry': (40, 140, 400, 1050), 'handmap': (1420, 450, 1780, 930)}
    for n, b in crops.items():
        if only and n not in only:
            continue
        c = pano.crop([round(v * k) for v in b])
        f3 = min(720 / c.height, 1100 / c.width, 1.6)
        imageset(f'tavern-thing-{n}', c, f3, jpg=True, quality=86)


def alive():
    """The living hall: see the head of this file."""
    hall = Image.open(src('hall_v4.png')).convert('RGB')
    assert hall.size == (3840, 2880)
    imageset('tavern-hall', hall, 1, jpg=True, quality=80)
    # The blue blood alone, clear everywhere else: it glows over the dark, and greys when the hero is sober.
    c = np.asarray(hall.resize((1920, 1440), Image.LANCZOS), float) / 255
    x = np.clip((c[..., 2] - np.maximum(c[..., 0], c[..., 1] * 0.9) - 0.05) / 0.2, 0, 1)
    alpha = Image.fromarray((x * x * (3 - 2 * x) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.8))
    glow = hall.resize((1920, 1440), Image.LANCZOS).convert('RGBA')
    glow.putalpha(alpha)
    glow = Image.composite(glow, Image.new('RGBA', glow.size), alpha.point(lambda v: 255 if v > 3 else 0))
    imageset('tavern-glow', glow, 1)
    for i in range(1, 6):
        imageset(f'tavern-drink-{i}', Image.open(src(f'drink_{i}.png')).convert('RGBA'), 1)
    # Only what was repainted: the rest were cut from the larger master.
    things(hall, 3840 / HALL[0], ('barrels', 'slab', 'shards', 'box', 'helm', 'handmap'))
    for gone in ('tavern-thing-door', 'tavern-blink-mort'):
        shutil.rmtree(os.path.join(CAT, gone + '.imageset'), ignore_errors=True)


def main():
    for entry in os.listdir(CAT):
        if entry.endswith('.imageset') and entry not in KEEP:
            shutil.rmtree(os.path.join(CAT, entry))
    out = {}

    # The hall
    pano = Image.open(src('pano_v3.png')).convert('RGB')
    assert pano.size == HALL
    imageset('tavern-hall', pano, F_HALL, jpg=True, quality=80)

    # Pieces that move, turned about a pivot (hall pixels)
    pieces = {'groth': (1740, 1865, (1752, 1905)), 'osric': (3687, 1977, (4040, 2385))}
    out['pieces'] = {}
    for n, (x, y, pivot) in pieces.items():
        im = Image.open(src(f'piece_{n}.png')).convert('RGBA')
        imageset(f'tavern-piece-{n}', im, F_HALL)
        out['pieces'][n] = (x, y, im.width, im.height, pivot)

    # Blinks: the shut eyes, feathered, with the colour gain of the painting around them
    jobs = json.load(open(src('parts_jobs.json')))
    jobs['blink_thief'] = {'origin': [1037, 2103], 'size': 256, 'rects': [[1133, 2219, 1198, 2243]], 'grow': 9}
    out['blinks'] = {}
    for n in ['gretta', 'thorgul', 'osric', 'thief']:
        j = jobs['blink_' + n]
        ox, oy = j['origin']
        s = j['size']
        orig = pano.crop((ox, oy, ox + s, oy + s))
        gen = Image.open(src(f'bl_{n}.png')).convert('RGB').resize((s, s), Image.LANCZOS)
        m = Image.new('L', (s, s), 0)
        d = ImageDraw.Draw(m)
        for x0, y0, x1, y1 in j['rects']:
            g = j['grow']
            d.rectangle([x0 - ox - g, y0 - oy - g, x1 - ox + g, y1 - oy + g], fill=255)
        mm = np.asarray(m) > 127
        ring = (np.asarray(m.filter(ImageFilter.MaxFilter(15))) > 127) & ~mm
        go, oo = np.asarray(gen, float), np.asarray(orig, float)
        gain = (oo[ring].mean(0) + 1) / (go[ring].mean(0) + 1)
        gc = Image.fromarray(np.clip(go * gain, 0, 255).astype(np.uint8)).convert('RGBA')
        alpha = m.filter(ImageFilter.GaussianBlur(3))
        gc.putalpha(alpha)
        bb = alpha.getbbox()
        patch = gc.crop(bb)
        imageset(f'tavern-blink-{n}', patch, F_HALL)
        out['blinks'][n] = (ox + bb[0], oy + bb[1], patch.width, patch.height)

    things(pano, 1)

    # Rooms: the room itself, and the mannequin of each set in its corner as a patch
    corner = json.load(open(src('corner.json')))
    out['mannequin'] = {}
    out['patch'] = {}
    for t in (1, 2, 3, 4):
        room = Image.open(src(f'clean{t}_full.png')).convert('RGB')
        assert room.size == (1530, 2720)
        imageset(f'tavern-room-{t}', room, F_ROOM, jpg=True, quality=80)
        x0, y0, x1, y1 = corner[str(t)]['mann']
        px0, py0, px1, py1 = x0 - 44, y0 - 44, x1 + 44, y1 + 44
        out['mannequin'][t] = (x0, y0, x1 - x0, y1 - y0)
        out['patch'][t] = (px0, py0, px1 - px0, py1 - py0)
        for j, s in enumerate(SETS, 1):
            full = Image.open(src(f'room{t}_{j}.png')).convert('RGB')
            imageset(f'tavern-mannequin-{t}-{s}', full.crop((px0, py0, px1, py1)), F_ROOM, jpg=True, quality=86)
        bed = {1: (640, 1280, 1530, 2000), 2: (760, 1320, 1450, 1900), 3: (800, 1400, 1530, 1780), 4: (960, 1000, 1530, 1650)}[t]
        c = room.crop(bed)
        imageset(f'tavern-bed-{t}', c, min(600 / c.height, 1000 / c.width), jpg=True, quality=86)

    # Each set close, for the mannequin's talk
    for s in SETS:
        im = Image.open(src(f'ref_{s}.png')).convert('RGB')
        imageset(f'tavern-set-{s}', im, 708 / im.height, jpg=True, quality=86)

    # The trophy wall: the empty board, and a painted trophy over each keeper slain
    empty = Image.open(src('m51.png')).convert('RGB')
    full = Image.open(src('j4.png')).convert('RGB').resize(empty.size, Image.LANCZOS)
    imageset('tavern-trophy-board', empty, F_BOARD, jpg=True, quality=84)
    out['plaques'] = []
    for i, (x0, y0, x1, y1) in enumerate(json.load(open(src('plaques.json')))):
        X0, Y0, X1, Y1 = x0 - 40, y0 - 42, x1 + 40, y1 + 42
        patch = full.crop((X0, Y0, X1, Y1)).convert('RGBA')
        m = Image.new('L', patch.size, 0)
        ImageDraw.Draw(m).rectangle([14, 14, patch.width - 14, patch.height - 14], fill=255)
        patch.putalpha(m.filter(ImageFilter.GaussianBlur(7)))
        imageset(f'tavern-trophy-{i + 1}', patch, F_BOARD)
        out['plaques'].append((X0, Y0, X1 - X0, Y1 - Y0))

    # Where everything lies
    lines = [
        '// Generated by scripts/tavern_assets.py. Never edit by hand.',
        'import CoreGraphics',
        '',
        '/// Where the tavern\'s pictures lie: hall pixels (4672 x 3504), room pixels (1530 x 2720),',
        '/// board pixels (1752 x 2336).',
        'enum TavernArt {',
        f'    static let hallSize = CGSize(width: {HALL[0]}, height: {HALL[1]})',
        '    static let roomSize = CGSize(width: 1530, height: 2720)',
        f'    static let boardSize = CGSize(width: {empty.width}, height: {empty.height})',
        '',
        '    /// A piece of the painting that moves, and the point it turns about.',
        '    static let pieces: [String: (frame: CGRect, pivot: CGPoint)] = [',
    ]
    for n, (x, y, w, h, p) in out['pieces'].items():
        lines.append(f'        "{n}": ({rect(x, y, w, h)}, CGPoint(x: {p[0]}, y: {p[1]})),')
    lines += ['    ]', '', '    /// The shut eyes laid over a face for a blink.', '    static let blinks: [String: CGRect] = [']
    for n, r in out['blinks'].items():
        lines.append(f'        "{n}": {rect(*r)},')
    lines += ['    ]', '', '    /// Where the mannequin stands in each room (the tap), and the patch that paints it.',
              '    static let mannequin: [Int: CGRect] = [']
    for t, r in out['mannequin'].items():
        lines.append(f'        {t}: {rect(*r)},')
    lines += ['    ]', '    static let mannequinPatch: [Int: CGRect] = [']
    for t, r in out['patch'].items():
        lines.append(f'        {t}: {rect(*r)},')
    lines += ['    ]', '', '    /// The trophies over the empty board, keeper by keeper.', '    static let plaques: [CGRect] = [']
    for r in out['plaques']:
        lines.append(f'        {rect(*r)},')
    lines += ['    ]', '}', '']
    open(SWIFT, 'w').write('\n'.join(lines))
    print('ok')


if __name__ == '__main__':
    alive() if ALIVE else main()
