"""Battle FX: cut each element sheet into its pieces. A piece is a cluster of blobs (a burst and the droplets flying
off it), and the big bursts reach down between the small bits, so rows cannot be cut with straight lines.
Element sheets: blobs closer than 2*MERGE px are one cluster; the two biggest clusters are the bursts, the seven
biggest clusters lying in the bottom band are the bits (left to right, the last one is the lasting mark); every other
cluster joins its nearest anchor; a piece's crop is erased of everything that belongs to another piece.
The shared sheet is a clean 3 x 4 grid and is cut along its empty rows and columns."""
import json, os, numpy as np, cv2
from PIL import Image
os.makedirs('out', exist_ok=True); os.makedirs('canvas/assets', exist_ok=True)
META = {}; MERGE = 14
def save(name, rgba, keep, canvas_px):
    ys, xs = np.nonzero(keep)
    x0, x1, y0, y1 = max(xs.min() - 6, 0), min(xs.max() + 7, keep.shape[1]), max(ys.min() - 6, 0), min(ys.max() + 7, keep.shape[0])
    crop = rgba[y0:y1, x0:x1].copy(); k = cv2.dilate(keep[y0:y1, x0:x1].astype(np.uint8), np.ones((9, 9), np.uint8)) > 0
    crop[..., 3] = np.where(k, crop[..., 3], 0)
    out = Image.fromarray(crop); out.save('out/%s.png' % name)
    s = canvas_px / max(out.size); out.resize((max(1, round(out.width * s)), max(1, round(out.height * s))), Image.LANCZOS).save('canvas/assets/%s.webp' % name, quality=90, method=6)
    META[name] = dict(w=out.width, h=out.height); return out.size
def element(key):
    rgba = np.array(Image.open('work/fx-%s.png' % key)); mask = (rgba[..., 3] > 100).astype(np.uint8); H, W = mask.shape
    merged = cv2.dilate(mask, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * MERGE + 1, 2 * MERGE + 1)))
    n, lab, stats, cent = cv2.connectedComponentsWithStats(merged, connectivity=8)
    area = np.bincount(lab[mask > 0], minlength=n)                      # real painted pixels per cluster
    ids = [i for i in range(1, n) if area[i] > 0]
    bursts = sorted(sorted(ids, key=lambda i: -area[i])[:2], key=lambda i: cent[i][0])
    low = [i for i in ids if i not in bursts and cent[i][1] > 0.70 * H]
    bits = sorted(sorted(low, key=lambda i: -area[i])[:7], key=lambda i: cent[i][0])
    anchors = bursts + bits
    def dist(i, a):
        x, y, w, h = stats[a][:4]; cx, cy = cent[i]
        dx = max(x - cx, 0, cx - (x + w)); dy = max(y - cy, 0, cy - (y + h)); return (dx * dx + dy * dy) ** 0.5
    owner = np.zeros(n, np.int32)
    for i in ids: owner[i] = i if i in anchors else min(anchors, key=lambda a: dist(i, a))
    own = owner[lab]
    names = ['fx-%s-burst' % key, 'fx-%s-great' % key] + ['fx-%s-bit-%d' % (key, j + 1) for j in range(6)] + ['fx-%s-mark' % key]
    sizes = [360, 440] + [96] * 6 + [200]
    got = [save(nm, rgba, (own == a) & (mask > 0), px) for nm, a, px in zip(names, anchors, sizes)]
    print(key, 'clusters', len(ids), 'anchors', len(anchors), 'burst', got[0], 'great', got[1], 'bits', [g[0] for g in got[2:8]], 'mark', got[8] if len(got) > 8 else None)
def runs(flags, lo, hi):
    out = []; i = lo
    while i <= hi:
        if not flags[i]:
            j = i
            while j <= hi and not flags[j]: j += 1
            out.append((j - i, i, j)); i = j
        else: i += 1
    return out
def cuts(flags, n):
    idx = np.nonzero(flags)[0]; lo, hi = idx[0], idx[-1]
    gaps = sorted(sorted(runs(flags, lo, hi), reverse=True)[:n - 1], key=lambda g: g[1])
    e = [lo] + [(g[1] + g[2]) // 2 for g in gaps] + [hi + 1]
    return [(e[i], e[i + 1]) for i in range(len(e) - 1)]
for k in ('blood', 'fire', 'ice', 'poison', 'bolt'): element(k)
rgba = np.array(Image.open('work/fx-shared.png')); mask = rgba[..., 3] > 100
names = [['crack-great', 'crack-small', 'sparks', 'ring'], ['dust-1', 'dust-2', 'dust-3', 'slash'], ['chip-1', 'chip-2', 'chip-3', 'chip-4']]
sizes = {'crack-great': 420, 'crack-small': 240, 'sparks': 320, 'ring': 320, 'slash': 300}
for (y0, y1), row in zip(cuts(mask.any(1), 3), names):
    for (x0, x1), nm in zip(cuts(mask[y0:y1].any(0), 4), row):
        keep = np.zeros_like(mask); keep[y0:y1, x0:x1] = mask[y0:y1, x0:x1]
        print('fx-' + nm, save('fx-' + nm, rgba, keep, sizes.get(nm, 140 if nm.startswith('dust') else 80)), end=' ')
json.dump(META, open('out/fx_meta.json', 'w'), indent=1); print(); print(len(META), 'pieces')
