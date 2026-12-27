#!/usr/bin/env python3
"""Makes `open-world-shadow` from its master: the shadow He Who Remembers throws over the open
world when a storm's lightning shows him (`WorldLife`, "the omen").

usage: world_shadow_asset.py <master.png>

The master is a stencil, black on white, 9:16 (docs/08_prompts/OPEN_WORLD_PROMPTS.md has the
job). White in the data set is where his shadow lies. His right arm ends in a stump and his
left hand is whole: the city's talk hangs on that (`CityTalk`, the rumour "shadow").
"""
import sys
from pathlib import Path

import cv2
import numpy as np

SIZE = (768, 1365)
OUT = (Path(__file__).resolve().parent.parent
       / "Hexbound/Hexbound/Resources/Assets.xcassets/OpenWorld/open-world-shadow.dataset")

master = cv2.imread(sys.argv[1], cv2.IMREAD_GRAYSCALE)
if master is None:
    sys.exit(f"cannot read {sys.argv[1]}")
shadow = (master < 128).astype(np.float32)
# The hairlines drawn inside the bones are drawing, not gaps: closed. The eye, the gaps
# between the ribs, the chains and the hanged men are wider and stay.
shadow = cv2.morphologyEx(shadow, cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (5, 5)))
small = cv2.resize(shadow, SIZE, interpolation=cv2.INTER_AREA)
# Thrown from far off: a soft edge, and the shader has no hard pixels to show.
soft = cv2.GaussianBlur(small, (0, 0), 1.5)
OUT.mkdir(parents=True, exist_ok=True)
cv2.imwrite(str(OUT / "open-world-shadow.png"), np.clip(soft * 255, 0, 255).astype(np.uint8),
            [cv2.IMWRITE_PNG_COMPRESSION, 9])
(OUT / "Contents.json").write_text(
    '{\n  "data" : [\n    {\n      "filename" : "open-world-shadow.png",\n      "idiom" : "universal"\n    }\n  ],\n'
    '  "info" : {\n    "author" : "xcode",\n    "version" : 1\n  }\n}\n')
print(f"{OUT.name}: {SIZE[0]} x {SIZE[1]}, {soft.mean() * 100:.0f}% in shadow")
