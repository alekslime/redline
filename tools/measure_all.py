#!/usr/bin/env python3
"""Measures the computer's laps for every car on every circuit, in the dry, wet and snow, on all cores at once,
and writes them into the game: LapTargets.TIMES (scripts/race/lap_targets.gd), which the medals and qualifying
use, and each car's lap_seconds (the dry lap at Silverstone). One Godot runs each car, circuit and weather, so
every core always has work. Each Godot gets a user folder of its own, so your saves are not touched.

Run from the project folder:
    python tools/measure_all.py --godot <path to godot> [--cars 0,3,4] [--tracks 0,1] [--roads dry] [--jobs 8] [--write]
Without --write it only prints. --roads measures only those weathers; a car keeps the times it has for the others.
--guess-weather fills a car's missing wet and snow laps on the circuits named in --tracks from its dry lap there,
times its own wet/dry and snow/dry share on the circuits where all three were measured (all cars' share if it has
none). It measures nothing and can be run alone: a quick stand-in until there is time to measure them. Needs Python 3 alone. A run of all 21 cars on both circuits takes about half an
hour on 8 cores.
"""
import argparse, os, re, shutil, subprocess, sys, tempfile, time
from concurrent.futures import ThreadPoolExecutor, as_completed

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ROADS = ["dry", "wet", "snow"]
TIMEOUT = 40 * 60          # seconds for one job; a hung Godot is stopped after this


def project_list(name):
    """The res:// paths in a const array of game_settings.gd, in order."""
    text = open(os.path.join(ROOT, "scripts/race/game_settings.gd"), encoding="utf-8").read()
    body = re.search(r"const %s(?:: Array\[String\])? :?= \[(.*?)\]" % name, text, re.S).group(1)
    return re.findall(r'"(res://[^"]+)"', body)


def res(path):
    return os.path.join(ROOT, path.replace("res://", ""))


def records_of(track_path):
    m = re.search(r'^records = "([^"]+)"', open(res(track_path), encoding="utf-8").read(), re.M)
    return m.group(1) if m else "silverstone"          # TrackSpec's default


def run_job(godot, track, car, road):
    home = tempfile.mkdtemp(prefix="redline_measure_")
    env = dict(os.environ, APPDATA=home, XDG_DATA_HOME=home)
    cmd = [godot, "--headless", "--fixed-fps", "60", "--path", ROOT, "-s", "tools/measure_laps.gd", "--",
           "track=%d" % track, "from=%d" % car, "to=%d" % car, "roads=" + road]
    try:
        out = subprocess.run(cmd, env=env, capture_output=True, text=True, errors="replace", timeout=TIMEOUT).stdout
    except subprocess.TimeoutExpired:
        out = ""
    finally:
        shutil.rmtree(home, ignore_errors=True)
    m = re.search(r'%s = (-?[\d.]+)' % road, out)
    leaned = [l for l in out.splitlines() if l.startswith("LEANED")] + ["(put back %d times)" % out.count("put back:")] * ("put back:" in out)
    return track, car, road, (float(m.group(1)) if m else None), leaned


TARGETS = os.path.join(ROOT, "scripts/race/lap_targets.gd")


def read_targets():
    """TIMES as {circuit: {car: {road: seconds}}}."""
    out = {}
    for key, body in re.findall(r'^\t"([^"]+)": \{(.*?)^\t\},', open(TARGETS, encoding="utf-8").read(), re.S | re.M):
        for car, laps in re.findall(r'^\t\t"([^"]+)": \{([^}]*)\},', body, re.M):
            out.setdefault(key, {})[car] = {r: float(v) for r, v in re.findall(r"(\w+) = ([\d.]+)", laps)}
    return out


def put_targets(key, name, times):
    """Writes one car's laps on one circuit, keeping the weathers not given."""
    text = open(TARGETS, encoding="utf-8").read()
    start = text.index('\t"%s": {' % key)
    end = text.index("\n\t},", start)
    block = text[start:end]
    old = read_targets().get(key, {}).get(name, {})
    old.update({r: v for r, v in times.items() if v and v > 0})
    line = '\t\t"%s": {%s},' % (name, ", ".join("%s = %.1f" % (r, old[r]) for r in ROADS if r in old))
    block, n = re.subn(r'\t\t"%s": \{[^}]*\},' % re.escape(name), lambda _: line, block)
    if n == 0:
        block += "\n" + line
    open(TARGETS, "w", encoding="utf-8", newline="\n").write(text[:start] + block + text[end:])


