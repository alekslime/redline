#!/usr/bin/env python3
"""Writes server/leaderboard/boards.json: the cars with their class, and the computer's laps (scripts/race/lap_targets.gd),
by which the leaderboard's server knows what exists and which times are impossible. Run it after a new car, a new
circuit or new lap times, and publish the server again.

    python tools/make_boards.py
"""
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ROADS = ["dry", "wet", "snow"]

laps, track = {}, None
for line in (ROOT / "scripts/race/lap_targets.gd").read_text(encoding="utf-8").splitlines():
    if m := re.match(r'\t"(\w+)": \{$', line):
        track = laps.setdefault(m[1], {})
    elif m := re.match(r'\t\t"(\w+)": \{(.*)\}', line):
        times = dict(re.findall(r"(\w+) = ([\d.]+)", m[2]))
        track[m[1]] = [float(times[r]) for r in ROADS]

classes = {}
for m in re.finditer(r'\{id = "(\w+)".*?cars = \[(.*?)\]', (ROOT / "scripts/race/championship.gd").read_text(encoding="utf-8"), re.S):
    for car in re.findall(r'"(\w+)"', m[2]):
        classes[car] = m[1]

for name, cars in laps.items():
    assert set(cars) == set(classes), f"{name}: {set(cars) ^ set(classes)}"
out = ROOT / "server/leaderboard/boards.json"
out.write_text(json.dumps({"roads": ROADS, "classes": classes, "laps": laps}, separators=(",", ":")) + "\n", encoding="utf-8", newline="\n")
print(f"{len(laps)} circuits, {len(classes)} cars: {out.stat().st_size} bytes")
