#!/usr/bin/env python3
"""A heavy iron stamp comes down on stone (2026-12-25).

    python3 scripts/sfx/stamp_slam.py

Writes `stamp_slam.caf` into Resources/Audio/SFX from the game's own `body_thud`,
`anvil_strike` and `debris_settle`. It lands with a boss's name, with SLAIN and
with the hero at the gate, where the achievements' brass fanfare (`seal_stamp`)
used to play.
"""
import numpy as np
from scipy.signal import butter, sosfilt

from name_seal import SR, load, save


def unit(x):
    return x / np.abs(x).max()


def slam():
    n = int(1.3 * SR)
    t = np.arange(n) / SR
    out = np.sin(2 * np.pi * (46 * t + 2.8 * (1 - np.exp(-t * 26)))) * np.exp(-t * 8)
    thud = unit(load("body_thud"))[:n]
    out[:len(thud)] += 0.9 * thud
    # The iron, dulled and short: a weight, not a bell.
    iron = load("anvil_strike")[:int(0.45 * SR)]
    iron = unit(sosfilt(butter(2, 1500, "low", fs=SR, output="sos"), iron))
    out[:len(iron)] += 0.4 * iron * np.exp(-np.arange(len(iron)) / SR * 11)
    # Grit off the stone.
    grit = unit(load("debris_settle"))[:n - int(0.09 * SR)]
    i = int(0.09 * SR)
    out[i:i + len(grit)] += 0.32 * grit * np.exp(-np.arange(len(grit)) / SR * 2.5)
    return np.tanh(out * 1.1)


if __name__ == "__main__":
    save("stamp_slam", slam(), 0.80)
