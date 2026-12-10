#!/usr/bin/env python3
"""Encode audio to lossless ALAC in a CAF container, the format the app ships.

    python3 scripts/encode_audio_alac.py Hexbound/Hexbound/Resources/Audio/SFX/new_sound.wav

writes `new_sound.caf` next to the source (the source is left alone; delete it
and add the .caf to the Xcode project yourself). ALAC is lossless: the decoded
samples are identical to the WAV, at roughly half the size.

Why not plain `ffmpeg -c:a alac out.caf`: ffmpeg writes the CAF packet table
(`pakt`) with the frame count rounded up to a whole 4096-frame packet and a
remainder of 0. Apple's decoder trusts that table, so every clip would gain up
to ~90 ms of trailing silence and every ambient loop a gap at the seam.
`fix_pakt` rewrites the table with the true frame count.

`encode()` and `fix_pakt()` are also used by normalize_audio.py.
"""
from __future__ import annotations

import struct
import subprocess
import sys
from pathlib import Path


def frame_count(path: Path) -> int:
    """Frames per channel that actually decode (not the container's figure)."""
    probe = subprocess.run(
        ["ffprobe", "-v", "error", "-select_streams", "a:0",
         "-show_entries", "stream=channels", "-of", "default=nw=1:nk=1", str(path)],
        capture_output=True, text=True, check=True,
    ).stdout.split()
    channels = int(probe[0])
    pcm = subprocess.run(
        ["ffmpeg", "-nostdin", "-v", "error", "-i", str(path), "-f", "s16le", "-"],
        capture_output=True, check=True,
    ).stdout
    return len(pcm) // (2 * channels)


def fix_pakt(path: Path, frames: int) -> None:
    """Set the CAF packet table's valid-frame count to `frames`."""
    data = bytearray(path.read_bytes())
    if data[:4] != b"caff":
        raise ValueError(f"{path}: not a CAF file")
    i = 8
    while i + 12 <= len(data):
        kind = bytes(data[i:i + 4])
        size = struct.unpack(">q", data[i + 4:i + 12])[0]
        if kind == b"pakt":
            packets, valid, priming, remainder = struct.unpack(">qqii", data[i + 12:i + 36])
            total = valid + priming + remainder
            if frames > total:
                raise ValueError(f"{path}: {frames} frames > {total} in packets")
            struct.pack_into(">qqii", data, i + 12, packets, frames, 0, total - frames)
            with open(path, "wb") as dst:   # truncate in place: the mount refuses rename
                dst.write(data)
            return
        if size < 0:
            break
        i += 12 + size
    raise ValueError(f"{path}: no pakt chunk")


def encode(src: Path, dst: Path, extra_args: list[str] | None = None) -> None:
    """Encode `src` (any format ffmpeg reads) to ALAC CAF at `dst`."""
    subprocess.run(
        ["ffmpeg", "-nostdin", "-hide_banner", "-loglevel", "error", "-y",
         "-i", str(src), *(extra_args or []), "-c:a", "alac", "-f", "caf", str(dst)],
        check=True, capture_output=True,
    )
    fix_pakt(dst, frame_count(src))  # a gain filter never changes the length


def main(argv: list[str]) -> int:
    if not argv:
        print(__doc__)
        return 2
    for name in argv:
        src = Path(name)
        dst = src.with_suffix(".caf")
        if dst == src:
            raise SystemExit(f"{src}: already .caf")
        encode(src, dst)
        print(f"{src} -> {dst} ({src.stat().st_size // 1024} KB -> {dst.stat().st_size // 1024} KB)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
