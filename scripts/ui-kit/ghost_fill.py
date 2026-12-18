"""Outline ("ghost") plates get a smoked-glass field: the hollow inside the frame is filled with a flat translucent
dark, so a caption stays readable when the button sits on scene art. The fill is flat (no painting), tucked under the
inner rim, and cut into the same three parts as before (same caps, same tile position)."""
import json, numpy as np
from PIL import Image
from scipy import ndimage as ndi
M = json.load(open('out/meta.json'))
FILL = (11, 11, 17); FILL_A = 0.62
for v in 'ABC':
    key = f'{v}-ghost'; m = M[key]
    plate = np.asarray(Image.open(f'work/{key}-plate.png').convert('RGBA')).astype(np.float32)
    H, W = plate.shape[:2]
    empty = plate[..., 3] < 24
    lab, n = ndi.label(empty)
    border = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    sizes = ndi.sum(empty, lab, range(1, n + 1))
    inner = np.zeros_like(empty)
    for i, s in enumerate(sizes, 1):
        if i not in border and s > 0.02 * H * W: inner |= lab == i
    grown = ndi.binary_dilation(inner, iterations=10)
    # only grow under pixels that already carry some paint (the inner rim), never out into the open
    grown &= (plate[..., 3] > 0) | inner
    fa = grown.astype(np.float32) * FILL_A
    a = plate[..., 3:4] / 255.0
    out = np.zeros_like(plate)
    oa = a[..., 0] + fa * (1 - a[..., 0])
    for c in range(3):
        out[..., c] = (plate[..., c] * a[..., 0] + FILL[c] * fa * (1 - a[..., 0])) / np.maximum(oa, 1e-6)
    out[..., 3] = oa * 255
    Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), 'RGBA').save(f'work/{key}-plate-filled.png')
    cl, cr, FADE, TILE_W, best, OUT_H = m['capL'], m['capR'], m['fade'], m['tile'], m['tile_from'], m['out_h']
    seg = out[:, best:best + TILE_W + FADE].copy()
    t = np.linspace(0, 1, FADE, dtype=np.float32)[None, :, None]
    tile = seg[:, :TILE_W].copy(); tile[:, :FADE] = seg[:, TILE_W:TILE_W + FADE] * (1 - t) + seg[:, :FADE] * t
    capL = out[:, :cl + FADE].copy(); capL[:, cl:, 3] *= np.linspace(1, 0, FADE, dtype=np.float32)[None, :]
    capR = out[:, W - cr - FADE:].copy(); capR[:, :FADE, 3] *= np.linspace(0, 1, FADE, dtype=np.float32)[None, :]
    s = OUT_H / H
    for arr, tag in ((capL, 'l'), (tile, 'm'), (capR, 'r')):
        im = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), 'RGBA').resize((max(1, round(arr.shape[1] * s)), OUT_H), Image.LANCZOS)
        im.save(f'out/{v}-smoke-{tag}.png'); im.save(f'canvas/assets/btn-{v}-smoke-{tag}.webp', quality=92, method=6)
    print(key, 'inner px', int(inner.sum()), 'of', H * W, 'parts ok')
