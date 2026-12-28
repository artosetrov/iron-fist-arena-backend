#!/usr/bin/env python3
"""Mix titan_roar.caf and its second take: He Who Remembers, touched on the title (`TitleStage.roar`).

    python3 scripts/sfx/titan_roar.py     # needs ffmpeg

Three Mirelo takes (scripts/sfx/src/titan-roar-*.flac; the jobs:
docs/08_prompts/TITLE_SCENE_PROMPTS.md). A bellow, with a torn shriek over it. His jaw
is open from the touch to 1.4 s and shut by 2 (`TitleScene.roarLength`); the echo
outlives it. Most of a roar is bass a phone does not play, so the bass is cut and the
throat (0.5-3 kHz) lifted: that is what is heard.
"""
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SRC, OUT = ROOT / "scripts/sfx/src", ROOT / "Hexbound/Hexbound/Resources/Audio/SFX"
LENGTH = 2.9
# name: (bellow, starts at, its pitch), (the shriek's pitch, level)
TAKES = {
    "titan_roar": (("titan-roar-bellow", 0.0, 0.92), (0.94, 0.7)),
    "titan_roar_2": (("titan-roar-bellow-2", 0.18, 0.96), (0.80, 0.8)),
}


def pitched(rate: float) -> str:
    return f"aresample=44100,asetrate={round(44100 * rate)},aresample=44100"


with tempfile.TemporaryDirectory() as tmp:
    for name, ((bellow, start, low), (high, level)) in TAKES.items():
        wav = Path(tmp) / f"{name}.wav"
        mix = (
            f"[0]atrim=start={start},asetpts=PTS-STARTPTS,{pitched(low)}[b];"
            f"[1]{pitched(high)},highpass=f=220,volume={level},afade=t=out:st=1.4:d=0.8[s];"
            f"[b][s]amix=inputs=2:duration=first:normalize=0,"
            f"highpass=f=70,equalizer=f=110:t=q:w=0.8:g=-5,equalizer=f=1300:t=q:w=0.7:g=5,"
            f"acompressor=threshold=-20dB:ratio=4:attack=3:release=120:makeup=2,"
            f"aecho=0.9:0.8:90|170:0.22|0.14,"
            f"atrim=0:{LENGTH},afade=t=in:d=0.008,afade=t=out:st=1.9:d={LENGTH - 1.9}"
        )
        # Two passes: measured, then set to one level, so the takes match.
        def run(tail: str, *out: str) -> str:
            return subprocess.run(
                ["ffmpeg", "-hide_banner", "-nostats", "-y", "-i", str(SRC / f"{bellow}.flac"),
                 "-i", str(SRC / "titan-roar-shriek.flac"), "-filter_complex", mix + tail, *out],
                capture_output=True, text=True, check=True).stderr
        measured = run(",ebur128", "-f", "null", "-")
        lufs = float(measured.rsplit("I:", 1)[1].split("LUFS")[0])
        run(f",volume={-13.5 - lufs}dB,alimiter=limit=0.8:level=0:attack=2:release=60",
            "-ar", "44100", "-ac", "2", "-c:a", "pcm_s16le", str(wav))
        subprocess.run([sys.executable, str(ROOT / "scripts/encode_audio_alac.py"), str(wav)], check=True)
        shutil.copyfile(wav.with_suffix(".caf"), OUT / f"{name}.caf")
