#!/usr/bin/env python3
"""Prints the gate's ENTER, frame by frame, into the job log, for a reader who gets
the log but not the artifact: `PICTURE <phone>/<name>.jpg <base64 of a small JPEG>`.

usage: film_frames.py <folder with pro/ and small/, as living_tour.py left them>

The pictures `living_tour.py` takes come seconds late on a slow runner, so what
happens inside two seconds is read from the film. Its place there: `marks.json`
says when the film began and when the `gate` stop was heard; `DuelPreviewView`
presses ENTER six seconds after that stop; the light at the end of the gate is the
first of the brightest frames after it. Needs `opencv-python-headless`.
"""
import base64
import json
import sys
from pathlib import Path

import cv2
import numpy as np

# `DuelPreviewView.enterGate` waits this long after its `gate` stop, then presses.
PRESS_AFTER_GATE = 6.0
# `DuelPreviewView.gateWait`: the gate stays shut this long after the press.
WAIT = 2.0
# `GateRift.flash`: from the gate starting to open to the light.
FLASH = 1.88
# The first picture stands LEAD seconds before the gate starts to open.
LEAD, STEP, COUNT, PER_SHEET = 0.8, 0.16, 42, 6
FRAME_WIDTH = 300


def picture(name: str, image: np.ndarray, quality: int = 58) -> None:
    ok, data = cv2.imencode(".jpg", image, [cv2.IMWRITE_JPEG_QUALITY, quality])
    if ok:
        print(f"PICTURE {name} {base64.b64encode(data.tobytes()).decode()}", flush=True)


def small(image: np.ndarray, width: int) -> np.ndarray:
    height = round(image.shape[0] * width / image.shape[1])
    return cv2.resize(image, (width, height), interpolation=cv2.INTER_AREA)


def frames(film: Path, start: float, end: float, width: int = FRAME_WIDTH) -> list[tuple[float, np.ndarray]]:
    """Every frame of the film between two times, small."""
    capture = cv2.VideoCapture(str(film), cv2.CAP_FFMPEG)
    if not capture.isOpened():
        return []
    capture.set(cv2.CAP_PROP_POS_MSEC, max(0.0, start - 2) * 1000)
    found = []
    while True:
        at = capture.get(cv2.CAP_PROP_POS_MSEC) / 1000
        ok, image = capture.read()
        if not ok or at > end:
            break
        if at >= start:
            found.append((at, small(image, width)))
    capture.release()
    return found


