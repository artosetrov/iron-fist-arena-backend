#!/usr/bin/env python3
"""Cut the dice sounds and the "not enough Focus" knock from generated foley.

    python3 scripts/sfx/dice_foley.py     # needs ffmpeg, numpy, scipy

Art, 2026-12-24: "the dice sound like corks or bottles, not dice". The first set
was synthesised: every take rang on the same 1.6-1.7 kHz note. These are cut from
Higgsfield Mirelo takes (scripts/sfx/src): a hard, dry knock with no note in it.

  bone-die-oak       f9a35af1-bbf3-41a4-b135-6f62dcb3e8a7
  stone-die-leather  bea2ff95-195d-4286-bc5c-2c349844fe3f
  bone-dice-shake    a3a0f117-7ff6-49be-9269-3bab1c306c9b
  dead-crystal       8bff9f1b-fc60-407a-bf0a-e5e322628d1f
"""
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
from scipy.signal import butter, sosfilt

SR = 44100
ROOT = Path(__file__).resolve().parents[2]
SFX = ROOT / "Hexbound/Hexbound/Resources/Audio/SFX"
SRC = Path(__file__).resolve().parent / "src"


def load(name):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(SRC / f"{name}.flac"), "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).astype(np.float64)


def band(x, lo=None, hi=None):
    if lo:
        x = sosfilt(butter(2, lo, "hp", fs=SR, output="sos"), x)
    if hi:
        x = sosfilt(butter(2, hi, "lp", fs=SR, output="sos"), x)
    return x


def cut(x, at, length):
    """From 4 ms before the hit, peak at 1."""
    i = int((at - 0.004) * SR)
    y = x[i:i + int(length * SR)].copy()
    y[:44] *= np.linspace(0, 1, 44)
    n = int(length * SR * 0.35)
    y[-n:] *= np.linspace(1, 0, n) ** 2
    return y / np.abs(y).max()


def mix(length, layers):
    out = np.zeros(int(length * SR))
    for x, at, db in layers:
        i = int(at * SR)
        n = min(len(x), len(out) - i)
        out[i:i + n] += x[:n] * 10 ** (db / 20)
    return out


def save(x, name, rms_db, drive=1.6, peak_db=-2.0):
    """Same RMS for every take of a sound; tanh holds the peak of a dry knock."""
    x = x / np.abs(x).max()
    lo, hi = 0.05, 60.0
    for _ in range(40):
        g = (lo * hi) ** 0.5
        y = np.tanh(x * g * drive) / drive
        y = y * min(1, 10 ** (peak_db / 20) / np.abs(y).max())
        lo, hi = (g, hi) if 20 * np.log10(np.sqrt((y ** 2).mean())) < rms_db else (lo, g)
    wav = Path(tempfile.mkdtemp()) / f"{name}.wav"
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-",
                    "-ac", "2", "-c:a", "pcm_s16le", str(wav)], input=y.astype(np.float32).tobytes(), check=True)
    subprocess.run([sys.executable, str(ROOT / "scripts/encode_audio_alac.py"), str(wav)], check=True)
    shutil.copyfile(wav.with_suffix(".caf"), SFX / f"{name}.caf")


oak, leather, rattle, crystal = (load(n) for n in
                                 ("bone-die-oak", "stone-die-leather", "bone-dice-shake", "dead-crystal"))

# A die lands: the wood under it, and one dry tick of bone on top.
ticks = band(rattle, 1500, 7000)
hits = [(oak, 1.736, 2.589), (oak, 4.091, 2.878), (leather, 1.437, 3.462), (leather, 4.639, 3.612)]
for n, (src, at, tick) in enumerate(hits, 1):
    take = mix(0.24, [(cut(band(src, 220), at, 0.24), 0, 0), (cut(ticks, tick, 0.05), 0.001, -11)])
    save(take, "dice_hit" + (f"_{n}" if n > 1 else ""), -24)

# Dice in the hand: bone on bone, a little of the knock under it for weight.
dull = band(rattle, 500, 6500)
for n, (at, knock) in enumerate([(2.589, 1.736), (3.168, 5.862), (1.990, 4.091)], 1):
    take = mix(0.36, [(cut(dull, at, 0.36), 0, 0),
                      (cut(band(oak, 250), knock, 0.10), 0.02, -9),
                      (cut(band(oak, 250), knock, 0.10), 0.17, -12)])
    save(take, "dice_shake" + (f"_{n}" if n > 1 else ""), -26)


def glass(root, seconds=0.16):
    """A crystal with no light in it: uneven partials, gone almost at once."""
    t = np.arange(int(seconds * SR)) / SR
    partials = [(1, 1, 38), (1.58, 0.6, 52), (2.41, 0.45, 70), (3.77, 0.25, 95)]
    return sum(a * np.sin(2 * np.pi * root * r * t) * np.exp(-d * t) for r, a, d in partials) / 2


# Not enough Focus: two knocks on a dead crystal, the second lower.
body = band(crystal, 380)
save(mix(0.42, [(cut(body, 1.197, 0.18), 0, 0), (glass(1180), 0.004, -5),
                (cut(ticks, 2.878, 0.04), 0.002, -12),
                (cut(body, 1.886, 0.24), 0.13, 0), (glass(860), 0.134, -4),
                (cut(ticks, 3.612, 0.04), 0.132, -12)]), "focus_empty", -19)
