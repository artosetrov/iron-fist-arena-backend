#!/usr/bin/env python3
"""Cut victory_horn.caf, the sound of the victory emblem (`VictoryEmblem.swift`).

    python3 scripts/sfx/victory_horn.py     # needs ffmpeg

The mix (scripts/sfx/src/victory-horn.mp3; what is in it and the jobs:
docs/08_prompts/VICTORY_EMBLEM_PROMPTS.md) is timed to the emblem: the swords land
at 0.56 and 0.69, the banner at 1.00, the dice at 1.96 and 2.13. It runs 8 s; the
screen leaves sooner, so the tail is faded before the result's own fanfare.
"""
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
LENGTH, FADE = 4.7, 1.3

wav = Path(tempfile.mkdtemp()) / "victory_horn.wav"
subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(ROOT / "scripts/sfx/src/victory-horn.mp3"),
                "-af", f"atrim=0:{LENGTH},afade=t=out:st={LENGTH - FADE}:d={FADE},volume=-1dB",
                "-ar", "44100", "-ac", "2", "-c:a", "pcm_s16le", str(wav)], check=True)
subprocess.run([sys.executable, str(ROOT / "scripts/encode_audio_alac.py"), str(wav)], check=True)
shutil.copyfile(wav.with_suffix(".caf"), ROOT / "Hexbound/Hexbound/Resources/Audio/SFX/victory_horn.caf")
