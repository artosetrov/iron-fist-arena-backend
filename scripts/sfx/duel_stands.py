#!/usr/bin/env python3
"""Cut the sounds of the duel's stands: what the crowd throws after a crit, and its
short cheer and boo at every blow.

    python3 scripts/sfx/duel_stands.py     # needs ffmpeg

Art, 2026-12-25: the greens must not sound "like iron blades", so nothing here is
metal and the highs are cut. Higgsfield Mirelo SFX 2 takes (scripts/sfx/src):

  veg-splat-1  b85faed3-80b8-4aad-8b75-a8927d8ca673
  veg-splat-2  cb271fd9-0024-46b1-ad79-cfffe00f357b
  veg-thud     590d48e8-208b-4d14-9455-b5fe82506c67, plus the leaves of
  veg-leaves   b6f9f465-2a8a-4ef9-b4a3-a858a21f36c6 (a bare thud is too low for a phone)
  veg-bone     34ff7413-543f-4219-a5f5-1e95070f1bcd
  veg-toss     f2673aa9-24e0-4927-8ddc-55654268e0a7

The cheer and the boo are the first second and a half of crowd_cheer / crowd_boo.
"""
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SFX = ROOT / "Hexbound/Hexbound/Resources/Audio/SFX"
SRC = Path(__file__).resolve().parent / "src"
# name -> (take, starts at, seconds, fade out, filter, loudness as RMS dB)
CUTS = {
    "veg_splat": (SRC / "veg-splat-1.flac", 0.02, 0.40, 0.08, "lowpass=f=6500", -20),
    "veg_splat_2": (SRC / "veg-splat-2.flac", 0.04, 0.55, 0.12, "lowpass=f=6500", -25),
    "veg_bone": (SRC / "veg-bone.flac", 0.825, 0.17, 0.05, "lowpass=f=5000", -21),
    "veg_toss": (SRC / "veg-toss.flac", 0.13, 0.25, 0.08, "lowpass=f=1800", -30),
    "stands_cheer": (SFX / "crowd_cheer.caf", 0, 1.5, 0.7, "anull", -25),
    "stands_boo": (SFX / "crowd_boo.caf", 0, 1.5, 0.7, "anull", -25),
}


def ff(*args):
    subprocess.run(["ffmpeg", "-v", "error", "-y", *map(str, args)], check=True)


def rms(path):
    text = subprocess.run(["ffmpeg", "-nostdin", "-hide_banner", "-i", str(path), "-af", "volumedetect", "-f", "null", "-"],
                          capture_output=True, text=True).stderr
    return float(text.split("mean_volume:")[1].split("dB")[0])


def finish(raw, name, level):
    wav = tmp / f"{name}.wav"
    ff("-i", raw, "-af", f"volume={level - rms(raw)}dB,aresample=176400,"
       "alimiter=limit=0.78:level=false:attack=0.5:release=40,aresample=44100", "-c:a", "pcm_s16le", wav)
    subprocess.run([sys.executable, str(ROOT / "scripts/encode_audio_alac.py"), str(wav)], check=True)
    shutil.copyfile(wav.with_suffix(".caf"), SFX / f"{name}.caf")
    print(name, f"{rms(wav):.1f} dB RMS")


tmp = Path(tempfile.mkdtemp())
for name, (take, start, length, fade, tone, level) in CUTS.items():
    raw = tmp / "raw.wav"
    ff("-ss", start, "-i", take, "-af", f"{tone},atrim=0:{length},afade=t=out:st={length - fade}:d={fade}",
       "-ac", 1, "-ar", 44100, "-c:a", "pcm_s16le", raw)
    finish(raw, name, level)

raw = tmp / "raw.wav"
ff("-i", SRC / "veg-thud.flac", "-ss", 0.345, "-i", SRC / "veg-leaves.flac", "-filter_complex",
   "[0]atrim=0:0.3[a];[1]highpass=f=250,lowpass=f=2600,atrim=0:0.3,volume=0.75[b];"
   "[a][b]amix=inputs=2:normalize=0,afade=t=out:st=0.24:d=0.06", "-ac", 1, "-ar", 44100, "-c:a", "pcm_s16le", raw)
finish(raw, "veg_thud", -19)
