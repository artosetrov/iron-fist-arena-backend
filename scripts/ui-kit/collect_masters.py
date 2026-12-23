"""Collect the kit's cut parts (out/) under the master names scripts/ui_kit_assets.py reads (masters/)."""
import os, shutil
from PIL import Image
M = 'masters/'; os.makedirs(M, exist_ok=True)
def cp(src, dst):
    assert os.path.exists(src), src; shutil.copyfile(src, M + dst)
# plates: base gold / iron / smoke are cut by parts.py as A-<x>-<part>.png, the rest by cut_A.py as btn-A-<x>[-state]-<part>.png
for fam in ('gold', 'iron', 'smoke'):
    for p in 'lmr':
        cp('out/A-%s-%s.png' % (fam, p), 'plate-%s-%s.png' % (fam, p)); cp('out/btn-A-%s-pressed-%s.png' % (fam, p), 'plate-%s-pressed-%s.png' % (fam, p))
for p in 'lmr':
    cp('out/btn-A-gold-disabled-%s.png' % p, 'plate-disabled-%s.png' % p)            # one grey plate for every filled family
    cp('out/btn-A-smoke-disabled-%s.png' % p, 'plate-smoke-disabled-%s.png' % p)
for fam in ('crimson', 'cobalt', 'amethyst', 'emerald', 'ember'):
    for p in 'lmr':
        cp('out/btn-A-%s-%s.png' % (fam, p), 'plate-%s-%s.png' % (fam, p)); cp('out/btn-A-%s-pressed-%s.png' % (fam, p), 'plate-%s-pressed-%s.png' % (fam, p))
for k in ('iron', 'gold', 'round'):
    base = 'out/btn-icon-%s.png' % k
    if os.path.exists(base): cp(base, 'icon-%s.png' % k)
    else: Image.open('canvas/assets/btn-icon-%s.webp' % k).convert('RGBA').save(M + 'icon-%s.png' % k)   # the pilot kept the base plates as webp only
    for st in ('pressed', 'disabled'): cp('out/btn-icon-%s-%s.png' % (k, st), 'icon-%s-%s.png' % (k, st))
cp('out/panel-A.png', 'panel.png')
for p in ('l', 'm', 'r', 'boss'): cp('out/div-A-%s.png' % p, 'divider-%s.png' % p)
for p in 'lmr': cp('out/bar-A-frame-%s.png' % p, 'bar-frame-%s.png' % p)
cp('out/bar-A-fill.png', 'bar-fill.png'); cp('out/bar-A-bed.png', 'bar-bed.png')
cp('out/ctl-A-track-on.png', 'switch-on.png'); cp('out/ctl-A-track-off.png', 'switch-off.png'); cp('out/ctl-A-stud.png', 'stud.png')
for m in ('check', 'cross', 'plus'): cp('out/ctl-A-%s.png' % m, 'mark-%s.png' % m)
for s in ('frame', 'gear', 'dial', 'core'): cp('out/seal-%s.png' % s, 'seal-%s.png' % s)
for n in ('plq-hit', 'plq-crit', 'plq-pierce', 'plq-miss', 'shd-tall', 'shd-wide', 'shd-shard-1', 'shd-shard-2', 'shd-shard-3', 'shd-shard-4', 'cb-seal', 'cb-pip-off', 'cb-pip-on', 'cb-chevron', 'cb-cycle', 'cb-tag'):
    cp('out/%s.png' % n, n.replace('plq-', 'plaque-').replace('shd-', 'shield-').replace('cb-', 'duel-') + '.png')
print(len(os.listdir(M)), 'masters')
