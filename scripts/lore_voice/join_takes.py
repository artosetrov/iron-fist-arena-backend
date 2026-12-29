#!/usr/bin/env python3
"""A page out of two single-voice takes: the narrator's page, a breath, the quote in its owner's voice.

usage: join_takes.py <page.mp3> <quote.mp3> <owner voice id> <out.wav>

`elevenlabs_v4` reads both in one take. `text2speech_v2` (variant `elevenlabs`) costs a third less but has
one voice a take. The owner is toned as in the game (`scripts/npc_voice/process_audio.py`), and each part
is set to -16 LUFS first, so a deep voice does not sink under the narrator.
"""
import re, subprocess, sys

# semitones, by voice id
PITCH = {"1ad38ba4-9cc4-4f2f-9fde-b0fefdf67ae5": -2,    # Kazzar
         "d9d5c263-f84e-4752-97b5-3750fcc6fd2f": -1,    # Old Umber
         "66469f5a-10db-586a-bab1-72f6ee66ba69": -2.5,  # Hargrim
         "d603a8cd-3fe1-55e0-9245-617a2589131e": -2,    # Thorgul
         "ca12fd00-218c-5198-b10c-7d36e768c12c": -5,    # the Butcher
         "43173c95-3ec8-446a-a162-6504332c578b": -5}    # He Who Remembers
ECHO = {"43173c95-3ec8-446a-a162-6504332c578b": "aecho=0.8:0.7:90|170:0.25|0.15"}
BREATH = 0.8


def lufs(path, chain):
    said = subprocess.run(["ffmpeg", "-hide_banner", "-i", path, "-af", chain + ",ebur128", "-f", "null", "-"],
                          capture_output=True, text=True).stderr
    return float(re.findall(r"I:\s+(-?[\d.]+) LUFS", said)[-1])


def main(page, quote, voice, out):
    trim = "silenceremove=start_periods=1:start_threshold=-50dB,aresample=44100"
    st = PITCH.get(voice)
    tone = ",".join(x for x in [f"rubberband=pitch={2 ** (st / 12):.5f}:formant=preserved" if st else "",
                                ECHO.get(voice, ""), trim] if x)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", page, "-i", quote, "-filter_complex",
                    f"[0:a]{trim},volume={-16 - lufs(page, trim):.2f}dB,apad=pad_dur={BREATH}[a];"
                    f"[1:a]{tone},volume={-16 - lufs(quote, tone):.2f}dB[b];[a][b]concat=n=2:v=0:a=1,alimiter=limit=0.84:level=false[o]",
                    "-map", "[o]", "-ac", "1", "-ar", "44100", out], check=True)


if __name__ == "__main__":
    main(*sys.argv[1:5])
