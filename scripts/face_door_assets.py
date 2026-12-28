#!/usr/bin/env python3
"""Cuts the art of the quest "The door with a face" into the asset catalog.

    python3 scripts/face_door_assets.py <folder with the raw paintings>

The folder holds what the generator gave (prompts and job ids:
docs/08_prompts/FACE_DOOR_PROMPTS.md): door-full.png, al-empty.png and al-open.png
(the door without its jaw and without its slab, laid pixel on pixel over the first),
jaw-left.png and jaw-right.png (the halves cut
out of the first), rat.png (magenta behind), seal.png (green behind), well.png, den.png.
"""
import json
import sys
from pathlib import Path

import cv2
import numpy as np

RAW = Path(sys.argv[1])
CATALOG = Path(__file__).resolve().parent.parent / 'Hexbound/Hexbound/Resources/Assets.xcassets'


def save(folder: str, name: str, picture, height: int, kind: str) -> None:
    """The picture at @3x `height` pixels tall, and its @2x and @1x."""
    out = CATALOG / folder / f'{name}.imageset'
    out.mkdir(parents=True, exist_ok=True)
    images = []
    for scale in (1, 2, 3):
        h = round(height * scale / 3)
        w = round(picture.shape[1] * h / picture.shape[0])
        small = cv2.resize(picture, (w, h), interpolation=cv2.INTER_AREA)
        file = f"{name}{'' if scale == 1 else f'@{scale}x'}.{kind}"
        cv2.imwrite(str(out / file), small, [cv2.IMWRITE_JPEG_QUALITY, 84] if kind == 'jpg' else [cv2.IMWRITE_PNG_COMPRESSION, 9])
        images.append({'filename': file, 'idiom': 'universal', 'scale': f'{scale}x'})
    (out / 'Contents.json').write_text(json.dumps({'images': images, 'info': {'author': 'xcode', 'version': 1}}, indent=2) + '\n')
    print(name, picture.shape[1], 'x', picture.shape[0])


def cut(file: str, key: str):
    """Takes the flat colour out from behind a figure, crops it, clears its rim of the colour."""
    im = cv2.imread(str(RAW / file)).astype(np.float32)
    b, g, r = cv2.split(im)
    excess = g - np.maximum(r, b) if key == 'green' else np.minimum(r, b) - g
    alpha = 1 - np.clip((excess - 24) / 110, 0, 1)
    spill = np.clip(excess, 0, None)
    if key == 'green':
        g = g - spill
    else:
        r, b = r - spill, b - spill
    solid = (alpha > .5).astype(np.uint8)
    # One figure: whatever specks are not joined to it go.
    count, labels, stats, _ = cv2.connectedComponentsWithStats(solid)
    big = 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))
    near = cv2.dilate((labels == big).astype(np.uint8), np.ones((7, 7), np.uint8))
    alpha = alpha * near
    ys, xs = np.where(alpha > .04)
    # Premultiplied while it is resized: no pale rim.
    out = cv2.merge([b, g, r, alpha * 255])[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    return np.clip(out, 0, 255).astype(np.uint8)


for name, file in (('door-face-shut', 'al-empty.png'), ('door-face-open', 'al-open.png')):
    save('FaceDoor', name, cv2.imread(str(RAW / file)), 2036, 'jpg')
save('FaceDoor', 'quest-seal', cut('seal.png', 'green'), 600, 'png')
save('FaceDoor', 'cellar-well', cv2.imread(str(RAW / 'well.png')), 2720, 'jpg')
save('FaceDoor', 'knot-nest', cv2.imread(str(RAW / 'den.png')), 2720, 'jpg')
save('Bosses', 'boss-the-knot-full', cut('rat.png', 'magenta'), 1100, 'png')
for side in ('left', 'right'):
    save('FaceDoor', f'jaw-{side}', cv2.imread(str(RAW / f'jaw-{side}.png'), cv2.IMREAD_UNCHANGED), 430, 'png')
