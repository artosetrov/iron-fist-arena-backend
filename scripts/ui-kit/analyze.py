"""Split a keyed sheet into its three plates and measure what 3-slice needs:
bbox, the body (the bar between the caps) top/bottom at mid-length, and where the plain middle starts and ends."""
import sys, json, numpy as np
from PIL import Image

def rows(alpha, min_h=40):
    r = (alpha > 24).sum(1) > 0
    out, start = [], None
    for y, v in enumerate(r):
        if v and start is None: start = y
        if not v and start is not None:
            if y - start >= min_h: out.append((start, y))
            start = None
    if start is not None: out.append((start, len(r)))
    return out

def analyze(name):
    im = Image.open(f'work/{name}.png').convert('RGBA')
    a = np.asarray(im)[..., 3]
    res = []
    for i, (y0, y1) in enumerate(rows(a)):
        band = a[y0:y1]
        cols = np.where((band > 24).sum(0) > 0)[0]
        x0, x1 = int(cols[0]), int(cols[-1]) + 1
        sub = np.asarray(im)[y0:y1, x0:x1].astype(np.float32)
        al = sub[..., 3]
        W, H = x1 - x0, y1 - y0
        # per-column opaque extent (top and bottom edge of the art)
        top = np.array([np.argmax(al[:, x] > 128) if (al[:, x] > 128).any() else H for x in range(W)])
        bot = np.array([H - np.argmax(al[::-1, x] > 128) if (al[:, x] > 128).any() else 0 for x in range(W)])
        mid = slice(int(W * 0.40), int(W * 0.60))
        bt, bb = int(np.median(top[mid])), int(np.median(bot[mid]))
        # plain middle = the longest run of columns whose top/bottom equal the mid values (±3 px)
        # and whose colour column profile stays close to the mid profile
        prof = sub[..., :3].mean(1)  # W x 3? -> careful: mean over rows
        colmean = sub[bt:bb, :, :3].mean(0)            # W x 3
        ref = colmean[mid].mean(0)
        ok = (np.abs(top - bt) <= 4) & (np.abs(bot - bb) <= 4) & (np.abs(colmean - ref).max(1) < 26)
        # close small gaps (scratches)
        k = max(8, W // 200)
        okc = np.convolve(ok.astype(np.float32), np.ones(k) / k, mode='same') > 0.6
        best, cur, s = (0, 0), 0, None
        for x in range(W):
            if okc[x]:
                if s is None: s = x
            if (not okc[x] or x == W - 1) and s is not None:
                e = x if not okc[x] else x + 1
                if e - s > best[1] - best[0]: best = (s, e)
                s = None
        res.append(dict(row=i, bbox=[x0, y0, x1, y1], w=W, h=H, body_top=bt, body_bottom=bb,
                        body_h=bb - bt, plain=[int(best[0]), int(best[1])],
                        capL=int(best[0]), capR=int(W - best[1])))
    return res

if __name__ == '__main__':
    out = {}
    for n in sys.argv[1:]:
        out[n] = analyze(n)
        for r in out[n]:
            print(n, r['row'], 'bbox', r['bbox'], f"{r['w']}x{r['h']}", 'body', r['body_top'], r['body_bottom'], f"h={r['body_h']}",
                  'plain', r['plain'], f"capL={r['capL']} capR={r['capR']}")
    json.dump(out, open('work/geom_%s.json' % '_'.join(sys.argv[1:]), 'w'), indent=1)
