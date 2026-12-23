"""Direction A: cut the state / family / bar / control / icon sheets into the same kinds of parts as the base buttons."""
import json, numpy as np
from PIL import Image
from scipy import ndimage as ndi
from analyze import rows
OUT_H = 372
A = 'canvas/assets/'
def load(name): return np.asarray(Image.open(f'work/{name}.png').convert('RGBA')).astype(np.float32)
def boxes_rows(arr, min_h=40):
    a = arr[..., 3]; out = []
    for y0, y1 in rows(a, min_h):
        cols = np.where((a[y0:y1] > 24).sum(0) > 0)[0]; out.append([int(cols[0]), y0, int(cols[-1]) + 1, y1])
    return out
def boxes_cols(arr, y0, y1, min_w=40):
    a = arr[y0:y1, :, 3]; c = (a > 24).sum(0) > 0; out = []; s = None
    for x, v in enumerate(c):
        if v and s is None: s = x
        if not v and s is not None:
            if x - s >= min_w: out.append((s, x))
            s = None
    if s is not None: out.append((s, len(c)))
    res = []
    for x0, x1 in out:
        r = np.where((arr[y0:y1, x0:x1, 3] > 24).sum(1) > 0)[0]; res.append([x0, y0 + int(r[0]), x1, y0 + int(r[-1]) + 1])
    return res
def quiet(P, lo, hi, span):
    g = (P[..., :3] * (P[..., 3:4] / 255.0)).mean(-1); e = np.abs(np.diff(g, axis=1)).mean(0); cs = np.concatenate([[0], np.cumsum(e)])
    return min(range(lo, max(lo + 1, hi - span), 8), key=lambda x: cs[x + span - 1] - cs[x])
def periodic(seg, T, F):
    t = np.linspace(0, 1, F, dtype=np.float32)[None, :, None]; out = seg[:, :T].copy(); out[:, :F] = seg[:, T:T + F] * (1 - t) + seg[:, :F] * t; return out
def drop_islands(P, min_frac=0.02):
    lab, n = ndi.label(P[..., 3] > 40)
    if n < 2: return P, 0
    sizes = ndi.sum(P[..., 3] > 40, lab, range(1, n + 1)); big = sizes.max(); kill = [i + 1 for i, s in enumerate(sizes) if s < big * min_frac]
    if not kill: return P, 0
    m = ndi.binary_dilation(np.isin(lab, kill), iterations=6); out = P.copy(); out[m, 3] = 0; return out, len(kill)
def smoke(P, FILL=(11, 11, 17), FA=0.62):
    H, W = P.shape[:2]; empty = P[..., 3] < 24; lab, n = ndi.label(empty)
    border = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    sizes = ndi.sum(empty, lab, range(1, n + 1)); inner = np.zeros_like(empty)
    for i, s in enumerate(sizes, 1):
        if i not in border and s > 0.02 * H * W: inner |= lab == i
    grown = ndi.binary_dilation(inner, iterations=10) & ((P[..., 3] > 0) | inner)
    fa = grown.astype(np.float32) * FA; a = P[..., 3] / 255.0; oa = a + fa * (1 - a); out = np.zeros_like(P)
    for c in range(3): out[..., c] = (P[..., c] * a + FILL[c] * fa * (1 - a)) / np.maximum(oa, 1e-6)
    out[..., 3] = oa * 255; return out
def save(arr, name, h=OUT_H):
    im = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), 'RGBA'); im = im.resize((max(1, round(arr.shape[1] * h / arr.shape[0])), h), Image.LANCZOS)
    im.save(A + name + '.webp', quality=92, method=6); im.save('out/' + name + '.png'); return im.size
META = {}
def three_part(P, name, cap_r=560 / 822, fade_r=180 / 822, tile_r=900 / 822, h=OUT_H):
    H, W = P.shape[:2]; cl = cr = round(cap_r * H); F = round(fade_r * H); T = round(tile_r * H)
    best = quiet(P, cl + 40, W - cr - 40, T + F); tile = periodic(P[:, best:best + T + F], T, F)
    capL = P[:, :cl + F].copy(); capL[:, cl:, 3] *= np.linspace(1, 0, F, dtype=np.float32)[None, :]
    capR = P[:, W - cr - F:].copy(); capR[:, :F, 3] *= np.linspace(0, 1, F, dtype=np.float32)[None, :]
    s = [save(capL, name + '-l', h), save(tile, name + '-m', h), save(capR, name + '-r', h)]
    META[name] = dict(W=W, H=H, rl=(cl + F) / H, rl_solid=cl / H, rr=(cr + F) / H, rr_solid=cr / H, rt=T / H, sizes=s)
