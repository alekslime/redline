#!/usr/bin/env python3
"""Cuts seamless engine loops out of a recording of an engine that changes speed.

Usage: tools/make_engine_loops.py <recording> <rpm list> <output folder> <prefix>
The rpm list has a line per moment: seconds, rpm. A rough one is enough: the exact speed is found in the sound.
Needs ffmpeg. The loops and their speeds are printed; they go into EngineSound.SETS.

How it works: two turns of the crank are one cycle, after which every cylinder has fired once and the sound
repeats. The length of each cycle is measured, the sound is stretched so that all cycles are equally long, and
a whole number of them is cut out. The last cycle fades over into the one before the first."""
import array, math, subprocess, sys, wave

RATE = 44100
# For every set (the prefix): how many seconds the sound is ahead of the picture, and the loops to cut:
# name, from, to (seconds), how many cycles at most
SETS = {
    "v8": (0.0, [
        ("idle", 1.0, 4.6, 24),
        ("on28", 13.05, 13.50, 99), ("on36", 13.45, 13.95, 99), ("on46", 13.95, 14.45, 99),   # half a second each, see flat6 ("on51", 22.7, 23.6, 99),
        ("on57", 24.9, 26.1, 99), ("on63", 29.2, 31.2, 99),
        ("off19", 58.8, 60.0, 99), ("off25", 56.7, 57.9, 99), ("off32", 54.8, 55.8, 99), ("off40", 52.9, 53.7, 99),
        ("off48", 51.2, 52.0, 99), ("off55", 36.6, 37.9, 99), ("off61", 34.7, 35.5, 99)]),
    "flat6": (0.1, [
        ("idle", 16.6, 18.6, 99),
        # The rise from 2,800 to 8,200 rpm is quick: half-second windows, each flattened to one speed,
        # repeat less often than steady pieces of 0.2 s would, which buzzed
        ("on34", 22.30, 22.85, 99), ("on45", 22.72, 23.30, 99), ("on56", 23.12, 23.70, 99), ("on66", 23.55, 24.12, 99), ("on71", 30.3, 31.1, 99),
        ("on77", 32.0, 33.0, 99), ("on82", 42.9, 44.4, 99),
        ("off21", 97.0, 98.0, 99), ("off28", 95.1, 96.0, 99), ("off36", 93.1, 93.9, 99), ("off45", 91.1, 91.9, 99),
        ("off57", 89.2, 89.9, 99), ("off68", 84.6, 85.4, 99), ("off76", 75.0, 76.0, 99)]),
}
LOUDNESS = 0.17                 # every loop gets the same; EngineSound sets the volume


def load(path, rate, channels):
    raw = subprocess.run(["ffmpeg", "-v", "quiet", "-i", path, "-vn", "-ac", str(channels), "-ar", str(rate), "-f", "s16le", "-"],
                         capture_output=True).stdout
    return array.array("h", raw[:len(raw) // 4 * 4])


def rpm_at(table, t):
    for (a, ra), (b, rb) in zip(table, table[1:]):
        if a <= t <= b:
            return ra + (rb - ra) * (t - a) / (b - a)
    return table[-1][1]


def cycle_length(low, rate, t, guess):
    """Seconds after which the sound around `t` repeats, near `guess`. Also returns how well it does (0 to 1)."""
    n = int(guess * 2.0 * rate)
    start = int((t - guess * 1.5) * rate)
    found = []
    for lag in range(int(guess * 0.93 * rate), int(guess * 1.07 * rate) + 2):
        a, b = low[start:start + n], low[start + lag:start + lag + n]
        ab = sum(x * y for x, y in zip(a, b))
        found.append((ab / math.sqrt(sum(x * x for x in a) * sum(y * y for y in b) + 1.0), lag))
    best = max(range(len(found)), key=lambda i: found[i][0])
    lag = float(found[best][1])
    if 0 < best < len(found) - 1:          # the peak lies between two samples
        l, m, r = found[best - 1][0], found[best][0], found[best + 1][0]
        lag += 0.5 * (l - r) / (l - 2 * m + r)
    return lag / rate, found[best][0]


def main():
    path, rpm_path, out, prefix = sys.argv[1:5]
    table = [tuple(map(float, line.split()[:2])) for line in open(rpm_path) if line.strip()]
    low_rate = 8000
    low = load(path, low_rate, 1)
    full = load(path, RATE, 2)
    ahead, cuts = SETS[prefix]
    for name, t0, t1, most in cuts:
        # The edges of the cycles, one after the other
        edges, quality, t = [t0], [], t0
        speeds = []
        while t < t1 and len(edges) <= most + 1:
            guess = 120.0 / rpm_at(table, t + ahead)
            length, fit = cycle_length(low, low_rate, t, guess)
            speeds.append((t, length, fit))
            t += length
            edges.append(t)
        # A smooth line through the measured lengths, so one bad measurement can't bend the pitch
        n = len(speeds)
        weight = [max(s[2], 0.01) ** 4 for s in speeds]
        mean_i = sum(w * i for i, w in enumerate(weight)) / sum(weight)
        hertz = [1.0 / s[1] for s in speeds]
        mean_h = sum(w * h for w, h in zip(weight, hertz)) / sum(weight)
        slope = sum(w * (i - mean_i) * (h - mean_h) for i, (w, h) in enumerate(zip(weight, hertz))) \
            / max(sum(w * (i - mean_i) ** 2 for i, w in enumerate(weight)), 1e-9)
        edges = [t0]
        for i in range(n):
            edges.append(edges[-1] + 1.0 / (mean_h + slope * (i - mean_i)))
        period = int(round(RATE / mean_h))
        # Stretch: every cycle becomes `period` samples
        sides = []
        for ch in (0, 1):
            flat = []
            for i in range(n):
                a, b = edges[i] * RATE, edges[i + 1] * RATE
                for k in range(period):
                    x = a + (b - a) * k / period
                    j = int(x)
                    f = x - j
                    p0, p1, p2, p3 = (full[(j + d) * 2 + ch] for d in (-1, 0, 1, 2))
                    flat.append(p1 + 0.5 * f * (p2 - p0 + f * (2 * p0 - 5 * p1 + 4 * p2 - p3 + f * (3 * (p1 - p2) + p3 - p0))))
            # The first cycle is only there to fade the end into
            for k in range(period):
                f = k / period
                flat[-period + k] = flat[-period + k] * math.cos(f * math.pi / 2) ** 2 + flat[k] * math.sin(f * math.pi / 2) ** 2
            sides.append(flat[period:])
        loud = math.sqrt(sum(x * x for s in sides for x in s) / len(sides[0]) / 2) / 32768
        peak = max(abs(x) for s in sides for x in s) / 32768
        gain = min(LOUDNESS / loud, 0.98 / peak)
        data = array.array("h", (int(s[i] * gain) for i in range(len(sides[0])) for s in sides))
        with wave.open("%s/%s_%s.wav" % (out, prefix, name), "wb") as w:
            w.setnchannels(2)
            w.setsampwidth(2)
            w.setframerate(RATE)
            w.writeframes(data.tobytes())
        rpm = RATE / period * 120.0
        print("%-6s %6.0f rpm (gauge %5.0f)  %2d cycles  %.2f s  repeats %.2f  gain %.2f" % (
            name, rpm, rpm_at(table, (t0 + t1) / 2 + ahead), n - 1, len(sides[0]) / RATE, sum(s[2] for s in speeds) / n, gain))


main()
