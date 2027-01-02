import re, json, hashlib, sys
import os
SRC = os.path.join(os.path.dirname(__file__), "../../Hexbound/Hexbound")
lines = []  # (speaker, text, source)
def add(speaker, text, src): lines.append((speaker, text, src))

# 1. NPCHint catalog
s = open(f"{SRC}/Services/NPCHintManager.swift").read()
for m in re.finditer(r'NPCHint\(\s*id: "([^"]+)",\s*npcName: "([^"]+)",.*?message: "((?:[^"\\]|\\.)*)"', s, re.S):
    add(m.group(2), m.group(3).replace('\\"','"'), f"hint:{m.group(1)}")

# 2. Tutorial FTUE objectives (Tavern Keeper Grotmund) + tooltips
t = open(f"{SRC}/Tutorial/TutorialManager.swift").read()
obj = t[t.index("var npcDialog"):t.index("CTA button label")]
for x in re.findall(r'return "([^"]+)"', obj): add("Tavern Keeper", x, "ftue")
tip = t[t.index("var message: String"):t.index("var arrowEdge")]
tipspk = {"hubCharacterCard":"Tavern Keeper","hubCityMap":"Tavern Keeper","hubDailyLogin":"Tavern Keeper","hubStamina":"Tavern Keeper",
          "arenaOpponent":"Arena Master","arenaStance":"Arena Master","shopGems":"Merchant","dungeonEntry":"Dungeon Guide"}
for case, x in re.findall(r'case \.(\w+):\s*return "([^"]+)"', tip): add(tipspk[case], x, f"tooltip:{case}")

# 3. Fortuna / Finch
f = open(f"{SRC}/Views/Minigames/FortuneWheelViewModel.swift").read()
blk = f[f.index("private let speechLines"):]
blk = blk[:blk.index("]", blk.index("loseSpeechLines"))]
for x in re.findall(r'"([^"]+)"', blk): add("Lady Fortuna", x, "fortuna")
add("Lady Fortuna", "The wheel needs rest... come back tomorrow.", "fortuna:limit")
g = open(f"{SRC}/Views/Minigames/ShellGameViewModel.swift").read()
blk = g[g.index("defaultLines = ["):]
blk = blk[:blk.index("]", blk.index("loseLines"))]
for x in re.findall(r'"([^"]+)"', blk): add("Finch", x, "finch")

# 4. Hub onboarding + tutorial quest messages (Tavern Keeper)
h = open(f"{SRC}/Views/Hub/HubView.swift").read()
for x in re.findall(r'\(title: "[^"]+", message: "([^"]+)"\)', h): add("Tavern Keeper", x, "hub_onboarding")
q = h[h.index("func questNpcMessage"):]; q = q[:q.index("return messages")]
for k, x in re.findall(r'"(\w+)": "([^"]+)"', q): add("Tavern Keeper", x, f"quest:{k}")

# 5. Merchant tips: `MerchantTip("English", "Russian")`, gold words between `**`
mt = open(f"{SRC}/Views/Shop/MerchantTipProvider.swift").read()
TIPS = {en.replace("**", ""): ru.replace("**", "") for en, ru in
        re.findall(r'MerchantTip\("((?:[^"\\]|\\.)*)",\s*"((?:[^"\\]|\\.)*)"\)', mt)}
for txt in TIPS: add("Merchant", txt, "merchant_tip")

# 6. Arena master plain line
add("Arena Master", "Pick an opponent and fight to climb the ranks.", "arena_widget")

# 7. Shop / Black Market keepers (ShopkeeperHeader)
sk = open(f"{SRC}/Views/Shop/ShopkeeperHeader.swift").read()
for who, spk in (("merchant", "Merchant"), ("scavenger", "The Scavenger")):
    blk = sk[sk.index(f"static let {who} = ["):]
    blk = blk[:blk.index("]")]
    for x in re.findall(r'"([^"]+)"', blk): add(spk, x, f"keeper:{who}")

# 8. Gate of Trials: Grotmund's line per trial + the finale (TutorialView)
gl = t[t.index("var gateLine"):]; gl = gl[:gl.index("/// One-line goal")]
for x in re.findall(r'return "([^"]+)"', gl): add("Tavern Keeper", x, "gate")
tv = open(f"{SRC}/Views/Tutorial/TutorialView.swift").read()
for x in re.findall(r'\? "(Three seals, three scars[^"]+)"', tv): add("Tavern Keeper", x, "gate:finale")

# 9. Guided tutorial, chapter I and the first rune (GuideManager): fixed lines, and the numberless
#    `voice:` recordings of the lines that hold numbers
gm = open(f"{SRC}/Tutorial/GuideManager.swift").read()
for step in gm[gm.index("static let chapterOne"):gm.index("static func verdictLine")].split("GuideStep(")[1:]:
    who = {"arena": "Arena Master", "merchant": "Merchant"}.get((re.search(r"speaker: \.(\w+)", step) or [0, ""])[1], "Tavern Keeper")
    said = re.search(r'voice: \{ _ in \["([^"]+)"\]', step) or re.search(r'line: \{ _ in "([^"]+)"', step)
    if said: add(who, said[1], "guide:chapter1")
