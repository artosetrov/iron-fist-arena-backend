#!/usr/bin/env python3
"""Runs the battle bench (`BattleBenchView`) on a simulator and keeps what it says.

usage: battle_bench.py <app> <fights.json> <folder for the results> <name of this run>
       BENCH_FIGHTS=6             fights in a row
       BENCH_FROM=1               the first of them
       BENCH_MODEL="iPhone 11"    another phone, by its full name; made if this Mac has none
       BENCH_SYSTEM=17            on this iOS, not the newest
       BENCH_STOPS=2,100          after these fights `leaks`, `heap` and `footprint` look at the app
       BENCH_SAMPLE=1             `sample` listens to the whole of these fights; it slows the app
                                  a little: not in the run whose times are compared
       BENCH_XCTRACE=1            Instruments' Time Profiler on the first fight, if this Mac lets it
       BENCH_CENSUS=1             counts the layers that are drawn aside, for the GPU's share of the work
       BENCH_STALLS=1             asks who held the main thread at every late frame: `<name>-late.jsonl`
       BENCH_MALLOC=1             remembers who asked for each piece of memory: `leaks` can name him then
       BENCH_KEPT=<class>         at the stops: who holds some of the objects of this class
       BENCH_FILM=1               films the run, for `battle_bench_film.py`: the look is compared by eye
       BENCH_SECONDS=1800         the longest the whole run may take

BENCH_ARGS: more launch arguments, `-graphics.crowd <false/>` for a duel without its stands.
Every line of the app goes to `<name>.txt`, its `[bench]` lines to `<name>.jsonl`.
"""
import json
import os
import plistlib
import re
import signal
import subprocess
import sys
import threading
import time
from pathlib import Path

APP, FIGHTS, OUT, NAME = Path(sys.argv[1]), Path(sys.argv[2]).resolve(), Path(sys.argv[3]).resolve(), sys.argv[4]
OUT.mkdir(parents=True, exist_ok=True)
COUNT = os.environ.get("BENCH_FIGHTS", "6")
STOPS = os.environ.get("BENCH_STOPS", "")
SAMPLE = {int(n) for n in os.environ.get("BENCH_SAMPLE", "").split(",") if n}
LIMIT = float(os.environ.get("BENCH_SECONDS", 1800))


def run(*args: str, check: bool = True, timeout: float | None = None) -> str:
    try:
        return subprocess.run(args, check=check, capture_output=True, text=True, errors="replace", timeout=timeout).stdout
    except subprocess.TimeoutExpired as late:
        return f"not done in {late.timeout} s"


def phone() -> str:
    """The newest iPhone Pro this Mac has a simulator for, or the one asked for: made, if there is none."""
    here = json.loads(run("xcrun", "simctl", "list", "-j"))
    wanted, best, major = os.environ.get("BENCH_MODEL"), None, os.environ.get("BENCH_SYSTEM")
    for runtime, found in here["devices"].items():
        version = re.search(r"iOS-(\d+)-(\d+)", runtime)
        for device in found:
            model = device["name"] == wanted if wanted else re.fullmatch(r"iPhone (\d+) Pro", device["name"])
            if version and model and device.get("isAvailable", True) and major in (None, version[1]):
                key = (int(version[1]), int(version[2]), 0 if wanted else int(model[1]))
                if best is None or key > best[0]:
                    best = (key, device["udid"], device["name"])
    if best is None:
        kind = next((d["identifier"] for d in here["devicetypes"] if d["name"] == wanted), None)
        systems = [r for r in here["runtimes"] if r.get("isAvailable") and "iOS" in r["identifier"]
                   and any(d["identifier"] == kind for d in r.get("supportedDeviceTypes", []))
                   and major in (None, r["version"].split(".")[0])]
        if not kind or not systems:
            sys.exit(f"no such simulator; there are {', '.join(d['name'] for d in here['devicetypes'] if 'iPhone' in d['name'])}")
        system = max(systems, key=lambda r: [int(n) for n in r["version"].split(".")])
        best = ([int(n) for n in system["version"].split(".")], run("xcrun", "simctl", "create", wanted, kind, system["identifier"]).strip(), wanted)
    print("on", best[2], "iOS", ".".join(map(str, best[0][:2])), flush=True)
    return best[1]


