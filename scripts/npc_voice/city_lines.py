"""The talk of the city and of the tavern, read out of the app: who says which line, in English
and Russian.

`python3 scripts/npc_voice/city_lines.py` checks that every line has its Russian
(`CityTalkRussian.swift`; the tavern's stands beside it, in `TavernTalk.t`) and a recording in
both languages, and exits 1 if not. The tavern has words without a voice, on purpose: the Book's
paragraphs after the first line, the receipt, a line
with a number in it.
"""
import json, os, re, sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../Hexbound/Hexbound")
CITY = os.path.join(ROOT, "Views/Hub/City")
TAVERN = os.path.join(ROOT, "Views/Minigames")
STRING = r'"((?:[^"\\]|\\.)*)"'

# Who speaks as whom: the voices of the buildings' keepers are the ones they already have.
KEEPERS = {"arena": "arena", "shop": "merchant", "market": "scavenger", "tavern": "tavern", "mine": "mine",
           "chronicle": "chronicler", "herald": "herald", "finch": "finch", "fortuna": "fortuna", "umber": "sage"}
# Whose words the functions of `TavernTalk` hold. In all the others the narrator speaks.
HOSTS = {"mort": "digger", "thief": "thief", "findTopic": "thief", "groth": "tavern", "vialTopic": "tavern",
         "gretta": "dungeon", "thorgul": "mine", "osric": "knight"}
# Who mutters in the hall (`remarks`, `aboutSober`): the hosts, and those who drink upstairs.
MUTTER = {"mort": "digger", "thief": "thief", "groth": "tavern", "gretta": "dungeon", "thorgul": "mine", "osric": "knight",
          "skeleton": "skeleton", "orc": "orc", "wolf": "wolf", "smoker": "smoker"}
# A line of the tavern: English, then Russian.
PAIR = r"\bt\(\s*" + STRING + r"\s*,\s*" + STRING + r"\s*\)"


def read(name, folder=CITY):
    return open(os.path.join(folder, name), encoding="utf-8").read()


def plain(line):
    return line.replace('\\"', '"')


def tavern():
    """[(speaker, line)] of the tavern: its people, its things, the hero's room and the trophies."""
    leads = {page: plain(lead) for page, _, lead in
             re.findall(r'"([\w-]+)": Page\(title: ' + STRING + ", lead: " + STRING, read("TavernLore.swift", TAVERN))}
    out = []
    for name, body in re.findall(r"static func (\w+)\((.*?)\n    \}\n", read("TavernTalk.swift", TAVERN), re.S):
        for part in re.split(r'\n        case "', body):
            if name in ("remarks", "aboutSober"):
                continue
            who = HOSTS.get(name, "narrator")
            for english, _, bare, page in re.findall(r"greeting:\s*(?:hero\.\w+ \? [\w.]+ : |FaceDoorTalk\.greeting\(.*?\)\s*\?\? )?(?:" + PAIR + "|" + STRING + r'|lead\("([\w-]+)"\))', part):
                out.append((who, plain(english or bare) or leads[page]))
            for block in re.findall(r"(?:answers|tale):\s*\[(.*?)\](?=\s*[,)])", part, re.S):
                out += [(who, plain(english or bare)) for english, _, bare in re.findall(PAIR + "|" + STRING, block)]
            # A page of the Book: its first line has a voice, the paragraphs after it have none.
            out += [("narrator", leads[page]) for page, more in re.findall(r'\bpage\("([\w-]+)"(.*)', part) if "fromLead: false" not in more]
    # What they mutter to themselves, the toast, the narrator at the room's door.
    talk = read("TavernTalk.swift", TAVERN)
    for name in ("remarks", "aboutSober"):
        body = re.search(r"static func " + name + r"\((.*?)\n    \}\n", talk, re.S)[1]
        for part in re.split(r'\n        case "', body)[1:]:
            out += [(MUTTER[part[:part.index('"')]], plain(english)) for english, _ in re.findall(PAIR, part)]
    out += [(who, plain(re.search("static let " + name + " = " + PAIR, talk)[1])) for name, who in (("toast", "orc"), ("yourRoom", "narrator"))]
    # Grotmund behind the counter (`TavernBar.swift`): a word with every drink, his greeting, enough.
    bar = read("TavernBar.swift", TAVERN)
    poured = bar[bar.index("var said: String"):bar.index("\n}\n", bar.index("var said: String"))]
    out += [("tavern", plain(english)) for english, _ in re.findall(r"TavernTalk\." + PAIR[2:], poured)]
    # What the mannequin wears, the keepers' trophies and the keepers themselves.
    scene = read("TavernSceneLife.swift", TAVERN)
    out += [("narrator", plain(english)) for english, _ in re.findall(r"\bline:\s*TavernTalk\." + PAIR[2:], scene)]
    out += [("narrator", leads[page]) for page in re.findall(r'TavernKeeper\(id: "([\w-]+)"', scene)
            + [book for name, book in re.findall(r'TavernSet\(key: "\w+", minLevel: \d+, name: (\w+).*?book: "([\w-]+)"', scene, re.S) if name != "nil"]]
    return [(who, line) for who, line in dict.fromkeys(out) if key(line) and "\\(" not in line]


