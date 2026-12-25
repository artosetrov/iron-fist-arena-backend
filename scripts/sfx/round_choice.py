#!/usr/bin/env python3
"""Cut the sounds of the round's choice window: the last three seconds of the
clock, the end of the turn and the goblin who hangs on a broken guard die.

    python3 scripts/sfx/round_choice.py     # needs ffmpeg

Art, 2026-12-25: "the last 3 seconds in digits, with a countdown sound"; the
goblin has to "jerk and snort" when he is tapped. Higgsfield Mirelo takes
(scripts/sfx/src):

  count-drum       86bc2178-6456-44bb-b896-d79cdbb9dd40
  turn-over        01b37551-99d2-481f-8c86-2cda47d77fdd
  goblin-snort-1   42ccfee1-6da9-4772-988b-ada7d52b98be
  goblin-snort-2   acfe707a-4b64-4fe0-9674-dc7588f8143c
"""
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SFX = ROOT / "Hexbound/Hexbound/Resources/Audio/SFX"
SRC = Path(__file__).resolve().parent / "src"
# name -> (take, seconds, fade out, loudness as RMS dB)
CUTS = {
    "count_drum": ("count-drum", 0.9, 0.25, -20),
    "turn_over": ("turn-over", 1.6, 0.5, -20),
    "goblin_snort": ("goblin-snort-1", 0.75, 0.15, -21),
    "goblin_snort_2": ("goblin-snort-2", 0.75, 0.15, -21),
}
TRIM = "silenceremove=start_periods=1:start_threshold=-38dB"


def rms(path):
    text = subprocess.run(["ffmpeg", "-nostdin", "-hide_banner", "-i", str(path), "-af", "volumedetect", "-f", "null", "-"],
                          capture_output=True, text=True).stderr
    return float(text.split("mean_volume:")[1].split("dB")[0])


tmp = Path(tempfile.mkdtemp())
for name, (take, length, fade, level) in CUTS.items():
    raw, wav = tmp / "raw.wav", tmp / f"{name}.wav"
    cut = f"{TRIM},atrim=0:{length},apad=whole_dur={length},afade=t=out:st={length - fade}:d={fade}"
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(SRC / f"{take}.flac"), "-af", cut,
                    "-ac", "1", "-ar", "44100", "-c:a", "pcm_s16le", str(raw)], check=True)
    gain = level - rms(raw)
    # The limiter eats a knock's first spike, never the level under it.
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(raw), "-af",
                    f"volume={gain}dB,aresample=176400,alimiter=limit=0.78:level=false:attack=0.5:release=40,aresample=44100",
                    "-c:a", "pcm_s16le", str(wav)], check=True)
    subprocess.run([sys.executable, str(ROOT / "scripts/encode_audio_alac.py"), str(wav)], check=True)
    shutil.copyfile(wav.with_suffix(".caf"), SFX / f"{name}.caf")
    print(name, f"{rms(wav):.1f} dB RMS")
