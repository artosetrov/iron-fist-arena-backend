#!/usr/bin/env python3
"""Cuts the art of the quest book into the asset catalog.

    python3 scripts/quest_book_assets.py <folder with the raw paintings>

The folder holds what the generator gave (prompts and job ids:
docs/08_prompts/QUEST_BOOK_PROMPTS.md): cover.png and lying.png (the diary, magenta behind),
tall.png and flat.png (the things on the table, magenta behind, a sheet each), act0.png to
act5.png (title cards, 9:16) and shaft.png (the well at the end of act I).
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

RAW = Path(sys.argv[1])
FOLDER = Path(__file__).resolve().parent.parent / 'Hexbound/Hexbound/Resources/Assets.xcassets/QuestBook'


def save(name: str, picture: Image.Image, width: int) -> None:
    """The picture `width` points wide at @3x, @2x and @1x. Paintings are JPEG, cut-outs PNG."""
    out = FOLDER / f'{name}.imageset'
    out.mkdir(parents=True, exist_ok=True)
    kind = 'png' if picture.mode == 'RGBA' else 'jpg'
    images = []
    for scale in (1, 2, 3):
        w = width * scale
        small = picture.resize((w, round(picture.height * w / picture.width)), Image.LANCZOS)
        file = f"{name}{'' if scale == 1 else f'@{scale}x'}.{kind}"
        if kind == 'jpg':
            small.save(out / file, quality=80, optimize=True)
        else:
            small.quantize(256, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.FLOYDSTEINBERG).save(out / file)
        images.append({'filename': file, 'idiom': 'universal', 'scale': f'{scale}x'})
    (out / 'Contents.json').write_text(json.dumps({'images': images, 'info': {'author': 'xcode', 'version': 1}}, indent=2) + '\n')
    print(name, width, 'x', round(picture.height * width / picture.width))


def unkey(file: str) -> np.ndarray:
    """Takes the magenta out from behind. The cobalt blood stays: it is blue, not magenta."""
    a = np.asarray(Image.open(RAW / file).convert('RGB')).astype(int)
    red, green, blue = a[..., 0], a[..., 1], a[..., 2]
    excess = np.minimum(red, blue) - green
    back = (excess > 55) & (red > blue + 40) & (red > 120)
    labels, n = ndimage.label(back)
    back = np.isin(labels, 1 + np.flatnonzero(ndimage.sum(back, labels, range(1, n + 1)) > 180))
    back = ndimage.binary_dilation(back, iterations=2)
    spill = np.clip(excess, 0, None) * ndimage.binary_dilation(back, iterations=6) * (red > blue)
    a[..., 0] -= (spill * .8).astype(int)
    a[..., 2] -= (spill * .9).astype(int)
    alpha = ndimage.gaussian_filter((~back).astype(float), 1) * 255
    return np.dstack([np.clip(a, 0, 255), alpha]).astype('uint8')


def crop(a: np.ndarray) -> Image.Image:
    picture = Image.fromarray(a, 'RGBA')
    return picture.crop(picture.getbbox())


def things(file: str, names: list[str], rows: int, side: int) -> None:
    """One sheet of separate things, read left to right, row by row."""
    a = unkey(file)
    solid = a[..., 3] > 127
    labels, n = ndimage.label(ndimage.binary_dilation(solid, iterations=18))
    sizes = ndimage.sum(solid, labels, range(1, n + 1))
    boxes = [(box, k + 1) for k, box in enumerate(ndimage.find_objects(labels)) if sizes[k] > 8000]
    row = a.shape[0] / rows
    boxes.sort(key=lambda b: (int((b[0][0].start + b[0][0].stop) / 2 // row), b[0][1].start))
    assert len(boxes) == len(names), f'{file}: {len(boxes)} things, {len(names)} names'
    for (box, k), name in zip(boxes, names):
        one = a[box].copy()
        one[..., 3] = np.where(labels[box] == k, one[..., 3], 0)
        picture = crop(one)
        save(f'quest-thing-{name}', picture, round(side * min(1, picture.width / picture.height)))


def blood() -> Image.Image:
    """The blood that soaks up from the foot of a sheet."""
    rng = np.random.default_rng(5)
    w, h = 1020, 450

    def noise(sigma, strength):
        n = ndimage.gaussian_filter(rng.standard_normal((h + 160, w + 160)), sigma)[80:-80, 80:-80]
        return n / n.std() * strength

    line = ndimage.gaussian_filter1d(rng.standard_normal(w), 39)
    depth = np.linspace(0, 1, h)[:, None] - .5 - (line / line.std() * .13)[None] + noise(14, .07) + noise(4.5, .03)
    alpha = np.clip(depth * 9, 0, 1) * (.78 + np.clip(noise(30, .12), -.2, .2))
    rim = np.exp(-(depth / .035) ** 2) * .25
    a = np.zeros((h, w, 4))
    a[..., :3] = np.array([92, 12, 8]) * (1 - rim[..., None])
    a[..., 3] = np.clip(alpha + rim * (alpha > .05), 0, 1) * 255
    ys, xs = np.ogrid[:h, :w]
    for _ in range(38):
        x, y, r = rng.integers(30, w - 30), rng.integers(30, int(h * .55)), rng.uniform(2, 9)
        a[(xs - x) ** 2 + (ys - y) ** 2 < r * r] = [92, 12, 8, 200]
    return Image.fromarray(a.astype('uint8'), 'RGBA')


save('quest-book-cover', crop(unkey('cover.png')), 300)
save('quest-book-lying', crop(unkey('lying.png')), 180)
things('tall.png', ['blue', 'jar', 'red', 'ink', 'vials'], 1, 76)
things('flat.png', ['rune-blue', 'rune-red', 'rune-broken', 'rat', 'wax', 'tally', 'knife', 'teeth'], 2, 54)
save('quest-blood', blood(), 340)
for act in range(6):
    save(f'quest-act-{act}', Image.open(RAW / f'act{act}.png').convert('RGB'), 390)
save('quest-well', Image.open(RAW / 'shaft.png').convert('RGB'), 390)
(FOLDER / 'Contents.json').write_text('{\n  "info": {\n    "author": "xcode",\n    "version": 1\n  }\n}\n')
