"""Battle-screen pieces: cut the keyed sheets into sprites (masters in out/, webp for the canvas) and measure them."""
import json, numpy as np
from PIL import Image
from scipy import ndimage
import os
os.makedirs('canvas/assets', exist_ok=True); os.makedirs('out', exist_ok=True)   # webp copies for the design canvas, masters in out/
META = {}
def comps(name, n, min_px=4000):
    im = Image.open('work/%s.png' % name); A = np.asarray(im); mask = A[..., 3] > 127
    lab, k = ndimage.label(mask); sizes = ndimage.sum(mask, lab, range(1, k + 1)); order = [i + 1 for i in np.argsort(sizes)[::-1] if sizes[i] > min_px][:n]
    objs = ndimage.find_objects(lab); out = []
    for i in order:
        sl = objs[i - 1]; out.append(dict(id=i, y0=sl[0].start, y1=sl[0].stop, x0=sl[1].start, x1=sl[1].stop, px=int(sizes[i - 1])))
    return im, A, lab, out
def rows(objs, H, nrows):
    """Sort blobs into rows (by centre y), each row left to right."""
    objs = sorted(objs, key=lambda o: (o['y0'] + o['y1']) / 2); per = len(objs) // nrows
    return [sorted(objs[r * per:(r + 1) * per], key=lambda o: o['x0']) for r in range(nrows)]
def save(name, im, lab, o, pad=8, canvas_h=None, holes_ok=True, also=None):
    """Crop one blob (only its own pixels), keep a pad; write master + canvas webp."""
    x0, y0, x1, y1 = o['x0'] - pad, o['y0'] - pad, o['x1'] + pad, o['y1'] + pad
    crop = np.asarray(im.crop((x0, y0, x1, y1))).copy(); own = lab[y0:y1, x0:x1] == o['id']
    own = ndimage.binary_dilation(own, iterations=3)       # keep the soft edge of the blob
    crop[..., 3] = np.where(own, crop[..., 3], 0)
    out = Image.fromarray(crop); out.save('out/%s.png' % name)
    if canvas_h:
        s = canvas_h / out.height; out.resize((max(1, round(out.width * s)), canvas_h), Image.LANCZOS).save('canvas/assets/%s.webp' % name, quality=92, method=6)
    META[name] = dict(w=out.width, h=out.height, pad=pad, box=[x0, y0, x1, y1])
    return out

# ---- plaques: 2 x 2 ----
im, A, lab, objs = comps('combat-plaques', 4); R = rows(objs, A.shape[0], 2)
for nm, o in zip(['hit', 'crit', 'pierce', 'miss'], R[0] + R[1]):
    out = save('plq-' + nm, im, lab, o, canvas_h=220 if nm != 'crit' else None)
    a = np.asarray(out)[..., 3] > 127; cols = a.sum(0); rws = a.sum(1)
    # body = where the opaque run is nearly as wide / tall as the widest (spikes are thin)
    bx = np.nonzero(cols > 0.50 * cols.max())[0]; by = np.nonzero(rws > 0.50 * rws.max())[0]
    META['plq-' + nm]['body'] = [int(bx[0]), int(by[0]), int(bx[-1]) + 1, int(by[-1]) + 1]
    print('plq-' + nm, out.size, 'body', META['plq-' + nm]['body'], 'body size', (bx[-1] + 1 - bx[0], by[-1] + 1 - by[0]))
# crit: same body height on the canvas as the others (300 px body -> scale by body)
c = Image.open('out/plq-crit.png'); b = META['plq-crit']['body']; hb = META['plq-hit']['body']; s = 220 / Image.open('out/plq-hit.png').height
c.resize((round(c.width * s), round(c.height * s)), Image.LANCZOS).save('canvas/assets/plq-crit.webp', quality=92, method=6)

# ---- shields: tall, wide, broken (4 shards) ----
im, A, lab, objs = comps('combat-shields', 6); objs = sorted(objs, key=lambda o: o['x0'])
tall, wide = objs[0], objs[1]; shards = sorted(objs[2:], key=lambda o: ((o['y0'] + o['y1']) / 2 > (min(q['y0'] for q in objs[2:]) + max(q['y1'] for q in objs[2:])) / 2, o['x0']))
save('shd-tall', im, lab, tall, canvas_h=300); save('shd-wide', im, lab, wide, canvas_h=230)
gx0 = min(o['x0'] for o in shards); gy0 = min(o['y0'] for o in shards); gx1 = max(o['x1'] for o in shards); gy1 = max(o['y1'] for o in shards)
META['shd-broken'] = dict(w=gx1 - gx0, h=gy1 - gy0, shards=[])
sc = 300 / (tall['y1'] - tall['y0'] + 16)
for i, o in enumerate(shards):
    out = save('shd-shard-%d' % (i + 1), im, lab, o, pad=8)
    out.resize((round(out.width * sc), round(out.height * sc)), Image.LANCZOS).save('canvas/assets/shd-shard-%d.webp' % (i + 1), quality=92, method=6)
    META['shd-broken']['shards'].append(dict(name='shd-shard-%d' % (i + 1), x=o['x0'] - 8 - gx0, y=o['y0'] - 8 - gy0, w=out.width, h=out.height))
print('tall', META['shd-tall'], 'wide', META['shd-wide'], 'broken', META['shd-broken']['w'], META['shd-broken']['h'], len(shards), 'shards')

# ---- bits: 4 x 2 ----
im, A, lab, objs = comps('combat-bits', 8); R = rows(objs, A.shape[0], 2)
for nm, o, ch in zip(['seal', 'pip-off', 'pip-on', 'chevron', 'burst-hit', 'burst-crit', 'cycle', 'tag'], R[0] + R[1], [140, 64, 64, 110, 240, 280, 140, 72]):
    out = save('cb-' + nm, im, lab, o, canvas_h=ch); print('cb-' + nm, out.size)
META['canvas_scale'] = dict(plq=220 / Image.open('out/plq-hit.png').height, shard=sc)
json.dump(META, open('out/combat_meta.json', 'w'), indent=1)
