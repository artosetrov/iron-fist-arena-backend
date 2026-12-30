#!/usr/bin/env python3
"""The chase past the city gate, as it is seen: `gate_chase_right.caf`, `gate_chase_left.caf`.

usage: gate_chase.py            (from anywhere; needs numpy and ffmpeg)

The goblin's bare feet, his torch, the beast's paws and its growl, each panned to where
it is on the screen and louder the nearer it is to the middle. The steps fall on the
frames where a foot lands, so the numbers below are `GateRunner`'s and `GateBeast`'s:
change them there and run this again. `left` is `right` with its channels swapped.

Sources in `src/`: Mirelo SFX 2 (Higgsfield) jobs
  gate_torch.flac   ab0a2f72-81ee-43e3-a3f2-d619ab58b686
  gate_feet.flac    55b134a5-8242-488c-8fb2-47ba23ad1a6f
  gate_gallop.flac  7f2ba550-7280-49f8-94f0-37d35e736685
and the game's own `amb_torch_crackle`, `body_thud`, `creature_growl`.
"""
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
AUDIO = HERE.parent.parent / "Hexbound/Hexbound/Resources/Audio"
RATE = 44100

SPEED, LEAD, GAP = 260, 400, 120
RUNNER, RUNNER_STRIDE = 162, 110
BEAST, BEAST_STRIDE = 392, 190
WIDTH = 440
SECONDS = (WIDTH + LEAD + RUNNER + GAP + BEAST) / SPEED


def load(path):
    raw = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", str(path), "-ac", "1", "-ar", str(RATE),
                          "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).astype(np.float64)


def band(x, low, high):
    f = np.fft.rfft(x)
    hz = np.fft.rfftfreq(len(x), 1 / RATE)
    f *= 1 / np.sqrt(1 + (low / np.maximum(hz, 1)) ** 4) / np.sqrt(1 + (hz / high) ** 4)
    return np.fft.irfft(f, len(x))


def slower(x, by):
    return np.interp(np.arange(0, len(x) - 1, by), np.arange(len(x)), x)


def cut(x, at, seconds, fade=0.04):
    piece = x[int(at * RATE):int((at + seconds) * RATE)].copy()
    n = int(fade * RATE)
    piece[-n:] *= np.linspace(1, 0, n)
    piece[:60] *= np.linspace(0, 1, 60)
    return piece / np.abs(piece).max()


total = int(SECONDS * RATE)
time = np.arange(total) / RATE


def add(track, piece, at):
    start = int(at * RATE)
    if 0 <= start < len(track):
        piece = piece[: len(track) - start]
        track[start:start + len(piece)] += piece


def placed(track, x):
    """In stereo: where it is, and how near."""
    side = np.clip((x / WIDTH * 2 - 1) * 0.85, -0.95, 0.95)
    away = np.maximum(0, np.abs(x - WIDTH / 2) - WIDTH / 2)
    near = 1 / (1 + (away / 130) ** 2) * (1 - 0.25 * np.minimum(1, np.abs(x - WIDTH / 2) / (WIDTH / 2)))
    angle = (side + 1) * np.pi / 4
    return np.stack([track * near * np.cos(angle), track * near * np.sin(angle)])


rng = np.random.default_rng(7)
way = time * SPEED
runner_x = way - LEAD - RUNNER / 2
beast_x = runner_x - RUNNER / 2 - GAP - BEAST * 0.35

# His feet: a bare slap wherever the first frame of a step comes round.
feet = band(load(HERE / "src/gate_feet.flac"), 180, 12000)
slaps = [cut(feet, at - 0.03, 0.2) for at in (1.27, 1.49, 1.76, 2.03, 2.33, 2.63, 3.0, 3.25, 3.51)]
steps = np.zeros(total)
for n in range(int(SECONDS * SPEED / RUNNER_STRIDE) + 1):
    add(steps, slaps[n % len(slaps)] * rng.uniform(0.8, 1), n * RUNNER_STRIDE / SPEED)

# His torch: the roar of the flame, lifted out of the low end a phone cannot play.
flame = load(HERE / "src/gate_torch.flac")[int(1.3 * RATE):int(4.9 * RATE)]
flame = np.concatenate([flame, flame[::-1]])[:total]
flame = np.pad(flame, (0, total - len(flame)))
level = np.sqrt(np.convolve(flame ** 2, np.ones(8820) / 8820, "same")) + 1e-3
flame = np.tanh(band(flame / level, 160, 7000) * 1.6)
flame *= 0.8 + 0.2 * np.sin(2 * np.pi * time * SPEED / RUNNER_STRIDE)
crackle = band(load(AUDIO / "Ambient/amb_torch_crackle.caf"), 500, 14000)[:total]
torch = 0.5 * flame / np.abs(flame).max() + 0.6 * crackle / np.abs(crackle).max()

# The beast: hind hands on the first frame of a gallop, front hands on the fourth.
gallop = load(HERE / "src/gate_gallop.flac")
thud = load(AUDIO / "SFX/body_thud.caf")
blows = [np.tanh(1.8 * cut(band(gallop, 70, 9000), at, 0.3, 0.12)) for at in (0.03, 0.73, 1.65, 2.08, 2.36)]
heavy = np.tanh(2.2 * cut(slower(thud, 0.72), 0, 0.5, 0.2))
paws = np.zeros(total)
for n in range(int(SECONDS * SPEED / BEAST_STRIDE) + 1):
    for frame, force in ((0, 0.8), (3, 1)):
        at = (n + frame / 6) * BEAST_STRIDE / SPEED
        for late, share in ((0, 1), (0.085, 0.7)):  # one hand, then the other
            add(paws, blows[rng.integers(len(blows))] * 0.6 * force * share, at + late)
            add(paws, heavy * 0.7 * force * share, at + late)
growl = load(AUDIO / "SFX/creature_growl.caf")
voice = np.zeros(total)
add(voice, growl / np.abs(growl).max(), (LEAD + RUNNER + GAP) / SPEED - 0.15)

mix = (placed(steps, runner_x) * 1.4 + placed(torch, runner_x + RUNNER * 0.42) * 0.7
       + placed(paws, beast_x) * 0.5 + placed(voice, beast_x + BEAST * 0.3) * 0.7)
n = int(0.12 * RATE)
mix[:, :n] *= np.linspace(0, 1, n)
mix[:, -n:] *= np.linspace(1, 0, n)
mix = np.tanh(mix / np.abs(mix).max() * 1.7)
mix *= 0.79 / np.abs(mix).max()
for name, sound in (("right", mix), ("left", mix[::-1])):
    wav = Path(tempfile.mkdtemp()) / f"gate_chase_{name}.wav"
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(RATE), "-ac", "2", "-i", "-",
                    "-c:a", "pcm_s16le", str(wav)], input=sound.T.astype(np.float32).tobytes(), check=True)
    subprocess.run([sys.executable, str(HERE.parent / "encode_audio_alac.py"), str(wav)], check=True)
    shutil.copyfile(wav.with_suffix(".caf"), AUDIO / f"SFX/gate_chase_{name}.caf")
for name, track in (("feet", steps), ("torch", torch), ("paws", paws), ("voice", voice)):
    print(name, "rms %.3f" % np.sqrt(np.mean(track ** 2)))
half = [np.sqrt(np.mean(mix[c].reshape(-1)[int(a * total):int(b * total)] ** 2)) for a, b in ((.2, .5), (.7, 1)) for c in (0, 1)]
print("%.2f s, left/right early %.3f/%.3f late %.3f/%.3f" % (SECONDS, *half))
