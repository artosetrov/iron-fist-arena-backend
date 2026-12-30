#!/usr/bin/env python3
"""Runs the app on a simulator and photographs every stop of a preview walk
(`LivingPreviewView`, `DuelPreviewView`, `MinePreviewView`, `WorldPreviewView`, …).

After each picture its number is written to `ack.txt` beside the pictures; the app is told
where that file is (`TOUR_ACK`) and a walk may wait for it before it goes on.

usage: living_tour.py <derived data> <folder for the pictures>
       TOUR_MODEL="iPhone SE" picks another phone, if this Mac has it
       TOUR_SECONDS=1500 lets a slow walk run longer than ten minutes
"""
import json
import os
import plistlib
import re
import subprocess
import sys
import threading
import time
from pathlib import Path

BUILD, OUT = Path(sys.argv[1]), Path(sys.argv[2])
OUT.mkdir(parents=True, exist_ok=True)


def run(*args: str, check: bool = True) -> str:
    return subprocess.run(args, check=check, capture_output=True, text=True).stdout


def phone() -> str:
    """The newest iPhone Pro this Mac has a simulator for."""
    devices = json.loads(run("xcrun", "simctl", "list", "devices", "available", "-j"))["devices"]
    best = None
    for runtime, list_ in devices.items():
        version = re.search(r"iOS-(\d+)-(\d+)", runtime)
        for device in list_:
            wanted = os.environ.get("TOUR_MODEL")
            model = device["name"].startswith(wanted) if wanted else re.fullmatch(r"iPhone (\d+) Pro", device["name"])
            if version and model:
                key = (int(version[1]), int(version[2]), 0 if wanted else int(model[1]))
                if best is None or key > best[0]:
                    best = (key, device["udid"], device["name"])
    if best is None:
        sys.exit("no such simulator: " + ", ".join(sorted({d["name"] for l in devices.values() for d in l})))
    print("on", best[2], "iOS", ".".join(map(str, best[0][:2])), flush=True)
    return best[1]


app = next(BUILD.glob("Build/Products/Debug-iphonesimulator/*.app"))
bundle = plistlib.loads((app / "Info.plist").read_bytes())["CFBundleIdentifier"]
udid = phone()
run("xcrun", "simctl", "boot", udid, check=False)
run("xcrun", "simctl", "bootstatus", udid, "-b")
run("xcrun", "simctl", "install", udid, str(app))
# The first picture of a fresh simulator takes many seconds.
run("xcrun", "simctl", "io", udid, "screenshot", "--type=jpeg", str(OUT / "00-warm-up.jpg"), check=False)
# A walk that asks for it (`TOUR_ACK`) waits here for each of its pictures: a screen the runner
# takes a minute to draw would be photographed three stops late.
ack = (OUT / "ack.txt").resolve()
ack.write_text("0")
os.environ["SIMCTL_CHILD_TOUR_ACK"] = str(ack)
film = subprocess.Popen(["xcrun", "simctl", "io", udid, "recordVideo", "--codec=h264", "--force", str(OUT / "walk.mp4")],
                        stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace")
rolling, clock = threading.Event(), {"marks": []}


def watch_film() -> None:
    for line in film.stdout:
        print(line.rstrip(), flush=True)
        if "Recording started" in line and not rolling.is_set():
            clock["film"] = time.time()
            rolling.set()


watcher = threading.Thread(target=watch_film, daemon=True)
watcher.start()
# On the smallest phone the film began 17 s after the app's first stop and missed
# what it was made for: the app waits for the camera now.
if not rolling.wait(90):
    print("the film has not started in 90 s", flush=True)
console = subprocess.Popen(["xcrun", "simctl", "launch", "--console-pty", "--terminate-running-process", udid, bundle,
                            # Asked three times already: "Want a Heads-Up?" must not lie over the pictures.
                            "-push_soft_prompt_ask_count", "3"],
                           stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace", bufsize=1)
start, number, first, name = time.time(), 0, None, None
with open(OUT / "console.txt", "w") as log:
    for line in console.stdout:
        log.write(f"{time.time() - start:7.2f} {line}")
        log.flush()
        if "[gap]" in line:
            print(line.strip(), flush=True)
        # A moment for the film alone, by the app's own clock (one Mac, one clock): no picture.
        beat = re.search(r"\[beat\] (\S+) ([\d. ]+)", line)
        if beat:
            clock.setdefault("beats", []).append([beat[1], *map(float, beat[2].split())])
        stop = re.search(r"\[tour\] (.*)", line)
        if not stop:
            continue
        name = stop[1].strip()
        print(f"{time.time() - start:7.2f} {name}", flush=True)
        # When each stop was heard, on the film's own clock: `film_frames.py` finds its place by it.
        clock["marks"].append([name, time.time()])
        number += 1
        # A cold simulator can take minutes to open the app: the walk is timed from its first stop.
        first = first or time.time()
        slug = re.sub(r"[^a-z0-9]+", "-", name.lower()).strip("-")[:40]
        run("xcrun", "simctl", "io", udid, "screenshot", "--type=jpeg", str(OUT / f"{number:02d}-{slug}.jpg"), check=False)
        ack.write_text(str(number))
        if name == "end" or name == "broken" or time.time() - first > float(os.environ.get("TOUR_SECONDS", 600)):
            break
film.send_signal(2)
try:
    # A slow runner needs minutes to write the film down.
    film.wait(timeout=240)
except subprocess.TimeoutExpired:
    film.kill()
    print("the film was not finished", flush=True)
# Still printing the film's last line when the script ends, it takes the whole job down.
watcher.join(timeout=10)
(OUT / "marks.json").write_text(json.dumps(clock))
if number and name in ("end", "broken"):
    pass
elif not clock["marks"] or time.time() - first < float(os.environ.get("TOUR_SECONDS", 600)):
    # The app went away before the walk was over: why, into the job's log.
    print("the app left before the end of the walk", flush=True)
    print("\n".join((OUT / "console.txt").read_text(errors="replace").splitlines()[-60:]), flush=True)
    time.sleep(20)
    reports = sorted(Path.home().glob("Library/Logs/DiagnosticReports/Hexbound*.ips"), key=lambda f: f.stat().st_mtime)
    if reports:
        head, _, body = reports[-1].read_text(errors="replace").partition("\n")
        report = json.loads(body)
        print("CRASH", report.get("exception"), report.get("termination"), report.get("asi"), flush=True)
        for frame in report["threads"][report.get("faultingThread", 0)]["frames"][:40]:
            image = report["usedImages"][frame["imageIndex"]].get("name", "?")
            print("   ", image, frame.get("symbol", hex(frame["imageOffset"])), frame.get("sourceFile", ""), frame.get("sourceLine", ""), flush=True)
console.terminate()
