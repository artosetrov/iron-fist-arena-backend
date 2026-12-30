#!/usr/bin/env python3
"""level_audio.py — the sounds of the live duel's hall, levelled for the app.

The four takes were made for the prototype "Skargath: ожидание живого соперника"
(2026-12-29; Higgsfield `mirelo_text_to_sfx_2`):

  wall_knock   a blow on the wall from behind      5e405f61-478a-40a5-92da-b27f5077cbc9
  wall_smash   the wall bursts into the cellar     8b03f0f6-1684-44e8-9b9f-90d144a7eafa
  wall_roar    He Who Remembers roars              1bf1997c-4a39-4af9-a21c-938bc53af36d
  wall_spit    he chokes and spits the rival out   8e9d9de2-c26e-4e18-b466-263566c1d178

This script takes them as the prototype carries them (`a/wall_*.mp3`), sets each
to its loudness among the game's effects (a knock as loud as a blow on the
board, the roar a little under the title's `titan_roar`), keeps the true peak
under -1.8 dBFS with a soft limiter, and writes ALAC in CAF, 44.1 kHz stereo,
with the packet table `scripts/encode_audio_alac.py` knows how to fix.

usage: python3 scripts/live_hall/level_audio.py <folder with the prototype's a/ files>
Needs ffmpeg. Then: python3 scripts/check_audio_levels.py
"""
from __future__ import annotations

import re
import subprocess
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(REPO / "scripts"))
from encode_audio_alac import fix_pakt, frame_count  # noqa: E402

OUT = REPO / "Hexbound/Hexbound/Resources/Audio/SFX"
# Integrated loudness of each, LUFS, as it comes out.
TARGETS = {"wall_knock": -20.0, "wall_smash": -16.0, "wall_roar": -13.5, "wall_spit": -19.0}


def measure(path: Path) -> tuple[float, float]:
    """Integrated loudness (LUFS) and true peak (dBFS)."""
    log = subprocess.run(
        ["ffmpeg", "-nostdin", "-hide_banner", "-nostats", "-i", str(path),
         "-af", "ebur128=peak=true", "-f", "null", "-"],
        capture_output=True, text=True, check=True,
    ).stderr
    loud = re.findall(r"I:\s+(-?[\d.]+) LUFS", log)
    peak = re.findall(r"Peak:\s+(-?[\d.]+) dBFS", log)
    return float(loud[-1]), float(peak[-1])


def level(src: Path, dst: Path, target: float) -> None:
    before, peak = measure(src)
    gain = target - before
    # The limiter takes loudness with the peaks: ask for more until what comes out is what was asked.
    for _ in range(5):
        subprocess.run(
            ["ffmpeg", "-nostdin", "-hide_banner", "-loglevel", "error", "-y", "-i", str(src),
             "-af", f"volume={gain:.2f}dB,alimiter=limit=0.79:level=false:attack=2:release=40",
             "-ar", "44100", "-ac", "2", "-c:a", "alac", "-f", "caf", str(dst)],
            check=True,
        )
        after, after_peak = measure(dst)
        if abs(after - target) <= 0.3:
            break
        gain += target - after
    fix_pakt(dst, frame_count(dst))
    print(f"{dst.name}: {before:.1f} LUFS, peak {peak:.1f}  ->  {after:.1f} LUFS, peak {after_peak:.1f}"
          f"  (gain {gain:+.1f} dB)")


def main(argv: list[str]) -> int:
    if len(argv) != 1:
        print(__doc__)
        return 2
    src = Path(argv[0])
    for name, target in TARGETS.items():
        level(src / f"{name}.mp3", OUT / f"{name}.caf", target)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
