#!/usr/bin/env python3
"""The voices of the heroes: what they shout in a duel (`HeroShouts.swift`), ten throats, two languages.

    python3 scripts/npc_voice/hero_shouts.py            # every line in both languages, recorded by both sexes?
    … hero_shouts.py requests ru 0 [voice[:3,17]…]      # what to ask of the speech model for way 0, 1, 2 or 3, as JSON
    … hero_shouts.py words <folder>                     # which word stands where in the takes (needs faster-whisper)
    … hero_shouts.py clips <folder>                     # every line out of every take
    … hero_shouts.py moods <folder>                     # how angry each of them sounds (needs torch, transformers)
    … hero_shouts.py forge <folder> [voice…]            # the angriest clear one of each line into the game's files
    … hero_shouts.py index                              # what there is goes into the manifest, what nobody says away

A take is one voice saying its race's lines in one language one way. Ways 0 and 1 (`how`) are for all lines, 2 for those
that still sound glad, 3 for those nobody understands. `elevenlabs_v4`, the words in capitals, stability 0, a turn of
dialogue for each line, about 8.5 credits a whole take. It is saved as `<voice>_<language>_<way>.mp3` (`orcf_ru_0.mp3`). A
take of some lines only (`orcf:3,17`) needs their numbers beside it: `orcf_ru_2.lines`, "3,17".

Rage is measured, not guessed: the first recordings (2026-12-30) were loud and sounded glad, and Art turned them down.
`moods` asks a model of emotion (audeering's wav2vec2, trained on MSP-Podcast) how pleasant a voice is, 0…1: those had
0.37 on the average, the trial he liked about 0.15. `forge` goes down a line's takes from the least pleasant until a
speech model understands one after the throat of its race, and files that: `shout_<voice>_<hash>[_ru].m4a` in
`Resources/Audio/NPC`. What it took and why stands in the folder's `chosen/<voice>.json`.

A changed line loses its recording (its key is its English words): ask for that line alone, three ways, and go through
the steps. Every step skips what is done and stops by itself after MINUTES (an environment variable), to be started again;
`forge` may run for several voices at once.
"""
import hashlib, json, os, re, subprocess, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))
APP = os.path.join(HERE, "../../Hexbound/Hexbound")
SWIFT = os.path.join(APP, "Views/Combat/Dice/HeroShouts.swift")
OUT = os.path.join(APP, "Resources/Audio/NPC")
MANIFEST = os.path.join(OUT, "hero_shouts_manifest.json")
LANGUAGES = ("en", "ru")

# One voice, one hero: none of these speaks for anybody else in the game (README.md, Cast).
# Picked by Claude on measurements (2026-12-30): the sex a listener hears after the throat, how much hate there is in
# the voice, how clear the Russian is. Roxie, the human woman of the first recordings, could not be made to hate.
CAST = {
    "humanm": ("Callan", "d8061b90-ff25-5882-8384-7a6a28806f30"),
    "humanf": ("Marisol", "75e72cd5-011b-4130-a474-e8b1ab341f04"),
    "orcm": ("Orion", "ed69c516-92d2-4b30-a967-617737a342e5"),
    "orcf": ("Zelda", "b7aaea29-0c88-5925-90c0-8f66754cda53"),
    "skeletonm": ("Arthur", "30fc8796-ceb6-4a66-b3a7-4a145ef7f346"),
    "skeletonf": ("Mabel", "fa64fba4-ad02-405e-99d0-1f085d87c706"),
    "demonm": ("Alexey", "7c2133e5-68ab-511f-9aed-9a67664382b1"),
    "demonf": ("Sloane", "b57b22a0-f287-405b-bc82-6f08f5e6bb1f"),
    "dogfolkm": ("Bram", "549ff70a-3ee7-4f04-a4d9-89a24fab7709"),
    "dogfolkf": ("Skye", "1fb253b8-928b-4d29-a349-f242a71eaddf"),
}
RACES = ["human", "orc", "skeleton", "demon", "dogfolk"]
MOMENTS = ["strike", "crit", "hurt", "guarded", "ahead", "behind", "won", "fallen"]
# How it is said, way by way. The model reads this, it does not speak it.
HOW = {
    "human": "vicious, hoarse, snarling", "orc": "guttural, hateful war roar", "skeleton": "cold, hateful, rasping shriek",
    "demon": "deep, cruel, hateful roar", "dogfolk": "feral, slavering snarl, roaring",
}


