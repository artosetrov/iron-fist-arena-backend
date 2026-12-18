"""Item slot frames + their state pieces: restore the violet the magenta key eats, cut, measure.
Frames are aligned by their OPENING (the enclosed hole), not by their outline, because horns and wings spill out:
every frame is described by the square of its opening, and a slot draws all rarities with the opening in one place."""
import json, os, numpy as np, cv2
from PIL import Image
os.makedirs('out', exist_ok=True); os.makedirs('canvas/assets', exist_ok=True)
META = {}

def restore_violet(name, band=26, hole=200_000):
    """The key strips purple enamel. Background = empty areas that touch the sheet edge or are as big as an opening;
    everything else deeper than `band` px inside a piece gets its raw paint back, fully opaque."""
    raw = np.asarray(Image.open(f'gen/{name}.png').convert('RGB'))
    key = np.array(Image.open(f'work/{name}.png').convert('RGBA'))
    empty = (key[..., 3] < 16).astype(np.uint8)
    n, lab, stats, _ = cv2.connectedComponentsWithStats(empty, connectivity=4)
    edge = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    bg_ids = [i for i in range(1, n) if i in edge or stats[i, cv2.CC_STAT_AREA] > hole]
    bg = np.isin(lab, bg_ids)
    dist = cv2.distanceTransform((~bg).astype(np.uint8), cv2.DIST_L2, 5)
    inside = dist > band
    pure = (raw[..., 0] > 225) & (raw[..., 1] < 40) & (raw[..., 2] > 225)       # a real pocket of key colour stays empty
    inside &= ~pure
    key[inside, :3] = raw[inside]; key[inside, 3] = 255
    Image.fromarray(key, 'RGBA').save(f'work/{name}.png'); print(name, 'restored px', int(inside.sum()), 'bg areas', len(bg_ids))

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
def grid(mask, per_row):
    out = []
    for (y0, y1), n in zip(cuts(mask.any(1), len(per_row)), per_row):
        out.append([(x0, x1, y0, y1) for (x0, x1) in cuts(mask[y0:y1].any(0), n)])
    return out
def crop(rgba, mask, box, pad=6):
    x0, x1, y0, y1 = box; ys, xs = np.nonzero(mask[y0:y1, x0:x1])
    bx0, bx1, by0, by1 = x0 + xs.min() - pad, x0 + xs.max() + 1 + pad, y0 + ys.min() - pad, y0 + ys.max() + 1 + pad
    return rgba[by0:by1, bx0:bx1].copy(), (bx0, by0)
def put(name, arr, canvas_px, **meta):
    im = Image.fromarray(arr); im.save(f'out/{name}.png')
    s = canvas_px / max(im.size); im.resize((max(1, round(im.width * s)), max(1, round(im.height * s))), Image.LANCZOS).save(f'canvas/assets/{name}.webp', quality=92, method=6)
    META[name] = dict(w=im.width, h=im.height, **meta); return im.size

restore_violet('item-frames')
# ---- frames
rgba = np.array(Image.open('work/item-frames.png')); mask = rgba[..., 3] > 100
names = [['common', 'uncommon', 'rare'], ['epic', 'legendary', 'empty']]
for row, nrow in zip(grid(mask, [3, 3]), names):
    for box, nm in zip(row, nrow):
        arr, (ox, oy) = crop(rgba, mask, box)
        # the opening: the biggest enclosed empty area of this crop
        empty = (arr[..., 3] < 100).astype(np.uint8)
        n, lab, stats, _ = cv2.connectedComponentsWithStats(empty, connectivity=4)
        edge = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
        inner = max((i for i in range(1, n) if i not in edge), key=lambda i: stats[i, cv2.CC_STAT_AREA])
        x, y, w, h = stats[inner][:4]
        # the band's outline without horns/wings: the widest run of opaque pixels on the row/column through the opening's centre
        cy, cx = y + h // 2, x + w // 2
        rowm = np.nonzero(arr[cy, :, 3] > 100)[0]; colm = np.nonzero(arr[:, cx, 3] > 100)[0]
        body = (int(rowm.min()), int(rowm.max()) + 1, int(colm.min()), int(colm.max()) + 1)
        size = put(f'slot-{nm}', arr, 520, open=[int(x), int(y), int(w), int(h)], body=list(body))
        print(f'slot-{nm}', size, 'opening', (w, h), 'at', (x, y), 'body', (body[1] - body[0], body[3] - body[2]), 'band L/R/T/B', x - body[0], body[1] - (x + w), y - body[2], body[3] - (y + h))
# ---- tabs
rgba = np.array(Image.open('work/item-tabs.png')); mask = rgba[..., 3] > 100
tn = [['tag-worn', 'tab-level', 'tab-level-hot', 'tab-count'], ['tag-sale', 'shelf-price', 'slot-bed']]
px = {'slot-bed': 480, 'shelf-price': 520, 'tag-sale': 260}
for row, nrow in zip(grid(mask, [4, 3]), tn):
    for box, nm in zip(row, nrow):
        arr, _ = crop(rgba, mask, box); print(nm, put(nm, arr, px.get(nm, 200)), end='  ')
print()
# ---- marks
rgba = np.array(Image.open('work/item-marks.png')); mask = rgba[..., 3] > 100
mn = [['mark-better', 'mark-worse', 'mark-locked'], ['mark-broken', 'seal-claimed', 'corners-select']]
for row, nrow in zip(grid(mask, [3, 3]), mn):
    for box, nm in zip(row, nrow):
        arr, _ = crop(rgba, mask, box); print(nm, put(nm, arr, 520 if nm == 'corners-select' else 220), end='  ')
print(); json.dump(META, open('out/item_meta.json', 'w'), indent=1); print(len(META), 'pieces')
