#!/usr/bin/env python3
"""Lift a speaker's shipped lines into the band a phone speaker can play.

Grothmund (Caspian) sat at -16 LUFS like everybody else, and nobody could hear
him on the phone (Art, 2026-12-26: «скелета вообще не слышно»). His voice kept
nearly all of its energy at 60-100 Hz, the fundamental; everything above
300 Hz lay 30 dB under it. A loudness meter counts that hum, an iPhone speaker
does not play it, so on the phone he was about 14 dB under the Arena Master.

The raw takes are not kept, so this works on the shipped .m4a: the hum goes
down, the cut at 3.4 kHz that the old cellar chain made is undone, and the line
is brought back to -16 LUFS, which now is the level of the speech itself.

  python3 scripts/npc_voice/retone_shipped.py tavern

New takes get the same sound from `process_audio.py` (CELLAR). The gate that
keeps this from coming back is the SPEECH BAND rule of `scripts/check_audio_levels.py`.
"""
import os, re, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
NPC = os.path.join(HERE, "../../Hexbound/Hexbound/Resources/Audio/NPC")
# Two 2-pole high-passes: about -19 dB at his 77 Hz fundamental, -3.5 dB at the
# second harmonic, so the ear still hears a deep voice. Then the presence back.
RETONE = ("highpass=f=130:p=2,highpass=f=130:p=2,"
          "equalizer=f=3400:t=q:w=1.4:g=3,equalizer=f=1800:t=q:w=1.0:g=2")
TARGET_LUFS = -16.0
# What a phone speaker plays, and how far under the whole line it may sit. A line
# still deeper than that after RETONE (a growled take) gets a low shelf for the rest.
SPEECH_BAND = "highpass=f=300,highpass=f=300"
MAX_UNDER_DB = 6.0


def loudness(path, before=""):
    said = subprocess.run(["ffmpeg", "-hide_banner", "-i", path, "-af", before + "ebur128=peak=true", "-f", "null", "-"],
                          capture_output=True, text=True).stderr
    return (float(re.findall(r"I:\s+(-?[\d.]+) LUFS", said)[-1]),
            float(re.findall(r"Peak:\s+(-?[\d.]+|-inf) dBFS", said)[-1]))


def main(speaker):
    files = sorted(f for f in os.listdir(NPC) if f.startswith(f"npc_{speaker}_") and f.endswith(".m4a"))
    with tempfile.TemporaryDirectory() as tmp:
        for name in files:
            shipped = os.path.join(NPC, name)
            toned = os.path.join(tmp, name[:-4] + ".wav")
            chain = RETONE
            for _ in range(3):
                subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", shipped, "-af", chain,
                                "-ac", "1", "-ar", "44100", toned], check=True)
                under = loudness(toned)[0] - loudness(toned, SPEECH_BAND + ",")[0]
                if under <= MAX_UNDER_DB + 0.5: break
                chain += f",lowshelf=f=250:g={MAX_UNDER_DB - under:.1f}"
            gain = TARGET_LUFS - loudness(toned)[0]
            out = os.path.join(tmp, name)
            # AAC overshoots the limiter on some lines: those get a lower ceiling.
            for ceiling in (0.84, 0.75, 0.67, 0.6, 0.53, 0.47):
                subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", toned, "-af",
                                f"volume={gain:.2f}dB,alimiter=limit={ceiling}:level=false:attack=2:release=60",
                                "-ac", "1", "-ar", "44100", "-c:a", "aac", "-b:a", "96k", out], check=True)
                if loudness(out)[1] <= -1.05: break
            os.replace(out, shipped)
            print(f"{name}  {gain:+.1f} dB")
    print(f"{len(files)} lines of {speaker} retoned")


if __name__ == "__main__":
    main(sys.argv[1])