for x in re.findall(r'"([^"]+[.!])"', gm[gm.index("static func verdictVoice"):]): add("Tavern Keeper", x, "guide:verdict")

# 10. The Hoard (real-money shop): the goblin's chatter, his word on each thing, his thanks
hv = open(f"{SRC}/Views/Shop/CurrencyPurchaseView.swift").read()
def block(src, start, end): i = src.index(start); return src[i:src.index(end, i)]
for x in re.findall(r'"([^"]+)"', block(hv, "static let chatter = [", "]")): add("Merchant", x, "hoard:chatter")
for x in re.findall(r'"(No coin today[^"]+|Pleasure\.[^"]+)"', hv): add("Merchant", x, "hoard:chatter")
for x in re.findall(r': "([^"]+)"', block(hv, "static let thanks", "\n    ]")): add("Merchant", x, "hoard:thanks")
for x in re.findall(r'[?:] "([^"]+)"', block(hv, "func pitchVoice", "\n    }\n")): add("Merchant", x, "hoard:pitch")
for x in re.findall(r'pitch: "([^"]+)"', open(f"{SRC}/Views/Shop/Hoard/HoardOffer.swift").read()): add("Merchant", x, "hoard:pitch")

# 11. Grotmund meets the new hero (the Deck of Fate's finale), one line per class
hf = open(f"{SRC}/Views/Auth/HeroForgeOverlayView.swift").read()
for x in re.findall(r'case \.\w+: "([^"]+)"', block(hf, "var greeting: String", "\n    }\n")): add("Tavern Keeper", x, "forge:greeting")

# 12. The talk of the city (walkers and the keepers' "Ask" sheet) and of the tavern, in English and Russian
import city_lines
RUSSIAN = city_lines.folk() | city_lines.tavern_russian() | city_lines.russian()  # the city's words go first, as in `GameLanguage.city`
CITY = city_lines.spoken() + city_lines.tavern() + [("narrator", line) for line in city_lines.folk()]

SPEAKER = {"Tavern Keeper":"tavern","Guide":"tavern","Arena Master":"arena","Merchant":"merchant","Sage":"sage","Healer":"healer",
  "Field Medic":"medic","Blacksmith":"smith","Dungeon Guide":"dungeon","Dungeon Keeper":"dungeon","Mine Foreman":"mine",
  "Herald":"herald","Chronicler":"chronicler","Trickster":"finch","Finch":"finch","Lady Fortuna":"fortuna",
  "The Scavenger":"scavenger"}
def key(text): return "".join(ch for ch in text.lower() if ch.isascii() and ch.isalnum())
out, seen = [], {}
for sp, text, src in lines:
    k = key(text)
    if k in seen:  # same text, maybe different source — voice once
        continue
    slug = SPEAKER[sp]
    fid = f"npc_{slug}_{hashlib.sha1(k.encode()).hexdigest()[:8]}"
    seen[k] = fid
    out.append({"id": fid, "speaker": slug, "text": text, "key": k, "source": src})
def tts(t):
    t = t.replace("PSA:", "Listen up:").replace("HP", "health").replace("2–3", "two or three").replace("10%", "ten percent")
    t = t.replace("RNG gods", "R-N-G gods").replace("XP", "X P").replace("GET MORE", "Get More")
    t = re.sub(r"\b([A-Z]{2,})\b", lambda m: m.group(1).capitalize() if m.group(1) not in ("X","P") else m.group(1), t)
    return t
for o in out: o["tts"] = tts(o["text"])
# The same lines in Russian (`TutorialTalk`, the tips), where they have one.
tr = open(f"{SRC}/Tutorial/TutorialRussian.swift").read()
TALK = {a.replace('\\"', '"'): b.replace('\\"', '"') for a, b in
        re.findall(r'^\s*"((?:[^"\\]|\\.)*)": "((?:[^"\\]|\\.)*)",$', tr, re.M)} | TIPS
for o in list(out):
    if o["text"] in TALK:
        out.append({**o, "id": o["id"] + "_ru", "key": "ru:" + o["key"], "source": o["source"] + ":ru", "tts": TALK[o["text"]]})
for slug, text in CITY:
    k = key(text)
    if k in seen: continue
    fid = seen[k] = f"npc_{slug}_{hashlib.sha1(k.encode()).hexdigest()[:8]}"
    out.append({"id": fid, "speaker": slug, "text": text, "key": k, "source": "city", "tts": text})
    # A Russian recording is filed under the English line: see NPCVoice.key(_:in:).
    out.append({"id": fid + "_ru", "speaker": slug, "text": text, "key": city_lines.key(text, "ru"), "source": "city:ru",
                "tts": RUSSIAN[text]})
json.dump(out, open(os.path.join(os.path.dirname(__file__), "catalog.new.json"),"w"), indent=1, ensure_ascii=False)
from collections import Counter
print(len(lines), "lines,", len(out), "unique"); print(Counter(o["speaker"] for o in out))
