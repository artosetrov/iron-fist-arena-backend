#!/usr/bin/env python3
"""Mix defeat_knell.caf, the sound of the defeat emblem (`DefeatEmblem.swift`), from takes already in the game.

    python3 scripts/sfx/defeat_knell.py     # needs ffmpeg, numpy, scipy

One file from the knell to the last nail, so that it cannot drift from the picture: the
emblem's beats are this mix's beats (`DefeatEmblem.swords`, `hit`, `diceLand`, `DefeatCoffin`).
The horn is the victory's own, played ever slower: it runs out of breath. From the lid on
(3.5 s) whatever still sounds outside is heard through the planks.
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
LENGTH, SHUT = 4.6, 3.5


def load(name, start=0.0, length=None):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(SFX / f"{name}.caf"), "-ac", "2", "-ar", str(SR),
                          "-f", "f32le", "-"], capture_output=True, check=True).stdout
    x = np.frombuffer(raw, np.float32).reshape(-1, 2).astype(np.float64)[int(start * SR):]
    return x[: int(length * SR)] if length else x


def highpass(x, hz):
    return sosfilt(butter(2, hz, "hp", fs=SR, output="sos"), x, axis=0)


def lowpass(x, hz, order=2):
    return sosfilt(butter(order, hz, "lp", fs=SR, output="sos"), x, axis=0)


def pitch(x, ratio):
    """>1 = lower and longer."""
    at = np.arange(0, len(x) - 1, 1 / ratio)
    return np.stack([np.interp(at, np.arange(len(x)), x[:, c]) for c in range(2)], axis=1)


def sagging(x, lead, seconds, first=0.84, last=0.42, over=3.6):
    """Played ever slower, from `first` of its speed down to `last`."""
    t = np.arange(int(seconds * SR)) / SR
    speed = first - (first - last) * np.clip(t / over, 0, 1) ** 1.3
    at = lead * SR + np.cumsum(speed)
    at = at[at < len(x) - 1]
    return np.stack([np.interp(at, np.arange(len(x)), x[:, c]) for c in range(2)], axis=1)


def mix(seconds, layers):
    out = np.zeros((int(seconds * SR), 2))
    for x, at, peak_db in layers:
        x = x / (np.abs(x).max() + 1e-9) * 10 ** (peak_db / 20)
        i = int(at * SR)
        n = min(len(x), len(out) - i)
        out[i:i + n] += x[:n]
    return out


# The horn's own slam is 1.0 s into it; begun 0.195 s in and slowed, it meets the banner at 1.0 s.
horn = lowpass(sagging(load("victory_horn"), 0.195, 4.4), 2600)
fade = int(1.1 * SR)
horn[-fade:] *= np.linspace(1, 0, fade)[:, None] ** 1.5

# What sounds in the open: the knell, the arms coming down, the crowd and what it throws.
outside = mix(LENGTH, [
    (horn, 0.00, -3),
    (pitch(load("gong_hit"), 1.6), 0.00, -5),
    (pitch(load("anvil_strike"), 1.3), 0.56, -14),
    (pitch(load("anvil_strike"), 1.3), 0.69, -12),
    (load("body_thud"), 1.00, -4),
    (load("chain_rattle"), 1.00, -9),
    (load("stands_boo"), 1.08, -11),
    (load("veg_splat"), 1.56, -9),
    (load("veg_thud"), 1.82, -10),
    (load("dice_hit"), 1.96, -10),
    (load("veg_splat_2"), 2.10, -9),
    (load("dice_hit_2"), 2.13, -10),
    (highpass(load("bone_crunch"), 250), 2.22, -10),
    (load("veg_bone"), 2.36, -10),
    (highpass(load("bone_crunch"), 250), 2.39, -10),
    (load("veg_splat"), 2.68, -10),
    (load("door_creak", 0, 0.7), 2.72, -9),
    (load("stands_boo"), 2.90, -12),
    (load("swing_whoosh"), 3.30, -12),
    (load("veg_splat_2"), 3.34, -7),
    (load("crowd_boo", 0, 1.3), 3.45, -8),
])
# The lid: from here the open is behind the planks.
t = np.arange(len(outside)) / SR
behind = np.clip((t - SHUT) / 0.05, 0, 1)[:, None]
outside = outside * (1 - behind) + lowpass(outside, 420, 4) * 2.2 * behind

# What sounds in the box: the lid coming down on it, and four nails.
inside = mix(LENGTH, [
    (load("chest_close"), 3.50, -3),
    (load("body_thud"), 3.50, -4),
    (load("footstep_wood"), 3.66, -5), (pitch(load("anvil_strike"), 1.2), 3.66, -13),
    (load("footstep_wood_2"), 3.82, -5), (pitch(load("anvil_strike"), 1.2), 3.82, -13),
    (load("footstep_wood_3"), 3.98, -5), (pitch(load("anvil_strike"), 1.2), 3.98, -13),
    (load("wall_knock", 0, 0.45), 4.14, -3), (pitch(load("anvil_strike"), 1.2), 4.14, -11),
])

x = np.tanh((outside + inside) * 0.7)
n = int(0.25 * SR)
x[-n:] *= np.linspace(1, 0, n)[:, None] ** 2
x *= 10 ** (-2.3 / 20) / np.abs(x).max()
wav = Path(tempfile.mkdtemp()) / "defeat_knell.wav"
subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-",
                "-c:a", "pcm_s16le", str(wav)], input=x.astype(np.float32).tobytes(), check=True)
# The repo's encoder writes the true frame count (see its docstring).
subprocess.run([sys.executable, str(ROOT / "scripts/encode_audio_alac.py"), str(wav)], check=True)
shutil.copyfile(wav.with_suffix(".caf"), SFX / "defeat_knell.caf")