def boot() -> str:
    """The phone, awake. On a fresh runner it may hang on its way: then it is wiped and woken again."""
    chosen = phone()
    for attempt in range(4):
        began = time.time()
        said = run("xcrun", "simctl", "bootstatus", chosen, "-b", check=False, timeout=420).strip().splitlines()
        states = json.loads(run("xcrun", "simctl", "list", "devices", "-j"))["devices"].values()
        state = next(d["state"] for found in states for d in found if d["udid"] == chosen)
        print(f"{state} after {time.time() - began:.0f} s", "" if state == "Booted" else said[-6:], flush=True)
        if state == "Booted":
            return chosen
        run("xcrun", "simctl", "shutdown", chosen, check=False, timeout=120)
        run("killall", "-9", "com.apple.CoreSimulator.CoreSimulatorService", check=False)
        run("xcrun", "simctl", "erase", chosen, check=False, timeout=120)
    sys.exit("the simulator does not wake")


bundle = plistlib.loads((APP / "Info.plist").read_bytes())["CFBundleIdentifier"]
udid = ""
ack = OUT / f"{NAME}.ack"
ack.write_text("0")
wishes = {"BATTLE_BENCH": COUNT, "BATTLE_BENCH_FIGHTS": str(FIGHTS), "BATTLE_BENCH_STOPS": STOPS, "BATTLE_BENCH_ACK": str(ack),
          "BATTLE_BENCH_FROM": os.environ.get("BENCH_FROM", "1"), "BATTLE_BENCH_NET": os.environ.get("BENCH_NET", "120"),
          **{f"BATTLE_BENCH_{w}": "1" for w in ("CENSUS", "STALLS") if os.environ.get(f"BENCH_{w}")},
          **({"MallocStackLogging": "lite"} if os.environ.get("BENCH_MALLOC") else {})}


