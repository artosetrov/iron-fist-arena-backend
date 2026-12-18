"""Collect the item slot pieces that item_cut.py (and combat_cut.py, fx_cut.py, cut_A.py) left in out/ under the
names scripts/item_slot_assets.py reads, and write item_slots.json (each frame's opening and body, master pixels)."""
import json, os, shutil

M = 'masters_items/'
os.makedirs(M, exist_ok=True)
meta = json.load(open('out/item_meta.json'))
frames = {}
for r in ('common', 'uncommon', 'rare', 'epic', 'legendary', 'empty'):
    shutil.copyfile('out/slot-%s.png' % r, M + 'frame-%s.png' % r)
    frames[r] = {'open': meta['slot-' + r]['open'], 'body': meta['slot-' + r]['body']}
PIECES = {'slot-bed': 'bed', 'shelf-price': 'shelf', 'tab-level': 'tab-level', 'tab-level-hot': 'tab-level-hot', 'tab-count': 'tab-count',
          'tag-worn': 'tag-worn', 'tag-sale': 'tag-sale', 'mark-better': 'mark-better', 'mark-worse': 'mark-worse', 'mark-locked': 'mark-locked',
          'mark-broken': 'mark-broken', 'seal-claimed': 'seal-claimed', 'corner-tl': 'corner-tl', 'corner-tr': 'corner-tr', 'corner-bl': 'corner-bl',
          'corner-br': 'corner-br',
          'fx-crack-small': 'crack',      # the shared battle FX sheet (fx_cut.py)
          'ctl-A-plus': 'plus',           # the kit's controls sheet (cut_A.py)
          'cb-seal': 'level-seal'}        # the duel pieces sheet (combat_cut.py): the blank gold seal
for src, dst in PIECES.items():
    path = 'out/%s.png' % src
    assert os.path.exists(path), path
    shutil.copyfile(path, M + dst + '.png')
json.dump({'frames': frames}, open(M + 'item_slots.json', 'w'), indent=1)
print(len(os.listdir(M)) - 1, 'masters ->', M)