def how(race, moment, language, take):
    if take == 0: return "furious, hoarse, spitting the words"
    if take == 1 and moment == "fallen": return "dying, choking, hoarse, hateful"
    if take == 1: return "murderous rage, screaming" if language == "ru" else "disgusted, vicious, shouting"
    return HOW[race] if take == 2 else "furious, hoarse, every word clear"


TARGET_LUFS = -16.0      # as every voice of the game
LONGEST_PAUSE = 0.18     # between two cries: a beat, not a silence
# A shout in the middle of a blow has no time: up to a sixth quicker than the model said it, never slower.
PACE = dict(start=0.35, letter=0.062, slowest=1.0, quickest=1.18)
CLEAR = 0.85             # the share of its letters a listener must get back


# ---------------------------------------------------------------- the lines

LINE = re.compile(r'HeroShout\("((?:[^"\\]|\\.)*)", "((?:[^"\\]|\\.)*)"(, flesh: true)?\)')


def lines():
    """{race: {moment: [(English, Russian, needs flesh)]}}, as they stand in the app."""
    source = open(SWIFT, encoding="utf-8").read()
    books, chunks = {}, re.split(r"private static let (\w+): Book = \[", source)[1:]
    for name, body in zip(chunks[::2], chunks[1::2]):
        race = {"beastfolk": "dogfolk"}.get(name, name)
        parts = re.split(r"\n        \.(\w+): \[", body)[1:]
        books[race] = {moment: [(en, ru, bool(flesh)) for en, ru, flesh in LINE.findall(text)]
                       for moment, text in zip(parts[::2], parts[1::2])}
    return books


def race_of(voice):
    return voice[:-1]


def key(voice, english, language="en"):
    """Must match `NPCVoice.key` for the words `HeroVoice.asks(for:)` gives."""
    base = "".join(c for c in (voice + english).lower() if c.isascii() and c.isalnum())
    return base if language == "en" else f"{language}:{base}"


def file_name(voice, english, language):
    name = f"shout_{voice}_{hashlib.sha1(key(voice, english).encode()).hexdigest()[:8]}"
    return name + ("" if language == "en" else "_" + language) + ".m4a"


def said(race, language):
    """The race's lines in the order of a take: [(moment, English, the words said)]."""
    book = lines()[race]
    return [(m, en, en if language == "en" else ru) for m in MOMENTS for en, ru, _ in book[m]]


# ---------------------------------------------------------------- asking for takes

def requests(language, take, voices):
    out = []
    for index, wanted in enumerate(voices, 1):
        voice, _, some = wanted.partition(":")
        race = race_of(voice); script = said(race, language)
        those = [int(n) for n in some.split(",")] if some else range(len(script))
        turns = [{"text": f"[{how(race, script[n][0], language, take)}] {script[n][2].upper()}", "voice_type": "preset",
                  "voice_id": CAST[voice][1]} for n in those]
        out.append({"index": index, "params": {"model": "elevenlabs_v4", "use_case": "character", "stability": 0,
                                               "prompt": f"{voice}_{language}_{take}", "dialogue": turns}})
    return {"requests": out}


# ---------------------------------------------------------------- listening

STARTED = time.time()


def out_of_time():
    return time.time() - STARTED > float(os.environ.get("MINUTES", "1e9")) * 60


_ear = None


def ear():
    global _ear
    if _ear is None:
        from faster_whisper import WhisperModel
        _ear = WhisperModel("small", device="cpu", compute_type="int8", cpu_threads=int(os.environ.get("THREADS", "0")))
    return _ear


def words(folder):
    for name in sorted(os.listdir(folder)):
        take, target = TAKE.fullmatch(name), os.path.join(folder, name[:-4] + ".json")
        if not take or os.path.exists(target): continue
        if out_of_time(): return print("out of time")
        heard, _ = ear().transcribe(os.path.join(folder, name), language=take[2], word_timestamps=True, beam_size=5,
                                    condition_on_previous_text=False)
        found = [(round(w.start, 3), round(w.end, 3), w.word.strip()) for part in heard for w in part.words]
        json.dump(found, open(target, "w"), ensure_ascii=False)
        print(name, len(found), "words", flush=True)


