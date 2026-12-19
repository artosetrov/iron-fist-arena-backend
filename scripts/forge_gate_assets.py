"""Hero Forge name scroll + Gate of Hexbound seals (2026-12-19).
Masters: Higgsfield jobs bea9b2f3-4ed0-4efe-893b-580b6ee9cb64 (scroll) and 9b7b5a46-de27-4088-b666-79c34e38acce
(seals), prompts in scripts/ui-kit/prompts_forge.py. Usage: python3 scripts/forge_gate_assets.py <scroll.png> <seals.png>
Writes Assets.xcassets/Forge/forge-scroll and Gate/gate-seal-{open,locked,broken}."""
import sys, os, json
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(__file__))
from ingest_generated_sprite import key_out, unmix_key_haze, bleed, to_image

ROOT = os.path.join(os.path.dirname(__file__), '..', 'Hexbound', 'Hexbound', 'Resources', 'Assets.xcassets')
MAGENTA = (255, 0, 255)

def keyed(path):
    rgba = key_out(Image.open(path), MAGENTA)
    rgba = unmix_key_haze(rgba, MAGENTA)
    # enclosed pockets of key (the broken seal's crack) that the edge pass can't reach
    r, g, b = rgba[..., 0], rgba[..., 1], rgba[..., 2]
    pocket = (r > 0.55) & (b > 0.55) & (g < 0.35)
    rgba[pocket, 3] = 0
    return to_image(bleed(rgba))

def export(img, folder, name, height_pt):
    d = os.path.join(ROOT, folder, f'{name}.imageset'); os.makedirs(d, exist_ok=True)
    gdir = os.path.join(ROOT, folder, 'Contents.json')
    if not os.path.exists(gdir):
        json.dump({'info': {'author': 'xcode', 'version': 1}, 'properties': {'provides-namespace': False}}, open(gdir, 'w'), indent=2)
    imgs = []
    for sc in (1, 2, 3):
        h = round(height_pt * sc); w = round(img.width * h / img.height)
        fn = f'{name}@{sc}x.png' if sc > 1 else f'{name}.png'
        img.resize((w, h), Image.LANCZOS).save(os.path.join(d, fn))
        imgs.append({'filename': fn, 'idiom': 'universal', 'scale': f'{sc}x'})
    json.dump({'images': imgs, 'info': {'author': 'xcode', 'version': 1}}, open(os.path.join(d, 'Contents.json'), 'w'), indent=2)
    return img.width * height_pt / img.height

def crop(img):
    a = np.asarray(img)[:, :, 3]
    ys, xs = np.where(a > 24)
    return img.crop((xs.min(), ys.min(), xs.max() + 1, ys.max() + 1))

if __name__ == '__main__':
    scroll = crop(keyed(sys.argv[1]))
    w = export(scroll, 'Forge', 'forge-scroll', 72)
    print('forge-scroll 72 pt tall, natural width %.1f pt' % w)
    seals = keyed(sys.argv[2])
    a = np.asarray(seals)[:, :, 3] > 24
    cols = np.where(a.any(0))[0]
    # three discs side by side: split at the two widest empty column runs
    gaps = []; start = None
    for x in range(cols.min(), cols.max()):
        if not a[:, x].any():
            start = x if start is None else start
        elif start is not None:
            gaps.append((x - start, start, x)); start = None
    gaps = sorted(sorted(gaps, reverse=True)[:2], key=lambda g: g[1])
    bounds = [cols.min(), (gaps[0][1] + gaps[0][2]) // 2, (gaps[1][1] + gaps[1][2]) // 2, cols.max() + 1]
    for i, name in enumerate(['open', 'locked', 'broken']):
        piece = crop(seals.crop((bounds[i], 0, bounds[i + 1], seals.height)))
        side = max(piece.size); sq = Image.new('RGBA', (side, side)); sq.paste(piece, ((side - piece.width) // 2, (side - piece.height) // 2))
        export(sq, 'Gate', f'gate-seal-{name}', 96)
        print('gate-seal-' + name, piece.size)
