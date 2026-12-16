#!/usr/bin/env python3
"""Builds the dice-table tabletops (the table around the mat) into xcassets.

Input: the approved 1520×2688 generations (Higgsfield gpt_image_2_6, prompts and
job ids in docs/06_game_systems/DICE_3D_THROW.md §9), one per scenery key.
Output: Hexbound/Hexbound/Resources/Assets.xcassets/DiceTabletops/dice-tabletop-<key>.imageset
(@1x 507, @2x 1013, @3x 1520 px wide JPEG).

Baked in, because the ground is an unlit plane in DiceTableScene:
  * the mat's soft contact shadow (the mat sits at the centre of the plane);
  * edge fades into bgAbyss on all four sides, so the plane's border never shows.
The plane is GROUND_W × GROUND_W/aspect table units, centred under the mat —
keep GROUND_W in step with DiceTableScene.groundWidth.

    python3 scripts/dice-tabletops/build.py <dir with tavern.png arena.png dungeon.png lair.png>
"""
import json, os, sys
from PIL import Image, ImageDraw, ImageFilter

KEYS = ['tavern', 'arena', 'dungeon', 'lair']
GROUND_W = 7.4                         # table units across the plane
MAT_HALF = (2.05 + .025, 3.05 + .025)  # felt + the slab's lip
ABYSS = (8, 8, 12)                     # DarkFantasyTheme.bgAbyss
OUT = os.path.join(os.path.dirname(__file__), '../../Hexbound/Hexbound/Resources/Assets.xcassets/DiceTabletops')


def bake(src):
    im = Image.open(src).convert('RGB').resize((1520, 2688), Image.LANCZOS)
    W, H = im.size
    ppu = W / GROUND_W
    # contact shadow under the mat
    sh = Image.new('L', (W, H), 0)
    d = ImageDraw.Draw(sh)
    hx, hz = (MAT_HALF[0] + .05) * ppu, (MAT_HALF[1] + .05) * ppu
    d.rounded_rectangle([W / 2 - hx, H / 2 - hz, W / 2 + hx, H / 2 + hz], radius=int(.08 * ppu), fill=190)
    sh = sh.filter(ImageFilter.GaussianBlur(.2 * ppu))
    im = Image.composite(Image.new('RGB', (W, H), (0, 0, 0)), im, sh)
    # fades into the abyss: both ends (symmetric — the plane's UV orientation doesn't matter), both sides
    fade = Image.new('L', (W, H), 0)
    px = fade.load()
    end = H * .34

    def ramp(t):  # t: 0 at the edge → 1 inside
        if t >= 1: return 0
        return 1 - t / .45 * .25 if t < .45 else .75 * (1 - (t - .45) / .55)
    rows = [ramp(min(y, H - 1 - y) / end) for y in range(H)]
    cols = [max(0., .9 * (1 - min(x, W - 1 - x) / (W * .14))) for x in range(W)]
    for y in range(H):
        ry = rows[y]
        for x in range(W):
            a = 1 - (1 - ry) * (1 - cols[x])
            px[x, y] = int(a * 255)
    return Image.composite(Image.new('RGB', (W, H), ABYSS), im, fade)


def main(srcdir):
    for key in KEYS:
        img = bake(os.path.join(srcdir, f'{key}.png'))
        name = f'dice-tabletop-{key}'
        d = os.path.join(OUT, f'{name}.imageset')
        os.makedirs(d, exist_ok=True)
        images = []
        for scale, w in ((1, 507), (2, 1013), (3, 1520)):
            fn = f'{name}.jpg' if scale == 1 else f'{name}@{scale}x.jpg'
            img.resize((w, round(w * img.height / img.width)), Image.LANCZOS).save(os.path.join(d, fn), quality=84, optimize=True, progressive=True)
            images.append({'filename': fn, 'idiom': 'universal', 'scale': f'{scale}x'})
        json.dump({'images': images, 'info': {'author': 'xcode', 'version': 1}}, open(os.path.join(d, 'Contents.json'), 'w'), indent=2)
        print('wrote', name)
    os.makedirs(OUT, exist_ok=True)
    json.dump({'info': {'author': 'xcode', 'version': 1}, 'properties': {'provides-namespace': False}},
              open(os.path.join(OUT, 'Contents.json'), 'w'), indent=2)


if __name__ == '__main__':
    main(sys.argv[1])
