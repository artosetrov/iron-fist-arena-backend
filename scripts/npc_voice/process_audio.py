#!/usr/bin/env python3
"""Turn raw TTS mp3s into the shipped NPC voice-over.

Input : a JSON bundle {line_id: base64 mp3} (how the files were pulled from
        the Higgsfield CDN), or a folder of <line_id>.mp3 files.
Output: Hexbound/Hexbound/Resources/Audio/NPC/<line_id>.m4a + manifest.

Per-speaker treatment: male voices are pitched down and warmed (the art
direction is grimdark; the stock TTS voices read too clean), every line is
loudness-normalized to -16 LUFS so NPCs sit at the same level, mono AAC 64k.
"""
import base64, json, os, re, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "../../Hexbound/Hexbound/Resources/Audio/NPC")
# semitones; 0 = untouched. Dungeon Guide (Grady, 2026-12-21) ships raw: the
# pitch-down made his old take sound synthetic (Art: "слишком ai"). Female voices and Finch (a quick trickster) stay lighter.
PITCH = {"tavern": 0, "arena": -2, "merchant": 0, "sage": -1, "smith": -2.5, "dungeon": 0,
         "mine": -2, "herald": -1, "chronicler": 0, "finch": -0.5,
         "healer": 0, "medic": 0, "fortuna": 0, "scavenger": 0,
         # The city's residents and the narrator speak raw; the cultist is lowered away from
         # the narrator, the rat is small.
         "narrator": 0, "digger": 0, "knight": 0, "cultist": -2, "butcher": -5, "doctor": 0, "thief": 0, "rat": 2.5}
# Grothmund (Caspian, 2026-12-25): already low, so no pitch-down, and a short cellar echo.
# 2026-12-26: his raw voice keeps nearly all its level at the 77 Hz fundamental, which a
# phone speaker does not play (Art: «скелета вообще не слышно»). The high-passes take the
# hum down about 19 dB before loudnorm, so -16 LUFS is the speech, not the hum.
CELLAR = ("highpass=f=130:p=2,highpass=f=130:p=2,equalizer=f=1800:t=q:w=1.0:g=2,lowpass=f=9000,"
          "aecho=0.9:0.6:31|53:0.12|0.07")
WARM = "equalizer=f=140:t=q:w=1.2:g=3,equalizer=f=3200:t=q:w=1.5:g=-2,lowpass=f=10000"

def true_peak(path):
    said = subprocess.run(["ffmpeg", "-hide_banner", "-i", path, "-af", "ebur128=peak=true", "-f", "null", "-"],
                          capture_output=True, text=True).stderr
    return float(re.findall(r"Peak:\s+(-?[\d.]+|-inf) dBFS", said)[-1])


def main(src):
    catalog = {o["id"]: o for o in json.load(open(os.path.join(HERE, "catalog.json")))}
    if src.endswith(".json"):
        blobs = {k: base64.b64decode(v) for k, v in json.load(open(src)).items()}
    else:
        blobs = {f[:-4]: open(os.path.join(src, f), "rb").read() for f in os.listdir(src) if f.endswith(".mp3")}
    os.makedirs(OUT, exist_ok=True)
    missing = sorted(set(catalog) - set(blobs))
    with tempfile.TemporaryDirectory() as tmp:
        for lid, data in sorted(blobs.items()):
            if lid not in catalog:
                print("skip unknown", lid); continue
            raw = os.path.join(tmp, lid + ".mp3"); open(raw, "wb").write(data)
            st = PITCH[catalog[lid]["speaker"]]
            chain = []
            if st:
                chain.append(f"rubberband=pitch={2 ** (st / 12):.5f}:formant=preserved")
                if st < 0: chain.append(WARM)
            if catalog[lid]["speaker"] == "tavern":
                chain.append(CELLAR)
            chain.append("loudnorm=I=-16:TP=-1.5:LRA=11")
            chain.append("silenceremove=start_periods=1:start_threshold=-50dB")
            # AAC overshoots the loudnorm ceiling: keep under check_audio_levels' -1 dBFS.
            chain.append("aresample=44100,alimiter=limit=0.63:level=false")
            out = os.path.join(OUT, lid + ".m4a")
            # The encoder still pokes through the limiter on some lines: turn those down.
            for trim in (0, -1, -2, -3):
                subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", raw, "-af", ",".join(chain + [f"volume={trim}dB"]),
                                "-ac", "1", "-ar", "44100", "-c:a", "aac", "-b:a", "64k", out], check=True)
                if true_peak(out) <= -1.05: break
    manifest = {}
    for o in catalog.values():
        if os.path.exists(os.path.join(OUT, o["id"] + ".m4a")):
            manifest[o["key"]] = o["id"] + ".m4a"
    json.dump(manifest, open(os.path.join(OUT, "npc_voice_manifest.json"), "w"), indent=0, sort_keys=True)
    print(f"{len(manifest)} lines voiced, {len(missing)} missing: {missing[:5]}")

if __name__ == "__main__":
    main(sys.argv[1])
