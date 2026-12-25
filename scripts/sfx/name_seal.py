#!/usr/bin/env python3
"""The Chronicler writes a hero's name down and seals it (2026-12-25).

    python3 scripts/sfx/name_seal.py

Writes `quill_scratch.caf` and `wax_stamp.caf` into Resources/Audio/SFX. Built
from noise and the game's own `body_thud` and `scroll_unfurl`; no samples from
outside. They replaced `seal_stamp` there, which is the achievements' fanfare.
"""
import subprocess, sys
from pathlib import Path
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfilt

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))
from encode_audio_alac import encode  # noqa: E402
SFX = ROOT / "Hexbound/Hexbound/Resources/Audio/SFX"
SR = 44100
rng = np.random.default_rng(7)


def band(x, lo, hi):
    return sosfilt(butter(3, [lo, hi], "bandpass", fs=SR, output="sos"), x)


def load(name):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(SFX / f"{name}.caf"), "-ac", "1", "-ar", str(SR),
                          "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).astype(float)


def save(name, x, peak):
    x = x / np.abs(x).max() * peak
    fade = int(0.02 * SR)
    x[-fade:] *= np.linspace(1, 0, fade)
    wav = SFX / f"{name}.wav"
    wavfile.write(wav, SR, (x * 32767).astype(np.int16))
    encode(wav, SFX / f"{name}.caf")
    wav.unlink()


def quill():
    n = int(0.82 * SR)
    out = np.zeros(n)
    at = 0.01
    while at < 0.74:                      # strokes of a nib, down harder than up
        d = rng.uniform(0.045, 0.10)
        m = int(d * SR)
        i = int(at * SR)
        m = min(m, n - i)
        t = np.linspace(0, 1, m)
        grit = 1 + 0.6 * np.sign(np.sin(2 * np.pi * rng.uniform(160, 260) * t * d))
        lo = rng.uniform(1700, 2600)
        out[i:i + m] += band(rng.standard_normal(m), lo, lo * 2.6) * np.sin(np.pi * t) ** 0.7 * grit * rng.uniform(0.5, 1)
        at += d + rng.uniform(0.012, 0.05)
    return out


def stamp():
    n = int(0.75 * SR)
    t = np.arange(n) / SR
    out = np.zeros(n)
    # The seal lands on the table through the parchment…
    out += 0.9 * np.sin(2 * np.pi * (62 * t + 2.2 * (1 - np.exp(-t * 32)))) * np.exp(-t * 15)
    thud = load("body_thud")[:n]
    out[:len(thud)] += 0.7 * thud / np.abs(thud).max()
    knock = band(rng.standard_normal(n), 350, 1100) * np.exp(-t * 70)
    out += 0.5 * knock / np.abs(knock).max()
    # …the soft wax gives under it, and the paper settles.
    wax = band(rng.standard_normal(n), 180, 700) * np.exp(-((t - 0.13) / 0.05) ** 2)
    out += 0.28 * wax / np.abs(wax).max()
    paper = load("scroll_unfurl")[int(0.55 * SR):int(0.80 * SR)]
    i = int(0.20 * SR)
    out[i:i + len(paper)] += 0.16 * paper / np.abs(paper).max()
    return out


if __name__ == "__main__":
    save("quill_scratch", quill(), 0.30)
    save("wax_stamp", stamp(), 0.70)
