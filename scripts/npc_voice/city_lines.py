"""The talk of the city and its tavern, read out of the app: who says which line, in English and Russian.

`python3 scripts/npc_voice/city_lines.py` checks that every line has its Russian
(`CityTalkRussian.swift`) and a recording in both languages, and exits 1 if not.
"""
import json, os, re, sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../Hexbound/Hexbound")
CITY = os.path.join(ROOT, "Views/Hub/City")
TAVERN = os.path.join(ROOT, "Views/Minigames/Tavern")
STRING = r'"((?:[^"\\]|\\.)*)"'

# Who speaks as whom: the voices of the buildings' keepers are the ones they already have.
KEEPERS = {"arena": "arena", "shop": "merchant", "market": "scavenger", "tavern": "tavern", "mine": "mine",
           "chronicle": "chronicler", "herald": "herald", "finch": "finch", "fortuna": "fortuna", "umber": "sage",
           # The narrator answers for the things in the tavern.
           "thing": "narrator"}
# What the narrator says of them before anything is asked. These keepers say it themselves.
OWN_WORDS = {"shop", "market", "finch"}


def read(name, folder=CITY):
    return open(os.path.join(folder, name), encoding="utf-8").read()


def topics(source):
    """[(speaker, line)] of every `Topic(...)`: the answers, then the tale."""
    out = []
    for topic in re.split(r"\bTopic\(", source)[1:]:
        who = re.match(r'id: "(\w+)\.', topic)
        if not who:
            continue
        who = who[1]
        for field in ("answers", "tale"):
            block = re.search(field + r":\s*\[(.*?)\](?=[,)])", topic, re.S)
            if block:
                out += [(KEEPERS.get(who, who), line) for line in re.findall(STRING, block[1])]
    return out


def spoken():
    """[(speaker, line)], in the order of the files, without repeats."""
    source = read("CityLife.swift")
    out = []
    for who, line in re.findall(r'Keeper\(id: "(\w+)".*?line: ' + STRING, source):
        out.append((KEEPERS[who] if who in OWN_WORDS else "narrator", line))
    out += topics(source)
    for line in re.findall(r'CityWalker\("\w+".*?line: ' + STRING, source, re.S):
        out.append(("narrator", line))
    # The painted things and the skies: the narrator too.
    out += [("narrator", line) for line in re.findall(r"\bline: " + STRING, read("CityMap.swift"))]
    weather = read("CityWeather.swift")
    skies = weather[weather.index("var line"):weather.index("var next")]
    out += [("narrator", line) for line in re.findall(r"case \.\w+: return " + STRING, skies)]
    tavern = read("TavernTalk.swift", TAVERN)
    out += [("narrator", line) for line in re.findall(r"\btooEarly = " + STRING, tavern)]
    out += [("narrator", line) for line in re.findall(r"\bline: " + STRING, tavern)]
    out += topics(tavern)
    return list(dict.fromkeys(out))


def shown():
    """Every line and name of the city's talk that has to have its Russian."""
    source = read("CityLife.swift")
    out = [line for _, line in spoken()]
    out += re.findall(r"\bquestion: " + STRING, source) + re.findall(r"\bname: " + STRING, source)
    spots = read("CityMap.swift")
    out += re.findall(r"\bname: " + STRING, spots) + re.findall(r"\bline: " + STRING, spots)
    weather = read("CityWeather.swift")
    out += re.findall(r"case \.\w+: return " + STRING, weather[:weather.index("var next")])
    tavern = read("TavernTalk.swift", TAVERN)
    out += re.findall(r"\b(?:question|name|title): " + STRING, tavern)
    # Dropped to nobody and never voiced; the short names on the plates.
    for part in ("func remarks(", "func plate("):
        body = tavern[tavern.index(part):]
        out += re.findall(STRING, body[:body.index("\n    }\n")])
    out += re.findall(r"\bname: " + STRING, read("TavernMap.swift", TAVERN))
    out += ["Your Room", "Rooms"]
    return list(dict.fromkeys(out))


def russian():
    pairs = re.findall(r"^\s*" + STRING + r":\s*" + STRING + r",$", read("CityTalkRussian.swift"), re.M)
    assert len(pairs) == len({english for english, _ in pairs}), "a line is twice in CityTalkRussian.swift: the app would crash"
    return dict(pairs)


def key(text, language="en"):
    """The same as `NPCVoice.key(_:in:)`. A Russian recording is filed under the English line."""
    plain = "".join(ch for ch in text.lower() if ch.isascii() and ch.isalnum())
    return plain if language == "en" else f"{language}:{plain}"


if __name__ == "__main__":
    said = russian()
    manifest = json.load(open(os.path.join(ROOT, "Resources/Audio/NPC/npc_voice_manifest.json")))
    lines = shown()
    problems = [f"no Russian: {line}" for line in lines if line not in said]
    problems += [f"Russian of a line that is gone: {line}" for line in said if line not in lines]
    for _, line in spoken():
        for language in ("en", "ru"):
            file = manifest.get(key(line, language))
            if not file or not os.path.exists(os.path.join(ROOT, "Resources/Audio/NPC", file)):
                problems.append(f"no {language} recording: {line}")
    print("\n".join(problems) or f"{len(lines)} lines in both languages, {len(spoken())} of them voiced")
    sys.exit(bool(problems))
