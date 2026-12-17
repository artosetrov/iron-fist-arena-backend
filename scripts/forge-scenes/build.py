#!/usr/bin/env python3
"""Hero Forge art → xcassets (2026-12-17).

Usage: python3 scripts/forge-scenes/build.py <dir with the approved generations>

Expects in <dir>:
  scene-{human,orc,skeleton,demon,dogfolk}.png  (Higgsfield gpt_image_2_6, 9:16, 1520x2688)
  forge-card.png                                  (the Forge a New Hero card art, 2:3)
  chron-{check,yes,no}.png                        (Chronicler poses on a flat magenta key)

Writes:
  Assets.xcassets/ForgeScenes/forge-scene-<origin>.imageset   jpg 1x/2x/3x (3x = native)
  Assets.xcassets/ForgeScenes/forge-card-anvil.imageset       jpg, 3x = 600 pt-px wide
  Assets.xcassets/NPC/npc-chronicler-<pose>.imageset          png, keyed, 3x = 540 px tall
Job ids and prompts: project doc claude/HERO_FORGE_PROTOTYPE_2026-12-17.md.
"""
import json, os, sys
import numpy as np
from PIL import Image

SRC = sys.argv[1]
ROOT = os.path.join(os.path.dirname(__file__), '..', '..', 'Hexbound', 'Hexbound', 'Resources', 'Assets.xcassets')
FOLDER = {"info": {"author": "xcode", "version": 1}, "properties": {"provides-namespace": False}}


def imageset(path, name, ext, images):
    os.makedirs(path, exist_ok=True)
    entries = []
    for scale, im in images:
        fn = f"{name}{'' if scale == 1 else f'@{scale}x'}.{ext}"
        if ext == 'jpg':
            im.convert('RGB').save(os.path.join(path, fn), quality=82, optimize=True, progressive=True)
        else:
            im.save(os.path.join(path, fn), optimize=True)
        entries.append({"filename": fn, "idiom": "universal", "scale": f"{scale}x"})
    with open(os.path.join(path, 'Contents.json'), 'w') as f:
        json.dump({"images": entries, "info": {"author": "xcode", "version": 1}}, f, indent=2)


def scales(im, w3):
    w3 = min(w3, im.width)
    h3 = round(im.height * w3 / im.width)
    big = im.resize((w3, h3), Image.LANCZOS) if w3 != im.width else im
    return [(1, im.resize((round(w3 / 3), round(h3 / 3)), Image.LANCZOS)),
            (2, im.resize((round(w3 * 2 / 3), round(h3 * 2 / 3)), Image.LANCZOS)),
            (3, big)]


def key_magenta(im):
    a = np.asarray(im.convert('RGB')).astype(np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    m = np.minimum(r, b) - g
    alpha = np.clip(1 - (m - 45) / 70, 0, 1)
    spill = np.clip(m - 25, 0, None)
    r2 = r - spill * (1 - alpha * 0.6)
    b2 = b - spill * (1 - alpha * 0.6)
    out = np.dstack([np.clip(r2, 0, 255), g, np.clip(b2, 0, 255), alpha * 255]).astype(np.uint8)
    keyed = Image.fromarray(out, 'RGBA')
    return keyed.crop(keyed.getbbox())


scenes = os.path.join(ROOT, 'ForgeScenes')
os.makedirs(scenes, exist_ok=True)
with open(os.path.join(scenes, 'Contents.json'), 'w') as f:
    json.dump(FOLDER, f, indent=2)
for origin in ['human', 'orc', 'skeleton', 'demon', 'dogfolk']:
    im = Image.open(os.path.join(SRC, f'scene-{origin}.png')).convert('RGB')
    imageset(os.path.join(scenes, f'forge-scene-{origin}.imageset'), f'forge-scene-{origin}', 'jpg', scales(im, im.width))
card = Image.open(os.path.join(SRC, 'forge-card.png')).convert('RGB')
imageset(os.path.join(scenes, 'forge-card-anvil.imageset'), 'forge-card-anvil', 'jpg', scales(card, 600))
for pose in ['check', 'yes', 'no']:
    im = key_magenta(Image.open(os.path.join(SRC, f'chron-{pose}.png')))
    w3 = round(im.width * 540 / im.height)
    imageset(os.path.join(ROOT, 'NPC', f'npc-chronicler-{pose}.imageset'), f'npc-chronicler-{pose}', 'png', scales(im, w3))
print('ok')
