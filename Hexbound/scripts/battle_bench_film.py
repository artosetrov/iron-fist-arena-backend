#!/usr/bin/env python3
"""Sheets of small frames out of a film of the bench (`BENCH_FILM=1`), into the job's log: what the fight
looks like before a change and after it, for a reader who gets the log but not the artifact.
`PICTURE <name>/<sheet>.jpg <base64 of a small JPEG>`. Needs `opencv-python-headless`.

usage: battle_bench_film.py <folder of the results> <name of the run> [<name of the run> …]
"""
import base64
import json
import sys
from pathlib import Path

import cv2
import numpy as np

FOLDER = Path(sys.argv[1])
WIDTH, COLUMNS, ROWS = 236, 12, 2


def sheets(name: str, frames: list[tuple[str, np.ndarray]]) -> None:
    for start in range(0, len(frames), COLUMNS * ROWS):
        part = [image for _, image in frames[start:start + COLUMNS * ROWS]]
        part += [np.zeros_like(part[0])] * (-len(part) % COLUMNS)
        sheet = np.vstack([np.hstack(part[row:row + COLUMNS]) for row in range(0, len(part), COLUMNS)])
        ok, data = cv2.imencode(".jpg", sheet, [cv2.IMWRITE_JPEG_QUALITY, 62])
        if ok:
            print(f"PICTURE {name}-{start // (COLUMNS * ROWS) + 1}.jpg {base64.b64encode(data.tobytes()).decode()}", flush=True)


for name in sys.argv[2:]:
    film, marks = FOLDER / f"{name}.mp4", FOLDER / f"{name}-film.json"
    if not film.exists() or not marks.exists():
        print(f"{name}: no film", flush=True)
        continue
    said = json.loads(marks.read_text())
    zero = said[0][1]
    # A fight's line comes a moment after its end; `end` is how long the end took.
    fights = [(mark[0], mark[1] - zero, mark[2]) for mark in said[1:] if isinstance(mark[0], int)]
    wanted: list[tuple[float, str, str]] = []
    before = next((mark[1] - zero for mark in said[1:] if mark[0] == "begin"), 0)
    for fight, over, end in fights:
        finale = over - 1.5 - end
        wanted += [(at, f"{name}/fight-{fight}", f"{at - before:.0f}") for at in np.arange(before, finale, 1.2)]
        wanted += [(at, f"{name}/fight-{fight}-end", f"{at - finale:.2f}") for at in np.arange(finale - 0.5, over, 0.25)]
        before = over
    kept: dict[str, list[tuple[str, np.ndarray]]] = {}
    capture, last = cv2.VideoCapture(str(film), cv2.CAP_FFMPEG), None
    for at, sheet, word in sorted(wanted):
        # The film holds only frames that differ: the last one before the moment is what stood on the screen.
        while capture.get(cv2.CAP_PROP_POS_MSEC) / 1000 <= at:
            ok, image = capture.read()
            if not ok:
                break
            last = image
        if last is None:
            continue
        small = cv2.resize(last, (WIDTH, round(last.shape[0] * WIDTH / last.shape[1])), interpolation=cv2.INTER_AREA)
        cv2.rectangle(small, (0, 0), (12 + 9 * len(word), 20), (0, 0, 0), -1)
        cv2.putText(small, word, (4, 15), cv2.FONT_HERSHEY_SIMPLEX, 0.5, (255, 255, 255), 1, cv2.LINE_AA)
        kept.setdefault(sheet, []).append((word, small))
    capture.release()
    for sheet, frames in kept.items():
        sheets(sheet, frames)
    print(f"{name}: {len(wanted)} moments of {len(fights)} fights", flush=True)
