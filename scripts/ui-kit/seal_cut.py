"""Loading seal: cut the five keyed parts into square sprites centred on their own rotation centre, and measure them.
Centres come from the round holes / round outlines (pixel moments), so a part does not wobble when it spins."""
import json, numpy as np
from PIL import Image
from scipy import ndimage
im = Image.open('work/A-seal-parts.png'); A = np.asarray(im).copy(); H, W = A.shape[:2]
mask = A[..., 3] > 127
lab, n = ndimage.label(mask)
sizes = ndimage.sum(mask, lab, range(1, n + 1)); order = np.argsort(sizes)[::-1][:5] + 1
objs = ndimage.find_objects(lab)
parts = []
for i in order:
    sl = objs[i - 1]; parts.append((i, sl[0].start, sl[0].stop, sl[1].start, sl[1].stop))
top = sorted([p for p in parts if (p[1] + p[2]) / 2 < H / 2], key=lambda p: p[3]); bot = sorted([p for p in parts if (p[1] + p[2]) / 2 >= H / 2], key=lambda p: p[3])
names = ['frame', 'runes', 'gear', 'star', 'core']; M = {}
def moments(m, y0, x0):
    ys, xs = np.nonzero(m); cy, cx = ys.mean() + y0, xs.mean() + x0
    return cx, cy, np.sqrt(m.sum() / np.pi), np.sqrt(xs.var() / ys.var())
for name, (i, y0, y1, x0, x1) in zip(names, top + bot):
    m = lab[y0:y1, x0:x1] == i; filled = ndimage.binary_fill_holes(m); hole = filled & ~m
    ocx, ocy, orad, oasp = moments(filled, y0, x0); d = dict(bbox=[x0, y0, x1, y1], outer=dict(cx=ocx, cy=ocy, r=orad, aspect=oasp))
    if hole.sum() > 2000:
        hl, hn = ndimage.label(hole); hs = ndimage.sum(hole, hl, range(1, hn + 1)); big = hl == (np.argmax(hs) + 1)
        hcx, hcy, hr, hasp = moments(big, y0, x0); d['hole'] = dict(cx=hcx, cy=hcy, r=hr, aspect=hasp)
    M[name] = d
    print(name, 'bbox', (x0, y0, x1, y1), 'size', (x1 - x0, y1 - y0), 'outer c=(%.1f, %.1f) r=%.1f asp=%.4f' % (ocx, ocy, orad, oasp),
          ('hole c=(%.1f, %.1f) r=%.1f asp=%.4f  d=(%.1f, %.1f)' % (d['hole']['cx'], d['hole']['cy'], d['hole']['r'], d['hole']['aspect'], d['hole']['cx'] - ocx, d['hole']['cy'] - ocy)) if 'hole' in d else '')
json.dump(M, open('out/seal_raw.json', 'w'), indent=1)
