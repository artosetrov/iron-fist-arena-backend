#!/usr/bin/env python3
"""Cuts the sheet of rune veins into masks: `rune-veins-<power>` in Assets.xcassets/RuneVeins.

    python3 scripts/rune_veins_assets.py <sheet.png>

White ink on black, nine squares, three a row; the ink becomes the alpha of a white
picture, code gives it its colour and light (`DiceRunePower.swift`). Prompt and job:
docs/08_prompts/RUNE_VEINS_PROMPTS.md.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

NAMES = ['ember', 'blood', 'venom', 'shadow', 'arcane', 'frost', 'stone', 'life', 'storm']
OUT = Path(__file__).resolve().parent.parent / 'Hexbound/Hexbound/Resources/Assets.xcassets/RuneVeins'
SIDE = 384  # the face texture of the 3D dice (`DiceFaceArt.pixels`)


def spans(line):
    """Runs of ink along one axis, small gaps closed: the three cells of the grid."""
    third = len(line) // 3
    return [(int(at[0]) + k * third, int(at[-1]) + k * third + 1)
            for k in range(3) for at in [np.nonzero(line[k * third:(k + 1) * third])[0]]]


def main():
    ink = np.asarray(Image.open(sys.argv[1]).convert('L')).astype(np.float32)
    on = ink > 90
    columns, rows = spans(on.any(0)), spans(on.any(1))
    # One size for all: the corner the stone sits in is the cell's lower right.
    side = max(b - a for a, b in columns + rows)
    OUT.mkdir(exist_ok=True)
    (OUT / 'Contents.json').write_text(json.dumps({'info': {'author': 'xcode', 'version': 1}}, indent=2) + '\n')
    for i, name in enumerate(NAMES):
        right, bottom = columns[i % 3][1], rows[i // 3][1]
        cell = ink[max(0, bottom - side):bottom, max(0, right - side):right]
        alpha = np.clip((cell - 40) / 180, 0, 1) * 255
        mask = Image.fromarray(alpha.astype(np.uint8)).resize((SIDE, SIDE), Image.LANCZOS)
        picture = Image.new('RGBA', (SIDE, SIDE), (255, 255, 255, 0))
        picture.putalpha(mask)
        folder = OUT / f'rune-veins-{name}.imageset'
        folder.mkdir(exist_ok=True)
        picture.save(folder / f'rune-veins-{name}.png')
        (folder / 'Contents.json').write_text(json.dumps({
            'images': [{'filename': f'rune-veins-{name}.png', 'idiom': 'universal'}],
            'info': {'author': 'xcode', 'version': 1}}, indent=2) + '\n')
    print(f'{len(NAMES)} masks, cell {side} px')


if __name__ == '__main__':
    main()
