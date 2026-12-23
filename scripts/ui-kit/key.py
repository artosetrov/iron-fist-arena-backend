"""Key the magenta out of the raw sheets (same steps as the HP bars: key_out -> unmix_key_haze -> bleed)."""
import sys, time, numpy as np
from PIL import Image
import os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
from ingest_generated_sprite import key_out, unmix_key_haze, bleed, to_image
MAG = (255, 0, 255)
for name in sys.argv[1:]:
    t = time.time()
    im = Image.open(f'gen/{name}.png').convert('RGB')
    rgba = key_out(im, MAG)
    rgba = unmix_key_haze(rgba, MAG)
    rgba = bleed(rgba)
    out = to_image(rgba)
    out.save(f'work/{name}.png')
    a = rgba[..., 3]; rgb = rgba[..., :3]; op = a > 0.5
    k = np.array(MAG) / 255.0; hi = k > 0.5; lo = ~hi
    kh = op & (rgb[..., hi].min(-1) > 0.55) & (rgb[..., lo].max(-1) < 0.35)
    print(name, out.size, f'key-residue {kh.sum()} px ({kh.sum()/max(1,op.sum()):.3%})', f'{time.time()-t:.1f}s')
