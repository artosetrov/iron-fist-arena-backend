#!/usr/bin/env python3
"""The tavern's rat: three squeaks (Art, 2026-12-30: "really squeaks, and does not talk").

    python3 scripts/sfx/rat_squeak.py     # needs ffmpeg

Higgsfield Mirelo takes 521848a6 (v0) and 63d92e20 (v1, v3), cut to one squeak each
(scripts/sfx/src/rat-squeak-N.flac). The city's rat answers with the same ones: its lines in
`Resources/Audio/NPC` (`npc_rat_*`) are these squeaks one after another.
"""
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SFX = ROOT / "Hexbound/Hexbound/Resources/Audio/SFX"
SRC = Path(__file__).resolve().parent / "src"
LEVEL = -21


def rms(path):
    text = subprocess.run(["ffmpeg", "-nostdin", "-hide_banner", "-i", str(path), "-af", "volumedetect", "-f", "null", "-"],
                          capture_output=True, text=True).stderr
    return float(re.search(r"mean_volume: (-?[\d.]+)", text)[1])


tmp = Path(tempfile.mkdtemp())
for n in (1, 2, 3):
    take = SRC / f"rat-squeak-{n}.flac"
    wav = tmp / ("rat_squeak.wav" if n == 1 else f"rat_squeak_{n}.wav")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(take), "-af",
                    f"volume={LEVEL - rms(take)}dB,alimiter=limit=0.78:level=false", "-ac", "1", "-ar", "44100",
                    "-c:a", "pcm_s16le", str(wav)], check=True)
    subprocess.run([sys.executable, str(ROOT / "scripts/encode_audio_alac.py"), str(wav)], check=True)
    shutil.copyfile(wav.with_suffix(".caf"), SFX / f"{wav.stem}.caf")
    print(wav.stem, f"{rms(wav):.1f} dB RMS")
