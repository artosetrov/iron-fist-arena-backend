"""Cut every plate into the three parts a stretchable button needs: left cap, seamless centre tile, right cap.
Caps never scale horizontally; the centre is a tile cut from the quietest stretch of the plate and cross-faded so it repeats
without a seam. Caps carry a soft alpha fade on their inner edge and are drawn over the tiled centre, so there is no join."""
import json, numpy as np
from PIL import Image

G = json.load(open('work/geom.json'))
CAPS = {'A-slab': (560, 560), 'B-clasp': (620, 600), 'C-fang': (700, 700)}   # px in the 4096 sheet; picked on the ruler crops
FADE = 180            # px: cap's inner fade zone
TILE_W = 900          # px: tile period
OUT_H = 372           # px: every part is exported at this height (6x a 62-pt button)
FAMILY = ['gold', 'iron', 'ghost']

def edge_energy(rgb):
    g = rgb.mean(-1)
    gx = np.abs(np.diff(g, axis=1)); gy = np.abs(np.diff(g, axis=0))
    e = np.zeros(g.shape[1]); e[:-1] += gx.mean(0)
    return e

def drop_floating_bits(rgba, min_frac=0.02):
    """Remove small opaque islands that do not touch the main shape (the outline plate of A painted loose rivets)."""
    from collections import deque
    a = rgba[..., 3] > 40
    H, W = a.shape
    lab = np.zeros((H, W), np.int32); n = 0; sizes = {}
    small = a[::4, ::4]
    h, w = small.shape; l2 = np.zeros((h, w), np.int32)
    for y in range(h):
        for x in range(w):
            if small[y, x] and not l2[y, x]:
                n += 1; q = deque([(y, x)]); l2[y, x] = n; c = 0
                while q:
                    cy, cx = q.popleft(); c += 1
                    for dy, dx in ((1,0),(-1,0),(0,1),(0,-1)):
                        ny, nx = cy+dy, cx+dx
                        if 0 <= ny < h and 0 <= nx < w and small[ny, nx] and not l2[ny, nx]:
                            l2[ny, nx] = n; q.append((ny, nx))
                sizes[n] = c
    if not sizes: return rgba, 0
    big = max(sizes.values()); kill = [k for k, v in sizes.items() if v < big * min_frac]
    if not kill: return rgba, 0
    mask = np.isin(l2, kill)
    mask = np.kron(mask, np.ones((4, 4), bool))[:H, :W]
    # grow the mask a little so the antialiased rim of the island goes too
    m = mask.copy()
    for _ in range(6):
        m[1:] |= m[:-1]; m[:-1] |= m[1:]; m[:, 1:] |= m[:, :-1]; m[:, :-1] |= m[:, 1:]
    out = rgba.copy(); out[m, 3] = 0
    return out, len(kill)

meta = {}
for name, (cl, cr) in CAPS.items():
    sheet = np.asarray(Image.open(f'work/{name}.png').convert('RGBA')).astype(np.float32)
    # one common box for the three plates of a sheet, so the three families line up exactly
    boxes = [g['bbox'] for g in G[name]]
    W = max(b[2] - b[0] for b in boxes); H = max(b[3] - b[1] for b in boxes)
    for fam, b in zip(FAMILY, boxes):
        x0, y0 = b[0], b[1]
        plate = sheet[y0:y0 + H, x0:x0 + W].copy()
        if plate.shape[0] < H or plate.shape[1] < W:
            pad = np.zeros((H, W, 4), np.float32); pad[:plate.shape[0], :plate.shape[1]] = plate; plate = pad
        removed = 0
        if fam == 'ghost':
            plate, removed = drop_floating_bits(plate)
        # the quietest TILE_W+FADE stretch of the middle
        mid0, mid1 = cl + 40, W - cr - 40
        e = edge_energy(plate[..., :3] * (plate[..., 3:4] / 255.0))
        span = TILE_W + FADE
        cs = np.concatenate([[0], np.cumsum(e)])
        best = min(range(mid0, mid1 - span, 8), key=lambda x: cs[x + span] - cs[x])
        seg = plate[:, best:best + span].copy()
        # cross-fade the tail into the head -> period TILE_W
        t = np.linspace(0, 1, FADE, dtype=np.float32)[None, :, None]
        head = seg[:, :FADE]; tail_ = seg[:, TILE_W:TILE_W + FADE]
        tile = seg[:, :TILE_W].copy()
        tile[:, :FADE] = tail_ * (1 - t) + head * t
        # caps with an alpha ramp on the inner edge
        capL = plate[:, :cl + FADE].copy(); capL[:, cl:, 3] *= np.linspace(1, 0, FADE, dtype=np.float32)[None, :]
        capR = plate[:, W - cr - FADE:].copy(); capR[:, :FADE, 3] *= np.linspace(0, 1, FADE, dtype=np.float32)[None, :]
        s = OUT_H / H
        def save(arr, tag):
            im = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), 'RGBA')
            im = im.resize((max(1, round(arr.shape[1] * s)), OUT_H), Image.LANCZOS)
            im.save(f'out/{name[0]}-{fam}-{tag}.png'); return im.size
        sl, st, sr = save(capL, 'l'), save(tile, 'm'), save(capR, 'r')
        Image.fromarray(np.clip(plate, 0, 255).astype(np.uint8), 'RGBA').save(f'work/{name[0]}-{fam}-plate.png')
        meta[f'{name[0]}-{fam}'] = dict(H=H, W=W, capL=cl, capR=cr, fade=FADE, tile=TILE_W, tile_from=int(best),
                                         out_h=OUT_H, l=sl, m=st, r=sr, removed_islands=removed,
                                         # ratios the page needs (everything is in units of the button height)
                                         rl=(cl + FADE) / H, rl_solid=cl / H, rr=(cr + FADE) / H, rr_solid=cr / H, rt=TILE_W / H)
        print(name[0], fam, f'plate {W}x{H}', 'tile from', best, 'parts', sl, st, sr, 'islands removed', removed)
json.dump(meta, open('out/meta.json', 'w'), indent=1)
