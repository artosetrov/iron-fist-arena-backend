"""Measure what a 9-slice needs from each keyed panel: where the corner ornament ends along every side, how thick the frame is,
and for the divider: the rail band, the tapered tips, the centre boss."""
import json, numpy as np
from PIL import Image, ImageDraw
G = json.load(open('work/geom_panels.json'))
OUT = {}
def plain_run(strip_rgb, strip_a, axis_len):
    """strip: (depth, length, 3). Columns whose depth-profile matches the mid profile."""
    prof = strip_rgb * (strip_a[..., None] / 255.0)
    mid = prof[:, int(axis_len * .42):int(axis_len * .58)].mean(1, keepdims=True)
    d = np.abs(prof - mid).mean((0, 2))
    amid = strip_a[:, int(axis_len * .42):int(axis_len * .58)].mean(1, keepdims=True)
    da = np.abs(strip_a - amid).mean(0)
    ok = (d < 16) & (da < 14)
    k = 25; okc = np.convolve(ok.astype(np.float32), np.ones(k) / k, mode='same') > 0.7
    c = axis_len // 2
    l = c
    while l > 0 and okc[l - 1]: l -= 1
    r = c
    while r < axis_len - 1 and okc[r + 1]: r += 1
    return l, r
for v in 'ABC':
    im = Image.open(f'work/{v}-panel.png').convert('RGBA'); arr = np.asarray(im).astype(np.float32)
    x0, y0, x1, y1 = G[v][0]; P = arr[y0:y1, x0:x1]; H, W = P.shape[:2]
    D = 520
    res = {}
    res['top'] = plain_run(P[:D, :, :3], P[:D, :, 3], W)
    res['bottom'] = plain_run(P[H - D:, :, :3], P[H - D:, :, 3], W)
    res['left'] = plain_run(P[:, :D, :3].transpose(1, 0, 2), P[:, :D, 3].T, H)
    res['right'] = plain_run(P[:, W - D:, :3].transpose(1, 0, 2), P[:, W - D:, 3].T, H)
    cx = max(res['top'][0], res['bottom'][0], W - res['top'][1], W - res['bottom'][1])
    cy = max(res['left'][0], res['right'][0], H - res['left'][1], H - res['right'][1])
    # frame thickness at mid top: outer edge -> last gold-ish row -> field
    col = P[:, W // 2 - 40:W // 2 + 40].mean(1)   # H x 4
    a = col[:, 3]; top_edge = int(np.argmax(a > 128))
    rgb = col[:, :3]; sat = (rgb.max(1) - rgb.min(1)); goldish = (rgb[:, 0] > rgb[:, 2] + 30) & (rgb[:, 0] > 90)
    gi = [i for i in range(top_edge, top_edge + 500) if goldish[i]]
    t_top = (gi[-1] + 1 - top_edge) if gi else None
    colL = P[H // 2 - 40:H // 2 + 40].mean(0); aL = colL[:, 3]; left_edge = int(np.argmax(aL > 128))
    gL = [i for i in range(left_edge, left_edge + 500) if (colL[i, 0] > colL[i, 2] + 30) and colL[i, 0] > 90]
    t_left = (gL[-1] + 1 - left_edge) if gL else None
    field = P[H // 2 - 300:H // 2 + 300, W // 2 - 600:W // 2 + 600, :3].reshape(-1, 3)
    OUT[v] = dict(bbox=[x0, y0, x1, y1], W=W, H=H, runs=res, cx=int(cx), cy=int(cy), top_edge=top_edge, t_top=t_top, left_edge=left_edge, t_left=t_left,
                  field_mean=[round(float(x), 1) for x in field.mean(0)], field_std=[round(float(x), 1) for x in field.std(0)])
    print(v, 'panel', W, H, 'runs', res, 'cx', cx, 'cy', cy, 'outer edge inset top/left', top_edge, left_edge, 'frame thickness top/left', t_top, t_left, 'field', OUT[v]['field_mean'], OUT[v]['field_std'])
    # divider
    dx0, dy0, dx1, dy1 = G[v][1]; Dv = arr[dy0:dy1, dx0:dx1]; dH, dW = Dv.shape[:2]
    al = Dv[..., 3] > 128
    top = np.array([np.argmax(al[:, x]) if al[:, x].any() else dH for x in range(dW)]); bot = np.array([dH - np.argmax(al[::-1, x]) if al[:, x].any() else 0 for x in range(dW)])
    q = slice(int(dW * .22), int(dW * .30)); rt, rb = int(np.median(top[q])), int(np.median(bot[q]))
    plainL = np.where((np.abs(top - rt) <= 3) & (np.abs(bot - rb) <= 3))[0]
    left_tip = int(plainL[0]); 
    cen = dW // 2
    # boss range: around the centre where the silhouette departs from the rail band
    dep = (np.abs(top - rt) > 3) | (np.abs(bot - rb) > 3)
    bl = cen
    while bl > 0 and dep[bl - 1] or (dep[max(0, bl - 40):bl].any() and bl > dW * .3): bl -= 1
    br = cen
    while br < dW - 1 and dep[br + 1] or (dep[br:min(dW, br + 40)].any() and br < dW * .7): br += 1
    right_tip = int(dW - plainL[-1] - 1)
    OUT[v]['div'] = dict(bbox=[dx0, dy0, dx1, dy1], W=dW, H=dH, rail=[rt, rb], tipL=left_tip, tipR=right_tip, boss=[int(bl), int(br)])
    print(v, 'divider', dW, dH, 'rail rows', rt, rb, 'h', rb - rt, 'tips', left_tip, right_tip, 'boss x', bl, br, 'w', br - bl)
json.dump(OUT, open('work/panel_measure.json', 'w'), indent=1)
# annotated crops: TL corner of each panel (900x900 -> 450) with the proposed slice lines, and BR corner
sheet = Image.new('RGB', (3 * 460 + 10, 2 * 460 + 10), (60, 20, 60))
for k, v in enumerate('ABC'):
    im = Image.open(f'work/{v}-panel.png').convert('RGBA'); x0, y0, x1, y1 = OUT[v]['bbox']; cx, cy = OUT[v]['cx'], OUT[v]['cy']
    for j, (ox, oy) in enumerate(((x0 - 20, y0 - 20), (x1 - 880, y1 - 880))):
        crop = Image.new('RGBA', (900, 900), (90, 30, 90, 255)); crop.alpha_composite(im.crop((ox, oy, ox + 900, oy + 900)))
        d = ImageDraw.Draw(crop)
        lx = (x0 + cx - ox) if j == 0 else (x1 - cx - ox); ly = (y0 + cy - oy) if j == 0 else (y1 - cy - oy)
        d.line([(lx, 0), (lx, 900)], fill=(0, 255, 255, 255), width=3); d.line([(0, ly), (900, ly)], fill=(0, 255, 255, 255), width=3)
        for g in range(0, 900, 100): d.line([(g, 0), (g, 14)], fill=(255, 255, 0, 255), width=2); d.line([(0, g), (14, g)], fill=(255, 255, 0, 255), width=2)
        sheet.paste(crop.convert('RGB').resize((450, 450), Image.LANCZOS), (10 + k * 460, 10 + j * 460))
sheet.save('/tmp/ref/panel-corners.jpg', quality=88)
