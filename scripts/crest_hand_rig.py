#!/usr/bin/env python3
"""Cut the crest's bony hands into a rig so the fingers can move (2026-12-19).

`crest-claws` is two skeletal hands; the right one is the left one mirrored
(alpha IoU 0.98), so only the left hand is rigged and the view mirrors it.
Each finger is cut at its knuckle (the joint above the long hand bones), the
thumb at its last joint, and every piece keeps the full 300x399 canvas of the
left hand, so all layers line up and each pivot is a fixed UnitPoint (see
`CrestHands.pivots` in HexboundCrestHands.swift).

Usage: python3 scripts/crest_hand_rig.py
Reads  scripts/crest-rig/crest-claws@3x.png (the painted pair, 600x399 @3x;
       job id in docs/08_prompts/CREST_LAYERS_PROMPTS.md — kept here, out of
       the app bundle, because the cut lines below are in its pixels)
Writes Assets.xcassets/Crest/crest-hand-{base,pinky,ring,middle,index,thumb}.imageset
"""
import json
import os

import numpy as np
from PIL import Image
from scipy import ndimage

XC = os.path.join(os.path.dirname(__file__), '..', 'Hexbound', 'Hexbound', 'Resources', 'Assets.xcassets', 'Crest')

# Joint cut lines (two points, px in the 300x399 left-hand canvas), a seed
# inside the finger above the cut, and an x-range that keeps neighbours apart.
FINGERS = {
    'pinky': (((30, 154), (72, 163)), (40, 120), (15, 73)),
    'ring': (((70, 134), (108, 136)), (88, 100), (74, 125)),
    'middle': (((110, 123), (155, 123)), (132, 80), (108, 180)),
    'index': (((160, 133), (205, 128)), (180, 100), (155, 240)),
    'thumb': (((250, 151), (276, 160)), (266, 130), (240, 295)),
}
# The pinky's hooked tip touches the ring finger at x 73; that column goes to the ring.
SEPARATOR = (73, 60, 95)


def cut():
    src = Image.open(os.path.join(os.path.dirname(__file__), 'crest-rig', 'crest-claws@3x.png')).convert('RGBA')
    a = np.asarray(src)[:, :300].copy()
    alpha = a[..., 3] > 8
    h, w = alpha.shape
    yy, xx = np.mgrid[0:h, 0:w]

    def above(p1, p2):
        (x1, y1), (x2, y2) = p1, p2
        return ((x2 - x1) * (yy - y1) - (y2 - y1) * (xx - x1)) <= 0

    pieces = {}
    for name, (line, seed, (xa, xb)) in FINGERS.items():
        region = alpha & above(*line) & (xx >= xa) & (xx <= xb)
        lab, _ = ndimage.label(region)
        pieces[name] = lab == lab[seed[1], seed[0]]
    sx, sy0, sy1 = SEPARATOR
    pieces['ring'] |= alpha & (xx == sx) & (yy >= sy0) & (yy <= sy1) & ~pieces['pinky']

    taken = np.zeros_like(alpha)
    for m in pieces.values():
        assert not (taken & m).any()
        taken |= m
    layers = {'base': ~taken}
    layers.update(pieces)
    for name, m in layers.items():
        out = a.copy()
        out[~m] = 0
        write_imageset(Image.fromarray(out), f'crest-hand-{name}')


def write_imageset(img3, name):
    folder = os.path.join(XC, f'{name}.imageset')
    os.makedirs(folder, exist_ok=True)
    w, h = img3.size
    images = []
    for scale, suffix in ((3, '@3x'), (2, '@2x'), (1, '')):
        im = img3 if scale == 3 else img3.resize((round(w * scale / 3), round(h * scale / 3)), Image.LANCZOS)
        fn = f'{name}{suffix}.png'
        im.save(os.path.join(folder, fn))
        images.append({'filename': fn, 'idiom': 'universal', 'scale': f'{scale}x'})
    images.sort(key=lambda d: d['scale'])
    with open(os.path.join(folder, 'Contents.json'), 'w') as f:
        json.dump({'images': images, 'info': {'author': 'xcode', 'version': 1}}, f, indent=2)
        f.write('\n')


if __name__ == '__main__':
    cut()