def gate(folder: Path) -> None:
    phone = folder.name
    marks_file, film = folder / "marks.json", folder / "walk.mp4"
    if not marks_file.exists() or not film.exists():
        print(f"{phone}: no film or no marks", flush=True)
        return
    clock = json.loads(marks_file.read_text())
    heard = dict((name, at) for name, at in clock.get("marks", []))
    if "film" not in clock or "gate" not in heard:
        print(f"{phone}: the film's start or the gate stop is not known", flush=True)
        return
    press = heard["gate"] - clock["film"] + PRESS_AFTER_GATE
    if press < 0:
        print(f"{phone}: ENTER was pressed {-press:.1f} s before the film began", flush=True)
        return
    shot = frames(film, press - 1.5, press + WAIT + 11)
    if len(shot) < 10:
        print(f"{phone}: {len(shot)} frames around ENTER (expected at {press:.1f} s of the film)", flush=True)
        return
    # The light: the brightest frame from half a second after the press on.
    after = [(at, float(image.mean())) for at, image in shot if at > press + 0.5]
    level = max(one[1] for one in after)
    # The picture stands on the light while the hub is built: its first frame, not its last.
    flash = next(at for at, bright in after if bright >= level * 0.9)
    if level < 150:
        print(f"{phone}: no light found after ENTER (brightest {level:.0f} of 255), going by the clock", flush=True)
        flash = press + WAIT + FLASH
    zero = flash - FLASH
    print(f"{phone}: the gate due to open at {press + WAIT:.2f} s of the film, by the light at {zero:.2f} s; "
          f"{len(shot)} frames, {len(shot) / (shot[-1][0] - shot[0][0]):.0f} a second", flush=True)
    picked = []
    for index in range(COUNT):
        wanted = zero - LEAD + index * STEP
        at, image = min(shot, key=lambda one: abs(one[0] - wanted))
        image = image.copy()
        label = f"{at - zero:+.2f}"
        cv2.rectangle(image, (0, 0), (86, 30), (0, 0, 0), -1)
        cv2.putText(image, label, (6, 22), cv2.FONT_HERSHEY_SIMPLEX, 0.66, (255, 255, 255), 2, cv2.LINE_AA)
        picked.append(image)
    for sheet in range(COUNT // PER_SHEET):
        row = np.hstack(picked[sheet * PER_SHEET:(sheet + 1) * PER_SHEET])
        picture(f"{phone}/film-{sheet + 1}.jpg", row)


def life(folder: Path) -> None:
    """The hero select before ENTER: rats, the knock, the onlooker (`liveAtGate`)."""
    marks_file, film = folder / "marks.json", folder / "walk.mp4"
    if not marks_file.exists() or not film.exists():
        return
    clock = json.loads(marks_file.read_text())
    heard = dict((name, at) for name, at in clock.get("marks", []))
    if "film" not in clock or "gate" not in heard:
        return
    stop = heard["gate"] - clock["film"]
    shot = frames(film, max(0.0, stop - 2), stop + PRESS_AFTER_GATE)
    for sheet in range(2):
        row = shot[:: max(1, len(shot) // 12)][sheet * 6:(sheet + 1) * 6]
        if len(row) == 6:
            picture(f"{folder.name}/life-{sheet + 1}.jpg", np.hstack([image for _, image in row]))


# A ceremony that starts with its stop, and how many seconds of it are wanted.
CEREMONIES = {"the board plays": 8.4,
              # `DuelPreviewView.defeat`: the lost fight's end, from its card to the last nail.
              "defeat plays": 8.0,
              "guards-one fall": 3.4, "guards-one blows": 13, "guards-two fall": 3.4, "guards-two blows": 13}


def ceremony(folder: Path) -> None:
    marks_file, film = folder / "marks.json", folder / "walk.mp4"
    if not marks_file.exists() or not film.exists():
        return
    clock = json.loads(marks_file.read_text())
    for name, at in clock.get("marks", []):
        if name not in CEREMONIES or "film" not in clock:
            continue
        start = at - clock["film"]
        shot = frames(film, max(0.0, start - 0.5), start + CEREMONIES[name] + 1)
        if not shot:
            print(f"{folder.name}: no frames of {name} at {start:.1f} s of the film", flush=True)
            continue
        picked = []
        for index in range(24):
            wanted = start + index * CEREMONIES[name] / 23
            _, image = min(shot, key=lambda one: abs(one[0] - wanted))
            image = image.copy()
            cv2.rectangle(image, (0, 0), (70, 30), (0, 0, 0), -1)
            cv2.putText(image, f"{wanted - start:.1f}", (6, 22), cv2.FONT_HERSHEY_SIMPLEX, 0.66, (255, 255, 255), 2, cv2.LINE_AA)
            picked.append(image)
        slug = name.replace(" ", "-")
        for sheet in range(4):
            picture(f"{folder.name}/{slug}-{sheet + 1}.jpg", np.hstack(picked[sheet * 6:(sheet + 1) * 6]))


# The runes' spirits (`DuelPreviewView.spirits`): for every blow, the portrait it lands on, this
# many seconds from the blow.
SPIRIT_AT = (-0.25, -0.05, 0.08, 0.26, 0.5, 1.05)
# Blows wanted whole, the full screen: from when to when.
WHOLE = {"headsman": (-0.8, 0.9), "meteor": (-0.8, 0.9), "riposte": (-0.4, 2.2), "thorns": (-0.4, 1.9),
         "headsman-into-bastion": (-0.4, 1.9), "shout-blow": (-0.4, 3.6), "shout-last": (0, 5.6)}


def label(image: np.ndarray, text: str) -> np.ndarray:
    image = image.copy()
    cv2.rectangle(image, (0, 0), (12 + 9 * len(text), 22), (0, 0, 0), -1)
    cv2.putText(image, text, (5, 16), cv2.FONT_HERSHEY_SIMPLEX, 0.5, (255, 255, 255), 1, cv2.LINE_AA)
    return image


def spirits(folder: Path) -> None:
    marks_file, film = folder / "marks.json", folder / "walk.mp4"
    clock = json.loads(marks_file.read_text()) if marks_file.exists() else {}
    if not clock.get("beats") or "film" not in clock or not film.exists():
        return
    rows, late = [], 0.0
    for name, at, x, y, width, screen in clock["beats"]:
        zero = at - clock["film"] + late
        if name == "white":
            # `simctl` says "Recording started" a second after it has; the white screen says by how much.
            bright = [when for when, image in frames(film, zero - 3, zero + 6) if image.mean() > 225]
            if bright:
                late += bright[0] - zero
            print(f"{folder.name}: the film runs {late:+.2f} s against the app's clock", flush=True)
            continue
        first, last = WHOLE.get(name, (0, 0))
        shot = frames(film, zero + min(first, SPIRIT_AT[0]) - 0.2, zero + max(last, SPIRIT_AT[-1]) + 0.2, 480)
        if not shot:
            print(f"{folder.name}: no frames of {name} at {zero:.1f} s of the film", flush=True)
            continue

        def near(wanted: float) -> tuple[float, np.ndarray]:
            return min(shot, key=lambda one: abs(one[0] - zero - wanted))

        unit = shot[0][1].shape[1] / screen
        side = round(2.6 * width * unit)
        left, top = round((x - 0.75 * width) * unit), round((y - 1.35 * width) * unit)
        row = []
        for wanted in SPIRIT_AT:
            when, image = near(wanted)
            padded = cv2.copyMakeBorder(image, side, side, side, side, cv2.BORDER_CONSTANT)
            cut = padded[top + side:top + 2 * side, left + side:left + 2 * side]
            row.append(label(cv2.resize(cut, (220, 220), interpolation=cv2.INTER_AREA),
                             f"{name if not row else ''} {when - zero:+.2f}".strip()))
        rows.append(np.hstack(row))
        if last:
            step = (last - first) / 17
            whole = [label(small(near(first + index * step)[1], FRAME_WIDTH), f"{near(first + index * step)[0] - zero:+.2f}")
                     for index in range(18)]
            for sheet in range(3):
                picture(f"{folder.name}/spirit-{name}-{sheet + 1}.jpg", np.hstack(whole[sheet * 6:(sheet + 1) * 6]))
    for sheet in range(0, len(rows), 5):
        picture(f"{folder.name}/spirits-{sheet // 5 + 1}.jpg", np.vstack(rows[sheet:sheet + 5]), quality=66)


def stills(folder: Path) -> None:
    for file in sorted(folder.glob("*.jpg")):
        if file.name.startswith("00-"):
            continue
        image = cv2.imread(str(file))
        if image is not None:
            picture(f"{folder.name}/{file.name}", small(image, 460), quality=60)


for phone_folder in sorted(Path(sys.argv[1]).iterdir()):
    if phone_folder.is_dir():
        life(phone_folder)
        gate(phone_folder)
        ceremony(phone_folder)
        spirits(phone_folder)
        stills(phone_folder)
