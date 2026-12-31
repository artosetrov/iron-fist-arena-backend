#!/usr/bin/env python3
"""Puts runs of the battle bench side by side.

usage: battle_bench_report.py <run.jsonl> [<run.jsonl> …]
"""
import json
import sys
from pathlib import Path

PARTS = ["opening", "throwing", "choice", "clash", "finale"]
runs = {}
for path in map(Path, sys.argv[1:]):
    lines = [json.loads(line) for line in path.read_text().splitlines() if line.strip()]
    fights = [x for x in lines if "fight" in x and "error" not in x]
    end = next((x for x in lines if "end" in x and "fight" not in x), None)
    if fights:
        runs[path.stem] = (lines, fights, end)
if not runs:
    sys.exit("nothing to compare")

wide = max(16, *(len(name) + 2 for name in runs))


def row(title: str, cells: list[str]) -> None:
    print(f"{title:34}" + "".join(f"{cell:>{wide}}" for cell in cells))


def mean(values: list[float]) -> float:
    return sum(values) / len(values) if values else 0


row("", list(runs))
row("fights, broken", [f"{len(f)}, {sum('error' in x for x in l if 'fight' in x)}" for l, f, _ in runs.values()])
row("rounds", [str(sum(x["rounds"] for x in f)) for _, f, _ in runs.values()])
row("opening, s", [f"{mean([x['opening'] for x in f]):.2f}" for _, f, _ in runs.values()])
row("FIGHT to the next throw, s", [f"{sum(x['clash'] * x['rounds'] for x in f) / max(1, sum(x['rounds'] for x in f)):.2f}" for _, f, _ in runs.values()])
row("the end, s", [f"{mean([x['end'] for x in f]):.2f}" for _, f, _ in runs.values()])
row("memory first, last, most, MB", [f"{f[0]['footprint']:.0f} {f[-1]['footprint']:.0f} {max(x['peak'] for x in f):.0f}" for _, f, _ in runs.values()])
row("bodies a round: " , [""] * len(runs))
for body in sorted({b for _, f, _ in runs.values() for x in f for b in x.get("bodies", {})}):
    row("   " + body, [f"{sum(x.get('bodies', {}).get(body, 0) for x in f) / max(1, sum(x['rounds'] for x in f)):.1f}" for _, f, _ in runs.values()])
for name in sorted({n for _, _, e in runs.values() if e for n in e["reactions"]}):
    row(f"press: {name}, ms p50 / p95 / max", ["/".join(f"{e['reactions'][name][k]:.0f}" for k in ("p50", "p95", "max")) if e and name in e["reactions"] else "" for _, _, e in runs.values()])
row("a sound starts, ms p50 / p95 / max", ["/".join(f"{max([x['sounds'][k] for x in f if 'sounds' in x] or [0]):.1f}" for k in ("p50", "p95", "max")) for _, f, _ in runs.values()])
for part in PARTS:
    print(f"— {part}")
    cells = [(e or {}).get("parts", {}).get(part) for _, _, e in runs.values()]
    for title, take in {
        "main thread a frame, ms p50": lambda c: f"{c['main']['p50']:.2f}", "   p95": lambda c: f"{c['main']['p95']:.2f}",
        "   p99": lambda c: f"{c['main']['p99']:.2f}", "   max": lambda c: f"{c['main']['max']:.1f}",
        "   frames over 16.7 ms of work": lambda c: f"{c['heavy']} of {c['main']['n']:.0f}",
        "gaps over 25 / 50 / 100 ms": lambda c: f"{c['late']}/{c['over50']}/{c['over100']}",
        "   longest, ms": lambda c: f"{c['frame']['max']:.0f}", "hitch, ms a second": lambda c: f"{c['hitch']:.1f}",
        "all threads, cores": lambda c: f"{c['cpu']:.2f}",
    }.items():
        row("  " + title, [take(c) if c else "" for c in cells])
    if any(c and "gpu" in c for c in cells):
        for title, take in {
            "layers p50 / max": lambda g: f"{g['layers']['p50']:.0f}/{g['layers']['max']:.0f}",
            "drawn aside p50 / max": lambda g: f"{g['aside']['p50']:.0f}/{g['aside']['max']:.0f}",
            "   megapixels p50 / p95 / max": lambda g: "/".join(f"{g['aside_mp'][k]:.1f}" for k in ("p50", "p95", "max")),
            "drawn, megapixels p50 / max": lambda g: f"{g['drawn_mp']['p50']:.1f}/{g['drawn_mp']['max']:.1f}",
        }.items():
            row("  " + title, [take(c["gpu"]) if c and "gpu" in c else "" for c in cells])
        for name, c in zip(runs, cells):
            if c and "gpu" in c:
                for title, key in {"aside": "why_mp", "large": "large_mp"}.items():
                    print(f"     {name}, {title}: " + ", ".join(f"{k} {v}" for k, v in sorted(c["gpu"].get(key, {}).items(), key=lambda x: -x[1])[:18]))
for name, (_, _, end) in runs.items():
    for part in PARTS:
        sizes = (end or {}).get("parts", {}).get(part, {}).get("unpacked")
        if sizes:
            print(f"{name}, {part}, unpacked on the main thread: " + ", ".join(f"{size} x{n}" for size, n in sorted(sizes.items(), key=lambda x: -x[1])[:16]))
stayed = {name: {k: v for x in f[-1:] for k, v in x.get("stayed", {}).items()} for name, (_, f, _) in runs.items()}
row("stayed after the last fight", [json.dumps(stayed[name]) if stayed[name] else "nobody" for name in runs])
