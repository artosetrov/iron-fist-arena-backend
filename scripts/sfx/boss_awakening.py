#!/usr/bin/env python3
"""The three blows of a new boss awakening (`BossAwakeningOverlay`, 2026-12-24).

    python3 scripts/sfx/boss_awakening.py

Mixed from sounds the game already ships, slowed down so they weigh more:
`boss_seal_hit` (it rams the seal, a chain snaps), `boss_seal_burst` (wax, oil,
the fire going out), `boss_land` (it drops into the pit). Writes the .caf files;
new names still have to be added to the Xcode project by hand.
"""
import shutil, subprocess, sys, tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SFX = ROOT / "Hexbound/Hexbound/Resources/Audio/SFX"

# sound -> length (s), integrated loudness (LUFS), layers: (source, speed, gain, delay s)
MIX = {
    "boss_seal_hit": (0.9, -17, [("body_thud", 0.5, 1.6, 0), ("war_drums", 0.5, 1.5, 0), ("hit_critical_2", 0.55, 0.8, 0),
                                 ("finale_crack", 1.3, 0.7, 0), ("chain_rattle", 0.8, 3, 0.04), ("chain_rattle", 1.1, 2, 0.2)]),
    "boss_seal_burst": (1.6, -16, [("finale_crack", 0.6, 1.4, 0), ("rock_crumble", 1.1, 1, 0), ("dragon_breath", 1.2, 0.9, 0),
                                   ("body_thud", 0.4, 1.8, 0.02), ("torch_ignite", 0.55, 0.7, 0.05), ("chain_rattle", 0.6, 2.5, 0.4)]),
    "boss_land": (2.2, -16, [("body_thud", 0.45, 2, 0), ("rock_crumble", 0.75, 1, 0), ("war_drums", 0.4, 2, 0),
                             ("torch_ignite", 0.8, 0.7, 0.1)]),
}

for name, (length, lufs, layers) in MIX.items():
    inputs, chains = [], []
    for i, (source, speed, gain, delay) in enumerate(layers):
        inputs += ["-i", str(SFX / f"{source}.caf")]
        chains.append(f"[{i}]asetrate={round(44100 * speed)},aresample=44100,aformat=channel_layouts=stereo,"
                      f"volume={gain},adelay={round(delay * 1000)}:all=1[l{i}]")
    mix = (";".join(chains) + ";" + "".join(f"[l{i}]" for i in range(len(layers)))
           + f"amix=inputs={len(layers)}:normalize=0:duration=longest,apad,atrim=0:{length},"
           + f"afade=t=out:st={length - 0.35}:d=0.35,loudnorm=I={lufs}:TP=-2:LRA=7,aresample=44100")
    wav = Path(tempfile.mkdtemp()) / f"{name}.wav"
    subprocess.run(["ffmpeg", "-v", "error", "-y", *inputs, "-filter_complex", mix, "-c:a", "pcm_s16le", str(wav)], check=True)
    subprocess.run([sys.executable, str(ROOT / "scripts/encode_audio_alac.py"), str(wav)], check=True)
    shutil.copyfile(wav.with_suffix(".caf"), SFX / f"{name}.caf")