def understood(path, text, language):
    """What a listener makes of a finished shout, and how much of it is right, 0…1."""
    heard, _ = ear().transcribe(path, language=language, beam_size=5, condition_on_previous_text=False)
    heard = " ".join(part.text.strip() for part in heard)
    whole = lambda t: "".join(plain(w) for w in t.split())
    return round(alike(whole(text), whole(heard)), 2), heard


# ---------------------------------------------------------------- cutting

TAKE = re.compile(r"([a-z]+)_(en|ru)_(\d)\.mp3")


def plain(word):
    return re.sub(r"[^0-9a-zа-я]", "", word.lower().replace("ё", "е"))


def alike(a, b):
    """0…1 by letters."""
    if not a or not b: return 0.0
    row = list(range(len(b) + 1))
    for i, x in enumerate(a, 1):
        last, row[0] = row[0], i
        for j, y in enumerate(b, 1):
            last, row[j] = row[j], min(row[j] + 1, row[j - 1] + 1, last + (x != y))
    return 1 - row[-1] / max(len(a), len(b))


def spans(script, heard):
    """Where each line of the script stands in the take: [(start, end, share of its words found, was the last one
    found, where the first one ends)]."""
    want = [(i, plain(w)) for i, (_, _, text) in enumerate(script) for w in text.split() if plain(w)]
    got = [(a, b, plain(w)) for a, b, w in heard if plain(w)]
    n, m, skip = len(want), len(got), -0.35
    best = [[0.0] * (m + 1) for _ in range(n + 1)]
    for i in range(1, n + 1): best[i][0] = i * skip
    for j in range(1, m + 1): best[0][j] = j * skip
    score = [[alike(w, g[2]) * 2 - 0.8 for g in got] for _, w in want]
    for i in range(1, n + 1):
        for j in range(1, m + 1):
            best[i][j] = max(best[i - 1][j - 1] + score[i - 1][j - 1], best[i - 1][j] + skip, best[i][j - 1] + skip)
    pairs, i, j = {}, n, m
    while i and j:
        if abs(best[i][j] - best[i - 1][j - 1] - score[i - 1][j - 1]) < 1e-9: pairs[i - 1] = j - 1; i -= 1; j -= 1
        elif abs(best[i][j] - best[i - 1][j] - skip) < 1e-9: i -= 1
        else: j -= 1
    out = []
    for line in range(len(script)):
        mine = [k for k, (owner, _) in enumerate(want) if owner == line]
        met = [got[pairs[k]] for k in mine if k in pairs]
        out.append((met[0][0], met[-1][1], len(met) / len(mine), mine[-1] in pairs, met[0][1]) if met else None)
    return out


def samples(path, rate=44100):
    import numpy as np
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", "1", "-ar", str(rate), "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).copy()


