import json, numpy as np
from PIL import Image
A = np.asarray(Image.open('work/A-seal-parts.png')).astype(np.float32); M = json.load(open('out/seal_raw.json'))
def polar(name, rmax, nth=1440):
    c = M[name].get('hole', M[name]['outer']); cx, cy = c['cx'], c['cy']
    rs = np.arange(0, rmax); th = np.linspace(0, 2 * np.pi, nth, endpoint=False)
    X = (cx + rs[:, None] * np.cos(th)[None]).round().astype(int).clip(0, A.shape[1] - 1); Y = (cy + rs[:, None] * np.sin(th)[None]).round().astype(int).clip(0, A.shape[0] - 1)
    return A[Y, X], rs, th
# gear: opaque fraction by radius, teeth count
P, rs, th = polar('gear', 720); frac = (P[..., 3] > 127).mean(1)
full = np.nonzero(frac > 0.995)[0]; some = np.nonzero(frac > 0.02)[0]
root = [r for r in full if r > 400][-1]; outer = some[-1]; hole = [r for r in np.nonzero(frac < 0.01)[0] if r < 400][-1]
mid = (root + outer) // 2; ring = P[mid, :, 3] > 127; teeth = int(((ring[1:] != ring[:-1]).sum() + (ring[0] != ring[-1])) / 2)
duty = ring.mean()
print('gear: hole', hole, 'root', root, 'outer', outer, 'teeth', teeth, 'duty %.3f' % duty)
# tooth centre angles -> evenness
edges = np.nonzero(ring[1:] != ring[:-1])[0]; 
on = [e for e in edges if ring[e + 1]]; off = [e for e in edges if not ring[e + 1]]
if len(on) == len(off):
    on = np.array(on); off = np.array(off)
    if off[0] < on[0]: off = np.roll(off, -1); off[-1] += 1440
    cen = ((on + off) / 2 * 360 / 1440) % 360; cen.sort(); d = np.diff(np.concatenate([cen, [cen[0] + 360]]))
    print('  tooth pitch deg: mean %.2f min %.2f max %.2f; first tooth at %.2f' % (d.mean(), d.min(), d.max(), cen[0]))
M['gear'].update(root=int(root), outer_r=int(outer), hole_r=int(hole), teeth=teeth)
# frame: hole radius, gold rim (gold = R > B*1.25 and bright) by radius; apothem & corner radius; rivets
P, rs, th = polar('frame', 800); a = P[..., 3] > 127; frac = a.mean(1)
hole = np.nonzero(frac < 0.01)[0][-1] if (frac[:400] < 0.01).any() else 0
hole = [r for r in np.nonzero(frac < 0.01)[0] if r < 500][-1]
gold = (P[..., 0] > 120) & (P[..., 0] > P[..., 2] * 1.35) & a; gfrac = gold.mean(1)
gr = [r for r in range(hole, hole + 120) if gfrac[r] > 0.5]
apo = [r for r in np.nonzero(frac > 0.995)[0] if r > 500][-1]; corner = np.nonzero(frac > 0.004)[0][-1]
print('frame: hole', hole, 'gold rim', (gr[0], gr[-1]) if gr else None, 'apothem(full)', apo, 'corner', corner)
# rivets: dark round blobs -> search along the 6 corner directions for darkest ring-free minimum of luminance between hole+60 and apothem
lum = (P[..., :3] * [0.299, 0.587, 0.114]).sum(-1)
out = []
for k in range(6):
    ang = 90 + 60 * k; j = int(round(ang / 360 * 1440)) % 1440; col = lum[:, max(0, j - 6): j + 7].mean(1) if j >= 6 else lum[:, j: j + 7].mean(1)
    seg = col[hole + 80: apo - 30]; out.append(int(np.argmin(ndimage_min := seg)) + hole + 80)
print('  darkest radius along corner dirs', out)
M['frame'].update(hole_r=int(hole), gold_rim=[int(gr[0]), int(gr[-1])] if gr else None, apothem=int(apo), corner_r=int(corner))
# runes
P, rs, th = polar('runes', 700); a = P[..., 3] > 127; frac = a.mean(1)
hole = [r for r in np.nonzero(frac < 0.01)[0] if r < 500][-1]; outer = np.nonzero(frac > 0.5)[0][-1]
dark = (lum2 := (P[..., :3] * [0.299, 0.587, 0.114]).sum(-1)) < 90; dfrac = (dark & a).mean(1)
band = [r for r in range(hole + 25, outer - 25) if dfrac[r] > 0.06]
print('runes: hole', hole, 'outer', outer, 'rune marks span', (band[0], band[-1]) if band else None)
M['runes'].update(hole_r=int(hole), outer_r=int(outer), marks=[int(band[0]), int(band[-1])] if band else None)
P, rs, th = polar('core', 600); a = P[..., 3] > 127; frac = a.mean(1); outer = np.nonzero(frac > 0.5)[0][-1]
print('core: outer', outer); M['core'].update(outer_r=int(outer))
json.dump(M, open('out/seal_raw.json', 'w'), indent=1)
# crops for a look
im = Image.open('work/A-seal-parts.png')
for n in ('frame', 'runes', 'gear', 'core'):
    x0, y0, x1, y1 = M[n]['bbox']; c = im.crop((x0 - 20, y0 - 20, x1 + 20, y1 + 20)); bg = Image.new('RGBA', c.size, (40, 44, 60, 255)); bg.alpha_composite(c)
    bg.convert('RGB').resize((c.width // 2, c.height // 2), Image.LANCZOS).save('/tmp/ref/seal-%s.jpg' % n, quality=90)
