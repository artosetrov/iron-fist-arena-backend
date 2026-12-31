#!/usr/bin/env python3
"""Runs the battle bench (`BattleBenchView`) on a simulator and keeps what it says.

usage: battle_bench.py <app> <fights.json> <folder for the results> <name of this run>
       BENCH_FIGHTS=6             fights in a row
       BENCH_MODEL="iPhone SE"    another phone, if this Mac has it
       BENCH_STOPS=2,100          after these fights `leaks`, `heap` and `footprint` look at the app
       BENCH_SAMPLE=1             `sample` listens to the whole of these fights; it slows the app
                                  a little: not in the run whose times are compared
       BENCH_XCTRACE=1            Instruments' Time Profiler on the first fight, if this Mac lets it
       BENCH_SECONDS=1800         the longest the whole run may take

Every line of the app goes to `<name>.txt`, its `[bench]` lines to `<name>.jsonl`.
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
    """The newest iPhone Pro this Mac has a simulator for, or the one asked for."""
    devices = json.loads(run("xcrun", "simctl", "list", "devices", "available", "-j"))["devices"]
    wanted, best = os.environ.get("BENCH_MODEL"), None
    for runtime, found in devices.items():
        version = re.search(r"iOS-(\d+)-(\d+)", runtime)
        for device in found:
            model = device["name"].startswith(wanted) if wanted else re.fullmatch(r"iPhone (\d+) Pro", device["name"])
            if version and model:
                key = (int(version[1]), int(version[2]), 0 if wanted else int(model[1]))
                if best is None or key > best[0]:
                    best = (key, device["udid"], device["name"])
    if best is None:
        sys.exit("no such simulator")
    print("on", best[2], "iOS", ".".join(map(str, best[0][:2])), flush=True)
    return best[1]


bundle = plistlib.loads((APP / "Info.plist").read_bytes())["CFBundleIdentifier"]
udid = phone()
run("xcrun", "simctl", "boot", udid, check=False)
run("xcrun", "simctl", "bootstatus", udid, "-b")
run("xcrun", "simctl", "uninstall", udid, bundle, check=False)
run("xcrun", "simctl", "install", udid, str(APP))
# The first launch of a fresh copy unpacks and links; it is not the fight's business.
run("xcrun", "simctl", "launch", udid, bundle, check=False)
time.sleep(15)
run("xcrun", "simctl", "terminate", udid, bundle, check=False)

ack = OUT / f"{NAME}.ack"
ack.write_text("0")
for key, value in {"BATTLE_BENCH": COUNT, "BATTLE_BENCH_FIGHTS": str(FIGHTS), "BATTLE_BENCH_STOPS": STOPS,
                   "BATTLE_BENCH_ACK": str(ack), "BATTLE_BENCH_NET": os.environ.get("BENCH_NET", "120")}.items():
    os.environ["SIMCTL_CHILD_" + key] = value
console = subprocess.Popen(["xcrun", "simctl", "launch", "--console-pty", "--terminate-running-process", udid, bundle],
                           stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace", bufsize=1)


def pid() -> str | None:
    found = run("pgrep", "-f", f"{udid}.*{APP.name}/{APP.stem}", check=False).split()
    return found[0] if found else None


def look(fight: int) -> None:
    """What the memory tools say about the app while it stands between two fights."""
    process = pid()
    if process:
        for tool, args in {"footprint": ["footprint", process], "heap": ["heap", "-s", process],
                           "leaks": ["leaks", process], "vmmap": ["vmmap", "-summary", process]}.items():
            (OUT / f"{NAME}-{tool}-{fight}.txt").write_text(run(*args, check=False, timeout=300))
    ack.write_text(str(fight))


listening: list[subprocess.Popen] = []
end = threading.Timer(LIMIT, console.terminate)
end.start()
start, fights, done = time.time(), 0, False
with open(OUT / f"{NAME}.txt", "w") as log, open(OUT / f"{NAME}.jsonl", "w") as kept:
    for line in console.stdout:
        log.write(f"{time.time() - start:8.2f} {line}")
        log.flush()
        if "[bench]" not in line:
            continue
        said = json.loads(line[line.index("{"):])
        kept.write(json.dumps(said) + "\n")
        kept.flush()
        if "fight" in said:
            fights = said["fight"]
            clash = said.get("parts", {}).get("clash", {})
            print(f"{time.time() - start:7.0f} s  {NAME} fight {fights}:", said.get("error") or
                  f"{said['rounds']} rounds, {said['footprint']:.0f} MB, main {clash['main']['p50']}/{clash['main']['p95']}/{clash['main']['max']} ms, "
                  f"cpu {clash['cpu']}, late {clash['late']} of {clash['frame']['n']:.0f}", flush=True)
        if "begin" in said or "fight" in said:
            coming = fights + 1
            process = pid()
            if process and coming in SAMPLE:
                listening.append(subprocess.Popen(["sample", process, "75", "2", "-mayDie", "-file", str(OUT / f"{NAME}-sample-{coming}.txt")],
                                                  stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL))
            if process and coming == 1 and os.environ.get("BENCH_XCTRACE"):
                listening.append(subprocess.Popen(
                    ["xcrun", "xctrace", "record", "--template", "Time Profiler", "--attach", process, "--time-limit", "60s",
                     "--output", str(OUT / f"{NAME}.trace")],
                    stdout=open(OUT / f"{NAME}-xctrace.txt", "w"), stderr=subprocess.STDOUT))
        if "stop" in said:
            look(said["stop"])
        if "end" in said or ("error" in said and "fight" not in said):
            done = "end" in said
            break
end.cancel()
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
console.terminate()
run("xcrun", "simctl", "terminate", udid, bundle, check=False)
sys.exit(0 if done else 1)