def film() -> subprocess.Popen:
    """The camera, once it runs. When it began to, and what the app said when: `<name>-film.json`."""
    camera = subprocess.Popen(["xcrun", "simctl", "io", udid, "recordVideo", "--codec=h264", "--force", str(OUT / f"{NAME}.mp4")],
                              stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace")
    rolling = threading.Event()

    def listen() -> None:
        for line in camera.stdout:
            print("camera:", line.rstrip(), flush=True)
            if "Recording started" in line and not rolling.is_set():
                marks.append(["film", time.time()])
                rolling.set()

    threading.Thread(target=listen, daemon=True).start()
    if not rolling.wait(90):
        print("the camera has not started in 90 s", flush=True)
        marks.append(["film", time.time()])
    return camera


def launch() -> subprocess.Popen:
    """The app in the phone, and what it says. A fresh runner's phone may go down again by itself: then all over."""
    global udid
    for attempt in range(4):
        udid = boot()
        run("xcrun", "simctl", "uninstall", udid, bundle, check=False)
        run("xcrun", "simctl", "install", udid, str(APP), check=False)
        # The first launch of a fresh copy unpacks and links; it is not the fight's business.
        run("xcrun", "simctl", "launch", udid, bundle, check=False)
        time.sleep(15)
        run("xcrun", "simctl", "terminate", udid, bundle, check=False)
        if os.environ.get("BENCH_FILM") and not cameras:
            cameras.append(film())
        # Asked three times already: "Want a Heads-Up?" must not lie over the fights.
        app = subprocess.Popen(["xcrun", "simctl", "launch", "--console-pty", "--terminate-running-process", udid, bundle,
                                "-push_soft_prompt_ask_count", "3", *os.environ.get("BENCH_ARGS", "").split()],
                               stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace", bufsize=1,
                               env={**os.environ, **{f"SIMCTL_CHILD_{name}": value for name, value in wishes.items()}})
        time.sleep(5)
        if app.poll() is None:
            return app
        print("it did not start:", app.stdout.read()[-300:], flush=True)
    sys.exit("the app does not start")


marks: list[list] = []
cameras: list[subprocess.Popen] = []
console = launch()


def pid() -> str | None:
    found = run("pgrep", "-f", f"{udid}.*{APP.name}/{APP.stem}", check=False).split()
    return found[0] if found else None


def kept_by(process: str, kind: str) -> list[str]:
    """Who holds some of the objects of this kind that are still there."""
    found = sorted(set(re.findall(r"0x[0-9a-f]{6,}", run("heap", process, f"--addresses={kind}", check=False, timeout=120))))
    said = [f"{len(found)} of {kind}"]
    for address in found[len(found) // 8 :: max(1, len(found) // 4)][:4]:
        said += [f"===== {address}", run("leaks", f"--traceTree={address}", process, check=False, timeout=90)[-7000:]]
    return said


def look(fight: int) -> None:
    """What the memory tools say about the app while it stands between two fights."""
    process = pid()
    if process:
        for tool, args in {"footprint": ["footprint", process], "heap": ["heap", "-s", process],
                           "leaks": ["leaks", process], "vmmap": ["vmmap", "-summary", process]}.items():
            (OUT / f"{NAME}-{tool}-{fight}.txt").write_text(run(*args, check=False, timeout=300))
        if kind := os.environ.get("BENCH_KEPT"):
            (OUT / f"{NAME}-kept-{fight}.txt").write_text("\n".join(kept_by(process, kind)))
    ack.write_text(str(fight))


listening: list[subprocess.Popen] = []
end = threading.Timer(LIMIT, console.terminate)
end.start()
start, fights, done = time.time(), 0, False
with open(OUT / f"{NAME}.txt", "w") as log, open(OUT / f"{NAME}.jsonl", "w") as kept, open(OUT / f"{NAME}-late.jsonl", "w") as late:
    for line in console.stdout:
        if "[bench]" not in line:
            log.write(f"{time.time() - start:8.2f} {line}")
            log.flush()
            continue
        said = json.loads(line[line.index("{"):])
        if "late" in said:
            late.write(json.dumps({"fight": fights, **said}) + "\n")
            continue
        log.write(f"{time.time() - start:8.2f} {line}")
        log.flush()
        kept.write(json.dumps(said) + "\n")
        kept.flush()
        marks.append([said.get("fight", next(iter(said))), time.time(), said.get("end", 0)])
        if "fight" in said:
            fights = said["fight"]
            clash = said.get("parts", {}).get("clash", {})
            print(f"{time.time() - start:7.0f} s  {NAME} fight {fights}:", said.get("error") or
                  f"{said['rounds']} rounds, {said['clash']} s a clash, {said['footprint']:.0f} MB,",
                  f"main {clash['main']['p50']}/{clash['main']['p95']}/{clash['main']['max']} ms, cpu {clash['cpu']}, "
                  f"{clash['frame']['n'] / max(0.1, clash['wall']):.0f} frames a second" if clash else "", flush=True)
        if "begin" in said or "fight" in said:
            coming = fights + 1
            process = pid()
            if process and coming in SAMPLE:
                listening.append(subprocess.Popen(["sample", process, "75", "2", "-mayDie", "-file", str(OUT / f"{NAME}-sample-{coming}.txt")],
                                                  stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL))
            if process and coming == 1 and os.environ.get("BENCH_XCTRACE"):
                listening.append(subprocess.Popen(
                    ["xcrun", "xctrace", "record", "--template", "Time Profiler", "--device", udid, "--attach", process, "--time-limit", "60s",
                     "--output", str(OUT / f"{NAME}.trace")],
                    stdout=open(OUT / f"{NAME}-xctrace.txt", "w"), stderr=subprocess.STDOUT))
        if "stop" in said:
            look(said["stop"])
        # A fight's own line tells how long its end took, too.
        if "fight" not in said and ("end" in said or "error" in said):
            done = "end" in said
            break
end.cancel()
for camera in cameras:
    camera.send_signal(signal.SIGINT)
    try:
        camera.wait(timeout=120)
    except subprocess.TimeoutExpired:
        camera.kill()
    (OUT / f"{NAME}-film.json").write_text(json.dumps(marks))
for tool in listening:
    try:
        tool.wait(timeout=240)
    except subprocess.TimeoutExpired:
        tool.kill()
if not done:
    print("the bench did not reach its end; its last words:", flush=True)
    print("\n".join((OUT / f"{NAME}.txt").read_text(errors="replace").splitlines()[-40:]), flush=True)
    time.sleep(20)
    reports = sorted(Path.home().glob(f"Library/Logs/DiagnosticReports/{APP.stem}*.ips"), key=lambda f: f.stat().st_mtime)
    if reports:
        _, _, body = reports[-1].read_text(errors="replace").partition("\n")
        report = json.loads(body)
        print("CRASH", report.get("exception"), report.get("termination"), report.get("asi"), flush=True)
        for frame in report["threads"][report.get("faultingThread", 0)]["frames"][:40]:
            image = report["usedImages"][frame["imageIndex"]].get("name", "?")
            print("   ", image, frame.get("symbol", hex(frame["imageOffset"])), frame.get("sourceFile", ""), frame.get("sourceLine", ""), flush=True)
# Swift's names as people write them.
stalls = OUT / f"{NAME}-late.jsonl"
if stalls.stat().st_size:
    plain = subprocess.run(["xcrun", "swift-demangle", "--simplified"], input=stalls.read_bytes(), capture_output=True).stdout
    stalls.write_bytes(plain or stalls.read_bytes())
else:
    stalls.unlink()
console.terminate()
run("xcrun", "simctl", "terminate", udid, bundle, check=False)
sys.exit(0 if done else 1)
