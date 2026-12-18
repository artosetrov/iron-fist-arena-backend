"""Loading seal: cut the dial ring (its own 1:1 sheet) into a square sprite centred on its hole."""
import json, numpy as np
from PIL import Image
from scipy import ndimage
im = Image.open('work/A-seal-dial.png'); A = np.asarray(im); mask = A[..., 3] > 127
lab, n = ndimage.label(mask); sizes = ndimage.sum(mask, lab, range(1, n + 1)); i = int(np.argmax(sizes)) + 1
sl = ndimage.find_objects(lab)[i - 1]; y0, y1, x0, x1 = sl[0].start, sl[0].stop, sl[1].start, sl[1].stop
m = lab[y0:y1, x0:x1] == i; hole = ndimage.binary_fill_holes(m) & ~m
ys, xs = np.nonzero(hole); cx, cy = xs.mean() + x0, ys.mean() + y0
print('dial: outer r %.1f, hole r %.1f, round to %.4f' % ((x1 - x0) / 2, np.sqrt(hole.sum() / np.pi), np.sqrt(xs.var() / ys.var())))
half = int(np.ceil(max(cx - x0, x1 - cx, cy - y0, y1 - cy))) + 6
im.transform((2 * half, 2 * half), Image.EXTENT, (cx - half, cy - half, cx + half, cy + half), Image.BICUBIC).save('out/seal-dial.png')
print('out/seal-dial.png', 2 * half)
