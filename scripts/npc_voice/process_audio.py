#!/usr/bin/env python3
"""Turn raw TTS mp3s into the shipped NPC voice-over.

Input : a JSON bundle {line_id: base64 mp3} (how the files were pulled from
        the Higgsfield CDN), or a folder of <line_id>.mp3 files.
Output: Hexbound/Hexbound/Resources/Audio/NPC/<line_id>.m4a + manifest.

Per-speaker treatment: male voices are pitched down and warmed (the art
direction is grimdark; the stock TTS voices read too clean), every line is
set to -16 LUFS so NPCs sit at the same level, mono AAC 64k.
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
         # the narrator. The rat's lines are squeaks, recorded as such.
         "narrator": 0, "digger": 0, "knight": 0, "cultist": -2, "butcher": -5, "doctor": 0, "thief": 0, "rat": 0,
         # Those who drink on the tavern's balcony (2026-12-30).
         "skeleton": 0, "orc": -3, "wolf": -4, "smoker": 0}
# Grotmund is Holden since 2026-12-26: low and dry, and heard on a phone. Caspian before him
# kept nearly all his level at a 77 Hz fundamental that a phone speaker does not play (Art:
# «скелета вообще не слышно»). No pitch-down; the rumble off, and the short cellar echo he had.
CELLAR = "highpass=f=80,lowpass=f=9000,aecho=0.9:0.6:31|53:0.12|0.07"
WARM = "equalizer=f=140:t=q:w=1.2:g=3,equalizer=f=3200:t=q:w=1.5:g=-2,lowpass=f=10000"

# What a phone speaker plays, and how far under the whole line a speaker's speech may sit
# before a low shelf takes the rest. Only for the voices named here: the others keep their sound.
SPEECH_BAND = "highpass=f=300,highpass=f=300,"
SPEECH_UNDER_DB = {"tavern": 6.0, "mine": 11.0}
TARGET_LUFS = -16.0


def loudness(path, before=""):
    """(integrated LUFS or None for a clip too short to have one, true peak dBFS)."""
    said = subprocess.run(["ffmpeg", "-hide_banner", "-i", path, "-af", before + "ebur128=peak=true", "-f", "null", "-"],
                          capture_output=True, text=True).stderr
    lufs = re.findall(r"I:\s+(-?[\d.]+) LUFS", said)
    peak = re.findall(r"Peak:\s+(-?[\d.]+|-inf) dBFS", said)
    return (float(lufs[-1]) if lufs and float(lufs[-1]) > -70 else None,
            float(peak[-1]) if peak and peak[-1] != "-inf" else -99.0)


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
            speaker = catalog[lid]["speaker"]
            st = PITCH[speaker]
            chain = []
            if st:
                chain.append(f"rubberband=pitch={2 ** (st / 12):.5f}:formant=preserved")
                if st < 0: chain.append(WARM)
            if speaker == "tavern":
                chain.append(CELLAR)
            if speaker == "skeleton":
                chain.append("aecho=0.9:0.7:17|29:0.3|0.18")  # an empty chest
            chain.append("silenceremove=start_periods=1:start_threshold=-50dB")
            chain.append("aresample=44100")
            toned = os.path.join(tmp, lid + ".wav")
            for _ in range(3):
                subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", raw, "-af", ",".join(chain),
                                "-ac", "1", "-ar", "44100", toned], check=True)
                lufs = loudness(toned)[0]
                speech = loudness(toned, SPEECH_BAND)[0]
                limit = SPEECH_UNDER_DB.get(speaker)
                if limit is None or lufs is None or speech is None or lufs - speech <= limit + 0.5: break
                chain.append(f"lowshelf=f=250:g={limit - (lufs - speech):.1f}")
            # The level is measured and set, not left to one-pass loudnorm: on a line of a second
            # or two that landed anywhere from -19 to -16 LUFS. A clip too short to measure keeps loudnorm.
            level = f"volume={TARGET_LUFS - lufs:.2f}dB" if lufs is not None else "loudnorm=I=-16:TP=-1.5:LRA=11"
            out = os.path.join(OUT, lid + ".m4a")
            # AAC overshoots the limiter on some lines: those get a lower ceiling,
            # to stay under check_audio_levels' -1 dBFS.
            for ceiling in (0.84, 0.75, 0.67, 0.6, 0.53, 0.47):
                subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", toned, "-af",
                                f"{level},alimiter=limit={ceiling}:level=false",
                                "-ac", "1", "-ar", "44100", "-c:a", "aac", "-b:a", "64k", out], check=True)
                if loudness(out)[1] <= -1.05: break
    manifest = {}
    for o in catalog.values():
        if os.path.exists(os.path.join(OUT, o["id"] + ".m4a")):
            manifest[o["key"]] = o["id"] + ".m4a"
    json.dump(manifest, open(os.path.join(OUT, "npc_voice_manifest.json"), "w"), indent=0, sort_keys=True)
    print(f"{len(manifest)} lines voiced, {len(missing)} missing: {missing[:5]}")

if __name__ == "__main__":
    main(sys.argv[1])
