#!/usr/bin/env python3
"""Mix the duel finale's two sounds from takes already in the game.

    python3 scripts/sfx/finale_shatter.py     # needs ffmpeg, numpy, scipy

finale_crack.caf: the loser's card splits along its seams (0.53 s, 0.62 -> 1.15).
finale_burst.caf: it bursts; stone and metal first, then the pieces come down.
Weight sits above 500 Hz, which is what a phone speaker carries.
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


def load(name, start=0.0, length=None):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(SFX / f"{name}.caf"), "-ac", "2", "-ar", str(SR),
                          "-f", "f32le", "-"], capture_output=True, check=True).stdout
    x = np.frombuffer(raw, np.float32).reshape(-1, 2).astype(np.float64)[int(start * SR):]
    return x[: int(length * SR)] if length else x


def highpass(x, hz):
    return sosfilt(butter(2, hz, "hp", fs=SR, output="sos"), x, axis=0)


def pitch(x, ratio):
    """>1 = lower and longer."""
    at = np.arange(0, len(x) - 1, 1 / ratio)
    return np.stack([np.interp(at, np.arange(len(x)), x[:, c]) for c in range(2)], axis=1)


def mix(seconds, layers):
    out = np.zeros((int(seconds * SR), 2))
    for x, at, peak_db in layers:
        x = x / (np.abs(x).max() + 1e-9) * 10 ** (peak_db / 20)
        i = int(at * SR)
        n = min(len(x), len(out) - i)
        out[i:i + n] += x[:n]
    return out


def finish(x, name, drive, fade, ceiling_db):
    x = np.tanh(x * drive)
    n = int(fade * SR)
    x[-n:] *= np.linspace(1, 0, n)[:, None] ** 2
    x *= 10 ** (ceiling_db / 20) / np.abs(x).max()
    wav = Path(tempfile.mkdtemp()) / f"{name}.wav"
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-",
                    "-c:a", "pcm_s16le", str(wav)], input=x.astype(np.float32).tobytes(), check=True)
    # The repo's encoder writes the true frame count (see its docstring).
    subprocess.run([sys.executable, str(ROOT / "scripts/encode_audio_alac.py"), str(wav)], check=True)
    shutil.copyfile(wav.with_suffix(".caf"), SFX / f"{name}.caf")


crack = mix(0.55, [
    (highpass(load("bone_crunch"), 250), 0.00, -7),
    (highpass(load("frost_crackle"), 700), 0.02, -10),
    (load("pickaxe_hit"), 0.16, -9),
    (highpass(load("wood_splinter", 0.18), 300), 0.27, -5),
    (load("pickaxe_hit_3"), 0.40, -5),
])
finish(crack, "finale_crack", 1.3, 0.05, -2.5)

burst = mix(2.0, [
    (load("hit_critical_2", 0.09), 0.00, -2),
    (highpass(load("rock_crumble"), 180), 0.00, -2),
    (load("wood_splinter_2", 0.08), 0.00, -3),
    (load("body_thud"), 0.00, -5),
    (pitch(load("chain_break", 0.10), 1.25), 0.02, -7),
    (highpass(load("rock_crumble_2"), 400), 0.12, -9),
    (load("debris_settle"), 0.45, -9),
    (load("teeth_clatter"), 0.80, -13),
    (load("debris_settle"), 1.05, -14),
])
# The hit stays on top, the rubble falls away under the fanfare.
t = np.arange(len(burst)) / SR
burst *= np.interp(t, [0, 0.35, 0.9, 1.5, 2.0], [1, 0.8, 0.42, 0.2, 0.08])[:, None]
finish(burst, "finale_burst", 1.9, 0.3, -2.0)