def plates(sheet, names, ghost_idx=None):
    arr = load(sheet); bx = boxes_rows(arr)
    assert len(bx) == 3, (sheet, bx)
    W = max(b[2] - b[0] for b in bx); H = max(b[3] - b[1] for b in bx)
    for i, (b, nm) in enumerate(zip(bx, names)):
        P = np.zeros((H, W, 4), np.float32); src = arr[b[1]:b[1] + H, b[0]:b[0] + W]; P[:src.shape[0], :src.shape[1]] = src
        if i == ghost_idx:
            P, k = drop_islands(P); P = smoke(P); print('  ghost: islands removed', k)
        three_part(P, nm)
        print(sheet, nm, f'{b[2]-b[0]}x{b[3]-b[1]}', META[nm]['sizes'])
plates('A-pressed', ['btn-A-gold-pressed', 'btn-A-iron-pressed', 'btn-A-smoke-pressed'], ghost_idx=2)
plates('A-disabled', ['btn-A-gold-disabled', 'btn-A-iron-disabled', 'btn-A-smoke-disabled'], ghost_idx=2)
plates('A-families', ['btn-A-crimson', 'btn-A-cobalt', 'btn-A-amethyst'])
# bars
arr = load('A-bars'); bx = boxes_rows(arr, 30); print('bars boxes', [(b, b[2] - b[0], b[3] - b[1]) for b in bx])
fb = bx[0]; F_ = arr[fb[1]:fb[3], fb[0]:fb[2]]; fH, fW = F_.shape[:2]
al = F_[..., 3] > 128; mid = slice(int(fW * .45), int(fW * .55))
colop = al[:, mid].mean(1) > .5; ys = np.where(colop)[0]
gaps = np.where(np.diff(ys) > 5)[0]; rim_top_end = int(ys[gaps[0]]) + 1; rim_bot_start = int(ys[gaps[0] + 1])
# cap: where the hollow starts on the left at mid height
rowmid = al[fH // 2]; xs = np.where(~rowmid)[0]; hollow_x0, hollow_x1 = int(xs[0]), int(xs[-1]) + 1
print('frame', fW, fH, 'rim rows', rim_top_end, rim_bot_start, 'hollow x', hollow_x0, hollow_x1)
capr = (hollow_x0 + round(0.9 * fH)) / fH
three_part(F_, 'bar-A-frame', cap_r=capr, fade_r=0.35, tile_r=1.6, h=240)
META['bar-A-frame'].update(rim_top=rim_top_end / fH, rim_bot=(fH - rim_bot_start) / fH, hollow_l=hollow_x0 / fH, hollow_r=(fW - hollow_x1) / fH)
for b, nm in ((bx[1], 'bar-A-fill'), (bx[2], 'bar-A-bed')):
    S = arr[b[1]:b[3], b[0]:b[2]]; sH, sW = S.shape[:2]; T, Fd = round(6 * sH), round(1.2 * sH)
    q = quiet(S, int(sW * .1), int(sW * .9), T + Fd); tile = periodic(S[:, q:q + T + Fd], T, Fd)
    # trim the outline rows top/bottom are kept; make fully opaque inside
    sz = save(tile, nm, 96); META[nm] = dict(H=sH, W=sW, rt=T / sH, size=sz); print(nm, sW, sH, sz)
# controls
arr = load('A-controls'); bands = rows(arr[..., 3], 60); print('control bands', bands)
names = [['ctl-A-track-off', 'ctl-A-track-on', 'ctl-A-stud'], ['ctl-A-check', 'ctl-A-cross', 'ctl-A-plus']]
for (y0, y1), nms in zip(bands, names):
    cb = boxes_cols(arr, y0, y1, 60); assert len(cb) == 3, cb
    for b, nm in zip(cb, nms):
        P = arr[b[1]:b[3], b[0]:b[2]]; sz = save(P, nm, 200 if 'track' in nm else 160); META[nm] = dict(w=b[2] - b[0], h=b[3] - b[1], size=sz); print(nm, b[2] - b[0], b[3] - b[1], sz)
# icon plates
for st in ('pressed', 'disabled'):
    arr = load('icons-' + st); bands = rows(arr[..., 3], 200); assert len(bands) == 1, bands
    cb = boxes_cols(arr, bands[0][0], bands[0][1], 200); assert len(cb) == 3, cb
    for b, k in zip(cb, ('iron', 'gold', 'round')):
        nm = f'btn-icon-{k}-{st}'; sz = save(arr[b[1]:b[3], b[0]:b[2]], nm, 372); print(nm, sz)
json.dump(META, open('out/meta_A.json', 'w'), indent=1)
