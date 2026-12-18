"""9-slice atlas of a dialog panel + the divider's parts.
Atlas = [corner | edge tile | corner] x 3 rows; edge tiles and the centre are cross-faded so they repeat without a seam
(CSS border-image `round`, SwiftUI resizable(capInsets:, resizingMode: .tile))."""
import json, sys, numpy as np
from PIL import Image
M = json.load(open('work/panel_measure.json'))
def periodic(seg, T, F, axis):
    """seg has length T+F along axis; returns length T, tail cross-faded into head."""
    seg = np.moveaxis(seg, axis, 1)
    t = np.linspace(0, 1, F, dtype=np.float32)[None, :, None]
    out = seg[:, :T].copy(); out[:, :F] = seg[:, T:T + F] * (1 - t) + seg[:, :F] * t
    return np.moveaxis(out, 1, axis)
def quiet(strip, lo, hi, span, axis):
    """start of the quietest `span` along axis within [lo, hi)."""
    g = (strip[..., :3] * (strip[..., 3:4] / 255.0)).mean(-1)
    e = np.abs(np.diff(g, axis=axis)).mean(1 - axis)
    cs = np.concatenate([[0], np.cumsum(e)])
    return min(range(lo, hi - span, 8), key=lambda x: cs[x + span - 1] - cs[x])
def cut(v, C, T=720, F=160, scale=0.25, div_boss=None):
    m = M[v]; arr = np.asarray(Image.open(f'work/{v}-panel.png').convert('RGBA')).astype(np.float32)
    x0, y0, x1, y1 = m['bbox']; P = arr[y0:y1, x0:x1]; H, W = P.shape[:2]
    S = 2 * C + T; atlas = np.zeros((S, S, 4), np.float32)
    atlas[:C, :C] = P[:C, :C]; atlas[:C, C + T:] = P[:C, W - C:]; atlas[C + T:, :C] = P[H - C:, :C]; atlas[C + T:, C + T:] = P[H - C:, W - C:]
    xs = quiet(P[:C], C + 20, W - C - 20, T + F, 1); atlas[:C, C:C + T] = periodic(P[:C, xs:xs + T + F], T, F, 1)
    xs2 = quiet(P[H - C:], C + 20, W - C - 20, T + F, 1); atlas[C + T:, C:C + T] = periodic(P[H - C:, xs2:xs2 + T + F], T, F, 1)
    ys = quiet(P[:, :C], C + 20, H - C - 20, T + F, 0); atlas[C:C + T, :C] = periodic(P[ys:ys + T + F, :C], T, F, 0)
    ys2 = quiet(P[:, W - C:], C + 20, H - C - 20, T + F, 0); atlas[C:C + T, C + T:] = periodic(P[ys2:ys2 + T + F, W - C:], T, F, 0)
    cy, cx = (H - T - F) // 2, (W - T - F) // 2
    cen = periodic(periodic(P[cy:cy + T + F, cx:cx + T + F], T, F, 1), T, F, 0); atlas[C:C + T, C:C + T] = cen
    out = Image.fromarray(np.clip(atlas, 0, 255).astype(np.uint8), 'RGBA')
    n = round(S * scale); out = out.resize((n, n), Image.LANCZOS); out.save(f'out/panel-{v}.png'); out.save(f'canvas/assets/panel-{v}.webp', quality=92, method=6)
    info = dict(atlas=n, slice=round(C * scale), C=C, T=T, frame=m['top_edge'] + m['t_top'], field=m['field_mean'], tiles=dict(top=xs, bottom=xs2, left=ys, right=ys2))
    # divider
    d = m['div']; dx0, dy0, dx1, dy1 = d['bbox']; D = arr[dy0:dy1, dx0:dx1]; dH, dW = D.shape[:2]
    r0, r1 = max(0, d['rail'][0] - 12), min(dH, d['rail'][1] + 12); R = D[r0:r1]; rh = r1 - r0
    capw, f, t = d['tipL'] + 140, 120, 520
    capL = R[:, :capw + f].copy(); capL[:, capw:, 3] *= np.linspace(1, 0, f, dtype=np.float32)[None, :]
    capR = R[:, dW - capw - f:].copy(); capR[:, :f, 3] *= np.linspace(0, 1, f, dtype=np.float32)[None, :]
    bl, br = div_boss or d['boss']
    qs = quiet(R, capw + 40, bl - 40, t + f, 1); tile = periodic(R[:, qs:qs + t + f], t, f, 1)
    boss = D[:, bl:br].copy(); bf = 90; boss[:, :bf, 3] *= np.linspace(0, 1, bf, dtype=np.float32)[None, :]; boss[:, -bf:, 3] *= np.linspace(1, 0, bf, dtype=np.float32)[None, :]
    OUT_H = 72; s = OUT_H / rh
    def save(a, tag, hh=None):
        im = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), 'RGBA'); k = (hh or OUT_H) / a.shape[0]
        im = im.resize((max(1, round(a.shape[1] * k)), hh or OUT_H), Image.LANCZOS); im.save(f'out/div-{v}-{tag}.png'); im.save(f'canvas/assets/div-{v}-{tag}.webp', quality=92, method=6); return im.size
    info['div'] = dict(l=save(capL, 'l'), m=save(tile, 'm'), r=save(capR, 'r'), boss=save(boss, 'boss', round(dH * s)), rail_h=rh, rl=(capw + f) / rh, rl_solid=capw / rh, rt=t / rh,
                       boss_h=dH / rh, boss_w=(br - bl) / rh, boss_dy=(r0 - 0) / rh)
    return info
if __name__ == '__main__':
    info = {'A': cut('A', 480, div_boss=(1465, 1965))}
    json.dump(info, open('out/panel_meta.json', 'w'), indent=1); print(json.dumps(info))
