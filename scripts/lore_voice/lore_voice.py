#!/usr/bin/env python3
"""Narration of the Book (README.md next to this file).

  plan   <site>  [--lang en] [--max-level N]   what is not voiced yet, what it costs, who reads it
  jobs   <site>  [--lang en] [--max-level N]   the same as generation requests (JSON, batches of 12)
  add    <site>  <hash> <audio> [--lang en]    master a take and put it on the site
  prune  <site>  [--lang en]                   drop takes whose page was rewritten

<site> is a checkout of artosetrov/hexbound-landing.
"""
import argparse, hashlib, json, os, re, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
CAST = json.load(open(os.path.join(HERE, "cast.json"), encoding="utf-8"))
BOOKS = {"en": "book-full.json", "ru": "book-full-ru.json"}
CREDITS_PER_CHAR = 2.3 / 455  # elevenlabs_v4, quote of 2026-12-25


def plain(text):
    return re.sub(r"\[\[[^|\]]+\|([^\]]+)\]\]", r"\1", text)


def spoken(entry):
    """The page as it is read out. Must match `LoreVoice.spoken` (iOS) and `spoken` (wiki.html)."""
    parts = [entry["title"], entry.get("lead") or ""] + entry["text"] + list(entry.get("quote") or [])
    return "\n".join(plain(p) for p in parts)


def key(entry):
    return hashlib.sha256(spoken(entry).encode()).hexdigest()[:16]


def paths(site, lang):
    wiki = os.path.join(site, "assets/v3/wiki")
    return wiki, os.path.join(wiki, "voice.json"), os.path.join(wiki, "voice", lang)


def entries(site, lang):
    wiki, _, _ = paths(site, lang)
    book = json.load(open(os.path.join(wiki, BOOKS[lang]), encoding="utf-8"))
    return [e for e in book["entries"] if e.get("title") and e.get("text")]


def manifest(site):
    path = paths(site, "en")[1]
    return json.load(open(path)) if os.path.exists(path) else {}


def save(site, data):
    with open(paths(site, "en")[1], "w") as f:
        json.dump(data, f, indent=0, sort_keys=True)
        f.write("\n")


def dialogue(entry):
    """The narrator reads the page. The quote is read by its owner when he has a voice."""
    narrator = CAST["narrator"]
    body = [entry["title"].rstrip(".") + ".", entry.get("lead") or ""] + entry["text"]
    turns = [{"voice_type": "preset", "voice_id": narrator, "text": "\n\n".join(plain(p) for p in body if p)}]
    if entry.get("quote"):
        line, who = entry["quote"]
        turns.append({"voice_type": "preset", "voice_id": CAST["quotes"].get(who) or narrator, "text": plain(line)})
    return turns


def missing(site, lang, max_level):
    voiced = manifest(site).get(lang, {})
    return [e for e in entries(site, lang) if e["level"] <= max_level and key(e) not in voiced]


def master(src, dst):
    """-16 LUFS like the NPC lines, mono AAC 64k. Two passes: one pass pumps on a minute of speech."""
    target = "loudnorm=I=-16:TP=-2:LRA=11"
    log = subprocess.run(["ffmpeg", "-hide_banner", "-i", src, "-af", target + ":print_format=json", "-f", "null", "-"],
                         capture_output=True, text=True, check=True).stderr
    m = json.loads(log[log.rindex("{"):log.rindex("}") + 1])
    second = (f"{target}:measured_I={m['input_i']}:measured_TP={m['input_tp']}:measured_LRA={m['input_lra']}"
              f":measured_thresh={m['input_thresh']}:offset={m['target_offset']}")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", src, "-af",
                    second + ",aresample=44100,alimiter=limit=0.8:level=false",
                    "-ac", "1", "-c:a", "aac", "-b:a", "64k", "-movflags", "+faststart", "-map_metadata", "-1", dst], check=True)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("command", choices=["plan", "jobs", "add", "prune"])
    ap.add_argument("site")
    ap.add_argument("rest", nargs="*")
    ap.add_argument("--lang", default="en", choices=list(BOOKS))
    ap.add_argument("--max-level", type=int, default=50)
    a = ap.parse_args()

    if a.command == "plan":
        todo = missing(a.site, a.lang, a.max_level)
        chars = sum(len(t["text"]) for e in todo for t in dialogue(e))
        for e in todo:
            print(f"{key(e)}  L{e['level']:<3} {e['id']}")
        uncast = sorted({e["quote"][1] for e in todo if e.get("quote") and not CAST["quotes"].get(e["quote"][1])})
        print(f"\n{len(todo)} pages, {chars} characters, about {chars * CREDITS_PER_CHAR:.0f} credits")
        print("quotes the narrator will read, no voice cast:", ", ".join(uncast) or "none")
    elif a.command == "jobs":
        jobs = [{"index": i, "params": {"model": CAST["model"], "stability": CAST["stability"],
                                        "prompt": key(e), "dialogue": dialogue(e)}}
                for i, e in enumerate(missing(a.site, a.lang, a.max_level))]
        json.dump([jobs[i:i + 12] for i in range(0, len(jobs), 12)], sys.stdout, ensure_ascii=False, indent=1)
    elif a.command == "add":
        h, src = a.rest
        if h not in {key(e) for e in entries(a.site, a.lang)}:
            sys.exit(f"{h}: no page reads like this any more")
        folder = paths(a.site, a.lang)[2]
        os.makedirs(folder, exist_ok=True)
        tmp = os.path.join(folder, h + ".tmp.m4a")
        master(src, tmp)
        # Files under /assets are cached for a year, so a new take of the same text needs a new name.
        take = hashlib.sha256(open(tmp, "rb").read()).hexdigest()[:6]
        name = f"{h}-{take}.m4a"
        os.replace(tmp, os.path.join(folder, name))
        seconds = float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0",
                                        os.path.join(folder, name)], capture_output=True, text=True, check=True).stdout)
        data = manifest(a.site)
        old = data.setdefault(a.lang, {}).get(h)
        data[a.lang][h] = {"file": f"{a.lang}/{name}", "seconds": round(seconds)}
        save(a.site, data)
        if old and old["file"] != f"{a.lang}/{name}":
            os.remove(os.path.join(folder, os.path.basename(old["file"])))
        print(name, round(seconds), "s")
    else:
        data, live = manifest(a.site), {key(e) for e in entries(a.site, a.lang)}
        for h in [h for h in data.get(a.lang, {}) if h not in live]:
            os.remove(os.path.join(paths(a.site, a.lang)[2], os.path.basename(data[a.lang].pop(h)["file"])))
            print("dropped", h)
        save(a.site, data)


if __name__ == "__main__":
    main()