def write_targets(results, cars, tracks):
    for t, by_car in results.items():
        for c, times in by_car.items():
            name = os.path.basename(cars[c])[:-5]
            missing = [r for r, v in times.items() if not v or v <= 0]
            if missing:
                print("  not written, no lap: %s %s %s" % (records_of(tracks[t]), name, " ".join(missing)))
            put_targets(records_of(tracks[t]), name, times)


def guess_weather(cars, tracks, which_tracks):
    """Fills missing wet and snow laps from the dry lap and the car's own shares elsewhere."""
    times = read_targets()
    guessed = {records_of(tracks[t]) for t in which_tracks}
    share = {}                                           # car -> road -> [lap / dry lap, ...]
    for key, by_car in times.items():
        if key in guessed:
            continue
        for name, laps in by_car.items():
            if all(laps.get(r, 0) > 0 for r in ROADS):
                for r in ROADS[1:]:
                    share.setdefault(name, {}).setdefault(r, []).append(laps[r] / laps["dry"])
    every = {r: [x for s in share.values() for x in s.get(r, [])] for r in ROADS[1:]}
    for key in sorted(guessed):
        for name, laps in sorted(times.get(key, {}).items()):
            if laps.get("dry", 0) <= 0:
                continue
            new = {}
            for r in ROADS[1:]:
                if laps.get(r, 0) <= 0:
                    mine = share.get(name, {}).get(r) or every[r]
                    new[r] = laps["dry"] * sum(mine) / len(mine)
            if new:
                put_targets(key, name, new)
                print("  guessed %s %s: %s" % (key, name, ", ".join("%s %.1f" % kv for kv in new.items())))


def write_lap_seconds(results, cars, tracks):
    for t, by_car in results.items():
        if records_of(tracks[t]) != "silverstone":
            continue
        for c, times in by_car.items():
            dry = times.get("dry")
            if not dry or dry <= 0:
                continue
            path = res(cars[c])
            text = open(path, encoding="utf-8").read()
            new, n = re.subn(r"^lap_seconds = [\d.]+$", "lap_seconds = %.1f" % dry, text, flags=re.M)
            if n == 1:
                open(path, "w", encoding="utf-8", newline="\n").write(new)


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    ap.add_argument("--cars", help="car numbers, e.g. 0,3,4 (all when left out)")
    ap.add_argument("--tracks", default=None, help="circuit numbers, e.g. 0,1 (all when left out)")
    ap.add_argument("--jobs", type=int, default=os.cpu_count() or 4)
    ap.add_argument("--roads", default=",".join(ROADS), help="weathers, e.g. dry,wet (all when left out)")
    ap.add_argument("--write", action="store_true", help="put the times into lap_targets.gd and the cars")
    ap.add_argument("--guess-weather", action="store_true", help="only fill missing wet and snow laps (see above)")
    a = ap.parse_args()
    cars, tracks = project_list("CARS"), project_list("TRACKS")
    which_cars = [int(x) for x in a.cars.split(",")] if a.cars else list(range(len(cars)))
    which_tracks = [int(x) for x in a.tracks.split(",")] if a.tracks else list(range(len(tracks)))
    if a.guess_weather:
        guess_weather(cars, tracks, which_tracks)
        return
    roads = [r for r in a.roads.split(",") if r in ROADS]
    jobs = [(t, c, r) for c in which_cars for t in which_tracks for r in roads]
    print("%d laps to measure on %d cores" % (len(jobs), a.jobs))
    began = time.time()
    results = {}
    with ThreadPoolExecutor(a.jobs) as pool:
        futures = [pool.submit(run_job, a.godot, t, c, r) for t, c, r in jobs]
        for done, f in enumerate(as_completed(futures), 1):
            t, c, r, secs, leaned = f.result()
            results.setdefault(t, {}).setdefault(c, {})[r] = secs
            print("  %3d/%d  %4.0f s  %-11s %-22s %-4s %s %s" % (done, len(jobs), time.time() - began,
                  records_of(tracks[t]), os.path.basename(cars[c])[:-5], r,
                  "%.1f" % secs if secs and secs > 0 else "FAILED", " ".join(leaned)))
            sys.stdout.flush()
    for t in sorted(results):
        print("\t\"%s\": {" % records_of(tracks[t]))
        for c in sorted(results[t]):
            x = results[t][c]
            print('\t\t"%s": {%s},' % (os.path.basename(cars[c])[:-5],
                  ", ".join("%s = %s" % (r, "%.1f" % x[r] if x.get(r) else "?") for r in roads)))
    if a.write:
        write_targets(results, cars, tracks)
        write_lap_seconds(results, cars, tracks)
        print("written into scripts/race/lap_targets.gd and the cars' lap_seconds")
    print("took %.0f minutes" % ((time.time() - began) / 60))


if __name__ == "__main__":
    main()
