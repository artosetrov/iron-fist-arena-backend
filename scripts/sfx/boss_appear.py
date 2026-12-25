#!/usr/bin/env python3
"""A boss shows himself: `dungeon_boss_appear` (2026-12-25).

    python3 scripts/sfx/boss_appear.py            # writes the .caf the app ships
    python3 scripts/sfx/boss_appear.py beast out.wav    # another take, to listen to

It used to be a nine second brass blast, heard at nearly every boss of all ten
dungeons (Art: the trumpets are maddening). Now it is a blow, chains and a growl,
mixed from sounds the game already ships. No notes in it on purpose: the worlds
play it at speeds from 0.55 to 1.4, and a tune would give that away.
The blow is at 0 s, so it lands with the picture.
"""
import shutil, subprocess, sys, tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SFX = ROOT / "Hexbound/Hexbound/Resources/Audio/SFX"
LUFS = -18.4  # as the old one, and as its takes _2 and _3

# take -> length (s), layers: (source, speed, gain, delay s, low-pass Hz)
TAKES = {
    "beast": (3.6, [("body_thud", 0.4, 2.0, 0, 6000), ("rock_crumble", 0.6, 0.9, 0.03, 7000),
                    ("dragon_breath", 0.55, 1.1, 0.25, 2600), ("dragon_roar", 0.6, 0.45, 0.1, 1100),
                    ("debris_settle", 0.8, 0.9, 1.1, 9000)]),
    "chains": (3.2, [("body_thud", 0.4, 2.0, 0, 6000), ("wood_splinter", 0.45, 0.8, 0.02, 5000),
                     ("chain_rattle", 0.55, 2.6, 0.2, 7000), ("creature_growl", 0.6, 1.0, 0.5, 1800),
                     ("debris_settle", 0.7, 0.8, 0.9, 9000)]),
}


def mix(take: str, out: Path) -> None:
    length, layers = TAKES[take]
    inputs, chains = [], []
    for i, (source, speed, gain, delay, top) in enumerate(layers):
        inputs += ["-i", str(SFX / f"{source}.caf")]
        chains.append(f"[{i}]asetrate={round(44100 * speed)},aresample=44100,aformat=channel_layouts=stereo,"
                      f"lowpass=f={top},volume={gain},adelay={round(delay * 1000)}:all=1[l{i}]")
    graph = (";".join(chains) + ";" + "".join(f"[l{i}]" for i in range(len(layers)))
             + f"amix=inputs={len(layers)}:normalize=0:duration=longest,highpass=f=28,apad,atrim=0:{length},"
             + f"afade=t=out:st={length - 1}:d=1,loudnorm=I={LUFS}:TP=-2:LRA=7,aresample=44100")
    subprocess.run(["ffmpeg", "-v", "error", "-y", *inputs, "-filter_complex", graph, "-c:a", "pcm_s16le", str(out)], check=True)


if len(sys.argv) == 3:
    mix(sys.argv[1], Path(sys.argv[2]))
else:
    wav = Path(tempfile.mkdtemp()) / "dungeon_boss_appear.wav"
    mix("chains", wav)  # Art picked it by ear, 2026-12-25
    subprocess.run([sys.executable, str(ROOT / "scripts/encode_audio_alac.py"), str(wav)], check=True)
    shutil.copyfile(wav.with_suffix(".caf"), SFX / "dungeon_boss_appear.caf")