def tavern_russian():
    pairs = [pair for name in ("TavernTalk.swift", "TavernSceneLife.swift", "TavernBar.swift") for pair in re.findall(PAIR, read(name, TAVERN))]
    book = read("TavernLore.swift", TAVERN)
    pairs += re.findall(r"^\s*" + STRING + r":\s*" + STRING + r",$", book[book.index("static let russian"):], re.M)
    return {plain(english): plain(russian) for english, russian in pairs}


def spoken():
    """[(speaker, line)], in the order of the file, without repeats."""
    source = read("CityLife.swift")
    out = []
    for who, line in re.findall(r'Keeper\(id: "(\w+)".*?line: ' + STRING, source):
        out.append((KEEPERS[who], line))
    for topic in re.split(r"\bTopic\(", source)[1:]:
        who = re.match(r'id: "(\w+)\.', topic)
        if not who:
            continue
        who = who[1]
        for field in ("answers", "tale"):
            block = re.search(field + r":\s*\[(.*?)\](?=[,)])", topic, re.S)
            if block:
                out += [(KEEPERS.get(who, who), line) for line in re.findall(STRING, block[1])]
    out += [("thief", line) for line in re.findall(r'static let thiefAfter = ' + STRING, source)]
    out += re.findall(r'CityWalker\("(\w+)".*?line: ' + STRING, source, re.S)
    # The painted things and the skies: the narrator too.
    out += [("narrator", line) for line in re.findall(r"\bline: " + STRING, read("CityMap.swift"))]
    weather = read("CityWeather.swift")
    skies = weather[weather.index("var line"):weather.index("var next")]
    out += [("narrator", line) for line in re.findall(r"case \.\w+: return " + STRING, skies)]
    return list(dict.fromkeys(out))


def folk():
    """{English: Russian} of what is said about whoever walks and lies beyond the wall: the narrator's."""
    source = read("WorldFolkKinds.swift", os.path.join(ROOT, "Views/Dungeon/OpenWorld"))
    pair = r"FolkWords\(\s*" + STRING + r"\s*,\s*" + STRING + r"\s*\)"
    said = [p for block in re.findall(r"\blines: \[\n(.*?)\n        \],", source, re.S) for p in re.findall(pair, block)]
    said += re.findall(r"\bline: " + pair, source)
    return {plain(english): plain(russian) for english, russian in said}


def shown():
    """Every line and name of the city's talk that has to have its Russian."""
    source = read("CityLife.swift")
    out = [line for _, line in spoken()]
    out += re.findall(r"\bdeedTitle: " + STRING, source) + re.findall(r"\bquestion: " + STRING, source) + re.findall(r"\bname: " + STRING, source)
    spots = read("CityMap.swift")
    out += re.findall(r"\bname: " + STRING, spots) + re.findall(r"\bline: " + STRING, spots)
    weather = read("CityWeather.swift")
    out += re.findall(r"case \.\w+: return " + STRING, weather[:weather.index("var next")])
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
    spoken_here = tavern()
    in_tavern = tavern_russian()
    problems += [f"no Russian: {line}" for _, line in spoken_here if line not in said and line not in in_tavern]
    beyond = folk()
    voiced = list(dict.fromkeys([line for _, line in spoken() + spoken_here] + list(beyond)))
    for line in voiced:
        for language in ("en", "ru"):
            file = manifest.get(key(line, language))
            if not file or not os.path.exists(os.path.join(ROOT, "Resources/Audio/NPC", file)):
                problems.append(f"no {language} recording: {line}")
    print("\n".join(problems) or f"{len(lines)} lines of the city and {len(spoken_here)} of the tavern and {len(beyond)} of the open world in both languages, {len(voiced)} voiced")
    sys.exit(bool(problems))