def loudness_track(x, rate=44100, step=0.01):
    import numpy as np
    n = int(rate * step)
    frames = x[: len(x) // n * n].reshape(-1, n)
    return 20 * np.log10(np.sqrt((frames ** 2).mean(1)) + 1e-7)


def quietest(track, a, b, step=0.01):
    """The middle of the quietest 60 ms between two moments."""
    import numpy as np
    a, b = int(a / step), int(b / step)
    if b - a < 6: return (a + b) / 2 * step
    window = np.convolve(track[a:b], np.ones(6) / 6, "valid")
    return (a + int(window.argmin()) + 3) * step


def last_silence(track, a, b, step=0.01):
    """The middle of the last pause of 60 ms or more between two moments, or None."""
    run, found = [], None
    for i in range(int(a / step), int(b / step)):
        run = run + [i] if track[i] < -48 else []
        if len(run) >= 6: found = (run[0] + run[-1] + 1) / 2 * step
    return found


def tighten(x, rate=44100, step=0.01):
    """No air before the first word or after the last, and no pause inside longer than a beat."""
    import numpy as np
    track = loudness_track(x, rate, step)
    voice = track > max(track.max() - 34, -52)
    on = np.flatnonzero(voice)
    first, last = max(0, on[0] - 2), min(len(voice), on[-1] + 9)
    keep, run = np.ones(len(voice), bool), 0
    for i in range(on[0], on[-1] + 1):
        run = 0 if voice[i] else run + 1
        keep[i] = run * step <= LONGEST_PAUSE
    n = int(rate * step)
    pieces, i = [], first
    while i < last:                                 # joins of 5 ms, so that a cut does not click
        if not keep[i]: i += 1; continue
        j = i
        while j < last and keep[j]: j += 1
        piece = x[i * n: j * n].copy()
        ramp = min(len(piece) // 2, int(rate * 0.005))
        piece[:ramp] *= np.linspace(0, 1, ramp); piece[-ramp:] *= np.linspace(1, 0, ramp)
        pieces.append(piece); i = j
    return np.concatenate(pieces)


def clips(folder):
    """Every line of every take that has its words, as `clips/<voice>_<language>_<line>_<take>.f32`."""
    os.makedirs(os.path.join(folder, "clips"), exist_ok=True)
    for name in sorted(os.listdir(folder)):
        take = TAKE.fullmatch(name)
        heard = os.path.join(folder, name[:-4] + ".json")
        if not take or take[1] not in CAST or not os.path.exists(heard): continue
        voice, language, number = take.groups()
        script, some = said(race_of(voice), language), os.path.join(folder, name[:-4] + ".lines")
        those = [int(n) for n in open(some).read().split(",")] if os.path.exists(some) else range(len(script))
        script = [script[n] for n in those]
        found = spans(script, json.load(open(heard)))
        x = samples(os.path.join(folder, name)); track = loudness_track(x); got = 0

        def border(line):
            """A line whose last word was not heard ends at the last silence before the next line's first word is over:
            the ear gives the lost word to that one."""
            if line < 0 or line + 1 >= len(found) or not found[line] or not found[line + 1] or found[line][3]: return None
            return last_silence(track, found[line][1] - 0.03, found[line + 1][4])

        for line, place in enumerate(found):
            if place is None or place[2] < 0.5:
                print(f"  {name}: not found: {script[line][2]}"); continue
            before = max([p[1] for p in found[:line] if p], default=0.0)
            after = min([p[0] for p in found[line + 1:] if p], default=len(x) / 44100)
            a = quietest(track, max(before, place[0] - 0.7), place[0] + 0.03) if line else max(0.0, place[0] - 0.2)
            b = quietest(track, place[1] - 0.03, min(after, place[1] + 0.8)) if line + 1 < len(found) else len(x) / 44100
            b = border(line) or b
            a = border(line - 1) or a
            tighten(x[int(a * 44100): int(b * 44100)]).tofile(
                os.path.join(folder, "clips", f"{voice}_{language}_{those[line]:02}_{number}.f32"))
            got += 1
        print(name, got, "of", len(found), flush=True)


# ---------------------------------------------------------------- how it sounds

def moods(folder):
    """`moods.jsonl`: [clip, arousal, dominance, valence], each about 0…1. The lower the last, the more hate."""
    import numpy as np, torch, torch.nn as nn
    from transformers import Wav2Vec2FeatureExtractor
    from transformers.models.wav2vec2.modeling_wav2vec2 import Wav2Vec2Model, Wav2Vec2PreTrainedModel

    class Head(nn.Module):
        def __init__(self, c):
            super().__init__()
            self.dense, self.dropout = nn.Linear(c.hidden_size, c.hidden_size), nn.Dropout(c.final_dropout)
            self.out_proj = nn.Linear(c.hidden_size, c.num_labels)

        def forward(self, x): return self.out_proj(self.dropout(torch.tanh(self.dense(self.dropout(x)))))

    class Mood(Wav2Vec2PreTrainedModel):
        def __init__(self, c):
            super().__init__(c)
            self.config, self.wav2vec2, self.classifier = c, Wav2Vec2Model(c), Head(c)
            self.post_init()

        def forward(self, x): return self.classifier(self.wav2vec2(x)[0].mean(1))

    name = "audeering/wav2vec2-large-robust-12-ft-emotion-msp-dim"
    hears, feels = Wav2Vec2FeatureExtractor.from_pretrained(name), Mood.from_pretrained(name).eval()
    target = os.path.join(folder, "moods.jsonl")
    done = {json.loads(line)[0] for line in open(target)} if os.path.exists(target) else set()
    with open(target, "a") as out:
        for clip in sorted(os.listdir(os.path.join(folder, "clips"))):
            if not clip.endswith(".f32") or clip in done: continue
            if out_of_time(): return print("out of time")
            x = np.fromfile(os.path.join(folder, "clips", clip), np.float32)
            x = np.interp(np.arange(0, len(x), 44100 / 16000), np.arange(len(x)), np.convolve(x, np.ones(3) / 3, "same")).astype(np.float32)
            with torch.no_grad():
                mood = feels(hears(x, sampling_rate=16000, return_tensors="pt")["input_values"])[0].tolist()
            out.write(json.dumps([clip] + [round(m, 3) for m in mood]) + "\n"); out.flush()
    print("moods done")


# ---------------------------------------------------------------- throats

def semitones(n): return f"{2 ** (n / 12):.5f}"


WALLS = "aecho=1:0.92:67|113:0.13|0.07"             # the arena answers


def rattle(pitch, rate, depth, level, top):
    """Something rattles in the throat, `pitch` semitones under the voice."""
    return (f"[b]rubberband=pitch={semitones(pitch)},tremolo=f={rate}:d={depth},volume=8dB,asoftclip=type=tanh:threshold=0.6,"
            f"lowpass=f={top},volume={level}dB[low];[a][low]amix=inputs=2:normalize=0,{WALLS}[out]")


def torn(drive, threshold): return f"volume={drive}dB,asoftclip=type=tanh:threshold={threshold}"


SQUEEZED = "acompressor=threshold=-18dB:ratio=3:attack=4:release=80:makeup=1.5"


def throat(voice, tempo, much=1.0):
    """What a race does to the voice of an actor, as an ffmpeg graph: everybody shouts himself hoarse. The words stay clear
    on a phone; where they do not, half as `much` of it will do. A woman keeps her pitch and has less of a growl: lowered
    like the men, she was heard as one of them. The she-demon is the exception, she has somebody else's voice under her own."""
    head = f"[0:a]aformat=channel_layouts=mono,aresample=44100,apad=pad_dur=0.3,rubberband=tempo={tempo:.3f}:formant=preserved,"
    pitch = lambda n, formant="": f"rubberband=pitch={semitones(n * much)}{formant},"
    keeps, less = ":formant=preserved", 14 * (1 - much)
    growl = lambda pitch, rate, depth, level, top: rattle(pitch, rate, depth, level - less, top)
    if voice == "humanm":
        return (head + pitch(-1.4) + f"highpass=f=85,{torn(4, 0.72)},equalizer=f=2800:t=q:w=1.3:g=3.5,{SQUEEZED},asplit=2[a][b];"
                + growl(-12, 29, 0.7, -17, 2000))
    if voice == "humanf":
        return (head + pitch(0.4, keeps) + f"highpass=f=95,{torn(4, 0.72)},equalizer=f=2900:t=q:w=1.3:g=3.5,{SQUEEZED},asplit=2[a][b];"
                + growl(-12, 29, 0.7, -30, 2000))
    if voice == "orcm":                             # a bigger chest
        return (head + pitch(-3.4) + f"highpass=f=65,{torn(4.5, 0.7)},equalizer=f=170:t=q:w=1.1:g=4,equalizer=f=2700:t=q:w=1.3:g=5,"
                "lowpass=f=9500,asplit=2[a][b];" + growl(-9, 31, 0.85, -12, 2600))
    if voice == "orcf":
        return (head + pitch(-1.8, keeps) + f"highpass=f=80,{torn(4.5, 0.7)},equalizer=f=210:t=q:w=1.1:g=3,equalizer=f=2800:t=q:w=1.3:g=5,"
                "lowpass=f=9500,asplit=2[a][b];" + growl(-9, 31, 0.85, -15, 2600))
    if race_of(voice) == "skeleton":                # no flesh: a hollow pipe that rattles
        return (head + f"highpass=f=200,{torn(4, 0.7)},equalizer=f=850:t=q:w=1.6:g=4,equalizer=f=2400:t=q:w=1.6:g=5,lowpass=f=9000,"
                f"tremolo=f=27:d=0.34,aecho=0.9:0.85:7|13|23:0.42|0.30|0.20,{WALLS}[out]")
    if race_of(voice) == "demon":                   # somebody below says it too
        return (head + pitch(-1.8 if voice.endswith("f") else -2.8) + f"highpass=f=65,{torn(3, 0.72)},asplit=3[a][b][c];"
                f"[b]rubberband=pitch={semitones(-12)},lowpass=f=2800,volume={-6 - less}dB[low];"
                f"[c]rubberband=pitch={semitones(0.4)},adelay=21,volume={-9 - less}dB[twin];"
                "[a][low][twin]amix=inputs=3:normalize=0,equalizer=f=2700:t=q:w=1.3:g=3,aecho=1:0.9:61|109|173:0.22|0.15|0.10[out]")
    if voice == "dogfolkm":
        return (head + pitch(-2.4) + f"highpass=f=75,{torn(4, 0.72)},equalizer=f=2600:t=q:w=1.3:g=3.5,asplit=2[a][b];"
                + growl(-7, 30, 0.95, -8, 3000))
    return (head + pitch(0, keeps) + f"highpass=f=85,{torn(4, 0.72)},equalizer=f=2700:t=q:w=1.3:g=3.5,asplit=2[a][b];"
            + growl(-7, 30, 0.95, -15, 3000))


def measure(path):
    said = subprocess.run(["ffmpeg", "-hide_banner", "-i", path, "-af", "ebur128=peak=true", "-f", "null", "-"],
                          capture_output=True, text=True).stderr
    lufs, peak = re.findall(r"I:\s+(-?[\d.]+) LUFS", said), re.findall(r"Peak:\s+(-?[\d.]+) dBFS", said)
    return float(lufs[-1]), float(peak[-1])


def tempo_for(seconds, text):
    return min(PACE["quickest"], max(PACE["slowest"], seconds / (PACE["start"] + PACE["letter"] * len(text))))


def through_throat(x, voice, tempo, path, much=1.0):
    """A clean line through the throat, to the level of the game's voices, into a file as the app plays it."""
    import numpy as np

    def ffmpeg(*args, feed=None):
        return subprocess.run(["ffmpeg", "-y", "-v", "error", *args], input=feed, capture_output=True, check=True).stdout

    raw = ["-f", "f32le", "-ar", "44100", "-ac", "1"]
    said = np.frombuffer(ffmpeg(*raw, "-i", "-", "-filter_complex", throat(voice, tempo, much), "-map", "[out]", *raw, "-", feed=x.tobytes()), np.float32).copy()
    track = loudness_track(said)                    # the walls answer, then it is over: no empty tail
    end = min(len(said), (int(np.flatnonzero(track > track.max() - 32)[-1]) + 6) * 441)
    said = said[:end]; said[-1764:] *= np.linspace(1, 0, 1764)
    wav = path + ".wav"
    ffmpeg(*raw, "-i", "-", wav, feed=said.astype(np.float32).tobytes())
    gain = TARGET_LUFS - measure(wav)[0]
    for ceiling in (0.84, 0.75, 0.67, 0.6, 0.53):     # AAC overshoots the limiter: under -1 dBFS in the end
        ffmpeg("-i", wav, "-af", f"volume={gain:.2f}dB,alimiter=limit={ceiling}:level=false", "-ac", "1", "-ar", "44100",
               "-c:a", "aac", "-b:a", "56k", path)
        if measure(path)[1] <= -1.05: break
    os.remove(wav)


def forge(folder, voices):
    """One recording for each line: down the list from the angriest, till one is understood; if none is, down it again
    with half a throat."""
    import numpy as np
    os.makedirs(os.path.join(folder, "chosen"), exist_ok=True)
    mood = {row[0]: row[1:] for row in map(json.loads, open(os.path.join(folder, "moods.jsonl")))}
    for voice in voices:
        log = os.path.join(folder, "chosen", voice + ".json")
        chosen = json.load(open(log)) if os.path.exists(log) else {}
        for language in LANGUAGES:
            for line, (_, english, text) in enumerate(said(race_of(voice), language)):
                target = file_name(voice, english, language)
                takes = sorted((mood[c][2], c) for c in mood if c.startswith(f"{voice}_{language}_{line:02}_"))
                # Done, and nothing angrier has come since.
                if not takes or target in chosen and len(takes) <= chosen[target]["of"]: continue
                if out_of_time(): return print("out of time", voice, len(chosen))
                tried = []
                for much, valence, clip in [(much, *take) for much in (1.0, 0.5) for take in takes]:
                    x = np.fromfile(os.path.join(folder, "clips", clip), np.float32)
                    path = os.path.join(folder, "clips", f"{clip[:-4]}{'' if much == 1 else '_half'}.m4a")
                    through_throat(x, voice, tempo_for(len(x) / 44100, text), path, much)
                    clear, heard = understood(path, text, language)
                    tried.append((clear, valence, path, heard, much, clip[-5]))
                    if clear >= CLEAR: break
                clear, valence, path, heard, much, take = max(tried, key=lambda t: (t[0] >= CLEAR, t[0]))
                os.replace(path, os.path.join(OUT, target))
                chosen[target] = dict(language=language, line=line, text=text, heard=heard, clear=clear, valence=valence,
                                      take=take, throat=much, tried=len(tried), of=len(takes))
                json.dump(chosen, open(log, "w"), ensure_ascii=False, indent=0)
                if clear < CLEAR: print(f"  {voice} {language} {line} {clear}: {text} | {heard}", flush=True)
        print(voice, len(chosen), flush=True)


def index():
    """The manifest is what there is; a recording of a line nobody says any more goes."""
    manifest = {key(voice, english, language): file_name(voice, english, language)
                for voice in CAST for _, english, _ in said(race_of(voice), "en") for language in LANGUAGES
                if os.path.exists(os.path.join(OUT, file_name(voice, english, language)))}
    stale = [f for f in os.listdir(OUT) if f.startswith("shout_") and f not in set(manifest.values())]
    for file in stale: os.remove(os.path.join(OUT, file))
    json.dump(manifest, open(MANIFEST, "w"), indent=0, sort_keys=True)
    print(len(manifest), "recordings,", len(stale), "taken away")


# ---------------------------------------------------------------- the check

# Whoever shouts and whoever is shouted at may be a woman: no past tense and no short adjective with «я» or «ты».
SEXED = re.compile(r"\b(я|ты)\s+(\w+\s+)?\w+(л|ла|лся|лась)\b|\b(сам|сама|рад|рада|должен|должна)\b|\bя (готов|готова)\b", re.I)


def check():
    wrong, books = [], lines()
    manifest = json.load(open(MANIFEST)) if os.path.exists(MANIFEST) else {}
    for race in RACES:
        for moment in MOMENTS:
            pool = books.get(race, {}).get(moment, [])
            if len(pool) < 3: wrong.append(f"{race} has {len(pool)} lines for .{moment}, 3 at least")
            if sum(not flesh for _, _, flesh in pool) < 2: wrong.append(f"{race} has less than 2 lines for .{moment} that a skeleton may hear")
            for english, russian, _ in pool:
                for text in (english, russian):
                    if len(text) > 40: wrong.append(f"{len(text)} letters, 40 at most: {text}")
                if SEXED.search(russian): wrong.append(f"says who is a man or a woman: {russian}")
                for voice in (race + "m", race + "f"):
                    for language in LANGUAGES:
                        file = manifest.get(key(voice, english, language))
                        if not file or not os.path.exists(os.path.join(OUT, file)):
                            wrong.append(f"{voice} has no {language} recording: {english}")
    everything = [t for book in books.values() for pool in book.values() for line in pool for t in line[:2]]
    wrong += [f"said twice: {t}" for t in sorted({t for t in everything if everything.count(t) > 1})]
    if os.path.isdir(OUT):
        wrong += [f"nobody says it: {f}" for f in sorted(os.listdir(OUT)) if f.startswith("shout_") and f not in set(manifest.values())]
    print("\n".join(wrong) or f"{len(everything) // 2} shouts of {len(books)} races in both languages, {len(manifest)} recordings")
    return 1 if wrong else 0


if __name__ == "__main__":
    order, rest = (sys.argv[1] if len(sys.argv) > 1 else "check"), sys.argv[2:]
    if order == "requests": print(json.dumps(requests(rest[0], int(rest[1]), rest[2:] or list(CAST)), ensure_ascii=False))
    elif order in ("words", "clips", "moods"): {"words": words, "clips": clips, "moods": moods}[order](rest[0])
    elif order == "forge": forge(rest[0], rest[1:] or list(CAST))
    elif order == "index": index()
    else: sys.exit(check())
