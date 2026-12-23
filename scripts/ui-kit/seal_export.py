"""Loading seal: export each part as a square sprite centred on its rotation centre (masters in out/, webp for the canvas)."""
import json, sys, numpy as np
from PIL import Image
import os
os.makedirs('canvas/assets', exist_ok=True); os.makedirs('out', exist_ok=True)   # webp copies for the design canvas, masters in out/
M = json.load(open('out/seal_raw.json')); im = Image.open('work/A-seal-parts.png')
OUT = {}
def cut(name, src=im, meta=None, pad=6):
    m = meta or M[name]; c = m.get('hole', m['outer']); cx, cy = c['cx'], c['cy']; x0, y0, x1, y1 = m['bbox']
    half = int(np.ceil(max(cx - x0, x1 - cx, cy - y0, y1 - cy))) + pad
    # sub-pixel centring: shift by the fractional part with an affine resample
    box = (cx - half, cy - half, cx + half, cy + half)
    sq = src.transform((2 * half, 2 * half), Image.EXTENT, box, Image.BICUBIC)
    sq.save('out/seal-%s.png' % name); OUT[name] = dict(side=2 * half, half=half)
    return sq
SIZES = {'frame': 560, 'gear': 520, 'runes': 300, 'core': 200}
for n in ('frame', 'gear', 'runes', 'core'):
    sq = cut(n); s = SIZES[n]; sq.resize((s, s), Image.LANCZOS).save('canvas/assets/seal-%s.webp' % n, quality=92, method=6)
    print(n, OUT[n], '->', s)
json.dump(OUT, open('out/seal_sprites.json', 'w'), indent=1)
