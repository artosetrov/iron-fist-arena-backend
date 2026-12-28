#!/usr/bin/env python3
"""Where the body stands in each frame of the walkers' page (`WorldFolkArt.anchors`, Hexbound).

usage: world_folk_anchors.py          (needs numpy, opencv-python, Pillow)

The frames of a strip were cut by the outline of the figure, axe, shovel and cloak included, so
from one frame to the next the body itself jumped sideways by up to eight world units. This finds
the body again (the head and shoulders of frame 0 looked for in the others; for whoever gallops
or flies, the middle of the figure) and the empty rows under the feet. Run it after
`world_folk_assets.py` has written a new page and its table is in `WorldFolkKinds.swift`, then
paste what it prints. Page pixels: how far to the right the frame moves, how far down.
"""
import re
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

APP = Path(__file__).resolve().parent.parent / "Hexbound/Hexbound"
PAGE = APP / "Resources/Assets.xcassets/OpenWorld/world-folk.dataset/world-folk.webp"
KINDS = APP / "Views/Dungeon/OpenWorld/WorldFolkKinds.swift"
GAP, PAD = 8, 40
# Off the ground in some of their frames, on purpose.
LEAPS = {"dog", "shaving", "crow"}
# The leg hops about its own knee, the thing in the sea is cut by the water.
LEFT_ALONE = {"leg", "deep"}
# Goes on its roots: the trunk keeps its height, whichever of them is up.
LEVEL = LEAPS | {"stump"}
UPRIGHT = {"shadow", "miner", "pilgrim", "dead", "thawed"}
# Below this the pose is another one (a trick): the middle of the figure decides.
SURE = 0.6

page = np.asarray(Image.open(PAGE).convert("RGBA")).astype(np.float32)
strips = {m[0]: tuple(map(int, m[1:])) for m in re.findall(r'"([\w-]+)": SIMD4\((\d+), (\d+), (\d+), (\d+)\)', KINDS.read_text())}

for name, (x, y, w, h) in sorted(strips.items()):
    kind = name.split("-")[0]
    if name.startswith("f-") or kind in LEFT_ALONE:
        continue
    alphas, looks = [], []
    for i in range(4):
        left = x + i * (w + GAP)
        cell = page[y:y + h, left:left + w]
        alpha = cell[:, :, 3] / 255
        alphas.append(alpha)
        looks.append(cv2.copyMakeBorder(cell[:, :, :3].mean(2) * alpha * 0.6 + alpha * 110, PAD, PAD, PAD, PAD, cv2.BORDER_CONSTANT, value=0))
    rows = [np.where((a > 0.15).any(1))[0] for a in alphas]
    middles = [float((a.sum(0) * np.arange(w)).sum() / a.sum() - w / 2) for a in alphas]
    head = int(rows[0][0])
    tall = int((h - head) * (0.55 if kind in UPRIGHT else 1))
    top = PAD + head
    body = looks[0][top:top + tall, PAD:PAD + w]
    across, sure = [0.0], [0]
    for i in range(1, 4):
        match = cv2.matchTemplate(looks[i][max(0, top - 14):top + tall + 14], body, cv2.TM_CCOEFF_NORMED)
        _, score, _, at = cv2.minMaxLoc(match)
        if kind not in LEAPS and score >= SURE:
            across.append(float(PAD - at[0]))
            sure.append(i)
        else:
            across.append(middles[0] - middles[i])
    # One place for every strip of his, or he would step aside with each turn.
    offset = float(np.mean([middles[i] + across[i] for i in sure]))
    down = [0 if kind in LEVEL else h - 1 - int(r[-1]) for r in rows]
    across = [round(a - offset, 1) + 0.0 for a in across]
    cells = ", ".join(f"SIMD2({a:.1f}, {d})" for a, d in zip(across, down))
    print(f'        "{name}": [{cells}],')
