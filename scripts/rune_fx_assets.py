#!/usr/bin/env python3
"""Cuts the sheets of rune effects: what breaks out of a rune when it strikes or protects
(`Assets.xcassets/RuneFX/rune-fx-<slug>`), and the bursts of the four powers a blow did not
have (`Assets.xcassets/FX/fx-<shadow|arcane|stone|life>-…`, the same pieces as fire and ice).

    python3 scripts/rune_fx_assets.py <folder> [slug or element …]

The folder holds the sheets named as below. A cell of a rune sheet holds one effect and nothing
crosses its edge; an element sheet has two bursts above, six shards and the mark in a row under
them. Prompts and jobs: docs/08_prompts/RUNE_FX_PROMPTS.md. Needs numpy, scipy, Pillow, imagequant.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

import fx_assets
from ingest_generated_sprite import XCASSETS, bleed, key_out, to_image, unmix_key_haze

GREEN, MAGENTA = '00FF00', 'FF00FF'
# sheet: key, columns, slugs in reading order ('-' = drawn again on a later sheet)
RUNES = {
    'warrior': (MAGENTA, 3, 'wrath blade - endurance frenzy bulwark headsman beast oath'),
    'rogue': (MAGENTA, 3, 'dagger bloodletting evasion smoke shadowstrike riposte venom vanish reaper'),
    'mage': (GREEN, 3, '- mana - mirror flame - frost meteor time'),
    'tank': (MAGENTA, 3, 'ram stone - fortify challenge wall unbreakable bastion earthshatter'),
    'mage-2': (GREEN, 3, 'spark barrier -'),
    'flow': (GREEN, 1, 'flow'),
    'mail': (GREEN, 1, 'mail'),
    'thorns': (MAGENTA, 1, 'thorns'),
}
ELEMENTS = {'fx-shadow': GREEN, 'fx-arcane': GREEN, 'fx-stone': MAGENTA, 'fx-life': MAGENTA}
# Pale lilac on magenta: the haze step would take it for grey mist and thin it out.
LILAC = {'evasion', 'smoke', 'vanish', 'shadowstrike', 'dagger'}
# The longer side, points: the most the duel draws it (1.5 of a portrait 141 pt wide, less a little).
SIDE = 190
OUT = Path(XCASSETS) / 'RuneFX'


def runes(sheet, key, columns, slugs, only):
    picture = Image.open(sheet).convert('RGB')
    ground = tuple(int(key[i:i + 2], 16) for i in (0, 2, 4))
    slugs = slugs.split()
    wide, high = picture.width // columns, picture.height // -(-len(slugs) // columns)
    for i, slug in enumerate(slugs):
        if slug == '-' or (only and slug not in only):
            continue
        x, y = i % columns * wide, i // columns * high
        rgba = key_out(picture.crop((x, y, x + wide, y + high)), ground)
        if slug not in LILAC:
            rgba = unmix_key_haze(rgba, ground)
        write(OUT, f'rune-fx-{slug}', bleed(rgba), SIDE, ground)


def write(folder, name, rgba, points, ground):
    """Crops to what is painted and exports it `points` long."""
    ys, xs = np.where(rgba[..., 3] > 0.02)
    crop = rgba[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    lit, dim = [c for c in range(3) if ground[c]], [c for c in range(3) if not ground[c]]
    left = (crop[..., 3] > 0.5) & (crop[..., lit].min(-1) > 0.55) & (crop[..., dim].max(-1) < 0.35)
    image = to_image(crop)
    scale = points * 3 / max(image.size)
    fx_assets.write_set(folder, name, image.resize([max(1, round(side * scale)) for side in image.size], Image.LANCZOS))
    print(name, [round(side * scale / 3) for side in image.size], f'key left: {left.mean():.2%}' if left.any() else '')


def element(sheet, name, key):
    """Two bursts (the biggest clusters), six shards and the mark (the bottom row); every
    loose fleck goes with its nearest piece."""
    ground = tuple(int(key[i:i + 2], 16) for i in (0, 2, 4))
    rgba = bleed(unmix_key_haze(key_out(Image.open(sheet).convert('RGB'), ground), ground))
    solid = rgba[..., 3] > 0.4
    labels, count = ndimage.label(ndimage.binary_dilation(solid, iterations=14))
    ids = np.arange(1, count + 1)
    area = ndimage.sum(solid, labels, ids)
    centre = np.array(ndimage.center_of_mass(solid, labels, ids))
    order = [i for i in np.argsort(area)[::-1] if area[i] > 0]
    bursts = sorted(order[:2], key=lambda i: centre[i][1])
    row = sorted([i for i in order[2:] if centre[i][0] > 0.7 * solid.shape[0]][:7], key=lambda i: centre[i][1])
    boxes = ndimage.find_objects(labels)

    def away(i, piece):
        y, x = boxes[piece]
        return np.hypot(max(x.start - centre[i][1], 0, centre[i][1] - x.stop), max(y.start - centre[i][0], 0, centre[i][0] - y.stop))

    owner = np.zeros(count + 1, int)
    for i in order:
        owner[i + 1] = 1 + min(bursts + row, key=lambda piece: (piece != i, away(i, piece)))
    owned = owner[labels]
    names = [f'{name}-burst', f'{name}-great', *(f'{name}-bit-{i}' for i in range(1, 7)), f'{name}-mark']
    for piece, asset in zip(bursts + row, names):
        mine = rgba.copy()
        mine[..., 3] = np.where(owned == piece + 1, mine[..., 3], 0)
        write(fx_assets.OUT, asset, mine, fx_assets.element(name.removeprefix('fx-'))[asset], ground)


def main():
    folder, only = Path(sys.argv[1]), set(sys.argv[2:])
    OUT.mkdir(exist_ok=True)
    (OUT / 'Contents.json').write_text('{\n  "info": {\n    "author": "xcode",\n    "version": 1\n  }\n}\n')
    for sheet, (key, columns, slugs) in RUNES.items():
        if (folder / f'{sheet}.png').exists():
            runes(folder / f'{sheet}.png', key, columns, slugs, only)
    for name, key in ELEMENTS.items():
        if (folder / f'{name}.png').exists() and (not only or name in only):
            element(folder / f'{name}.png', name, key)


if __name__ == '__main__':
    main()
