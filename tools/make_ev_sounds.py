#!/usr/bin/env python3
"""Makes the sound of an electric car: there is no exhaust to simulate, so it is built from what an electric drive
really sends out, each part rising with the motor's speed:
  - the motor's own orders (4 pole pairs: 4, 8, 12 times a turn) and the whine of its 48 stator slots,
  - the reduction gears' mesh (23 and 61 teeth) and their first overtones,
  - the inverter: a switching tone near 9 kHz with side bands that move with the motor,
  - a little torque ripple once a turn, and a soft rush of air and cooling.
With throttle all of it is loud; without (regeneration) the whine is softer and the gears sing a little more.

Every loop lasts exactly one second and is made in the frequency domain at 1 Hz steps, so it repeats without a seam
and all loops run in step, as sim_engine.gd wants. Writes audio/<name>_*.wav and the entry in
scripts/sound/engine_clips.gd, like tools/make_engine_sim_sounds.py; the other entries stay as they are.

  python tools/make_ev_sounds.py [name ...]        (default: every car in CARS below)
"""
import os, re, sys, wave

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RATE = 44100
STEP = 1.12                    # each loop is this much faster than the one before, like the other engines
ON, OFF, IDLE, FAR = 13000.0, 4500.0, 5000.0, 0.17 * 32767     # RMS like the game's other engines
CARS = {"xiaomi_su7_ultra": {"seed": 7}}

# (order, loudness with throttle, without): order = cycles per turn of the motor
ORDERS = [(4, 0.30, 0.15), (8, 0.55, 0.25), (12, 0.20, 0.10), (48, 1.00, 0.45), (96, 0.30, 0.12),
          (23, 0.45, 0.55), (46, 0.20, 0.25), (61 / 2.65, 0.25, 0.30)]


def car(name):
    own = open(os.path.join(ROOT, "cars", name + ".tres"), encoding="utf-8").read()
    get = lambda k: float(re.search(r"^%s = ([\d.]+)" % k, own, re.M).group(1))
    return get("idle_rpm"), get("redline_rpm")


def loop(rpm, load, rng, quiet=False):
    """One second of sound at this motor speed; load 1 = throttle, 0 = coasting, None = standing still."""
    spec = np.zeros(RATE // 2 + 1, complex)

    def tone(hz, amp, width=0):
        k = int(round(hz))
        for d in range(-width, width + 1):           # a few neighbouring bins make it less pure, like a real whine
            if 20 <= k + d < RATE // 2 - 500:
                spec[k + d] += amp * (0.5 ** abs(d)) * np.exp(2j * np.pi * rng.random())
    turn = rpm / 60.0
    if load is None:                                  # standing: the inverter's hum and a cooling pump
        tone(9000, 0.08, 2)
        tone(120, 0.25, 1)
        tone(240, 0.10, 1)
    else:
        for order, a_on, a_off in ORDERS:
            a = a_on * load + a_off * (1 - load)
            tone(turn * order, a, 1)
        side = 0.10 + 0.12 * load                     # the inverter's tone and its side bands
        tone(9000, side, 2)
        for n in (1, 2):
            tone(9000 + 2 * n * turn * 4, side * 0.5 / n, 1)
            tone(9000 - 2 * n * turn * 4, side * 0.5 / n, 1)
    # Air and cooling: shaped noise, louder as the motor spins faster
    f = np.arange(spec.size)
    rush = (0.02 + 0.10 * min(rpm / 15000.0, 1.0)) * (load if load is not None else 0.2)
    shape = rush / np.sqrt(1 + (f / 800.0) ** 2) / np.sqrt(1 + (300.0 / np.maximum(f, 1)) ** 2)
    spec += shape * np.exp(2j * np.pi * rng.random(spec.size)) * np.sqrt(RATE / 2) / 60
    out = np.fft.irfft(spec, RATE)
    if load is not None:                              # torque ripple: once a turn, in whole cycles so it still loops
        t = np.arange(RATE) / RATE
        out *= 1 + 0.06 * np.sin(2 * np.pi * max(1, round(turn)) * t)
    return out


def rms(a):
    return float(np.sqrt(np.mean(a ** 2)))


def save(path, a):
    a = 32767.0 * np.tanh(a / 32767.0)
    s = np.round(a).astype(np.int16)
    with wave.open(path, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(np.stack([s, s], axis=1).tobytes())


def make(name):
    idle, top = car(name)
    rng = np.random.default_rng(CARS[name]["seed"])
    speeds = []
    r = idle * STEP
    while r < top * 1.02:
        speeds.append(round(r))
        r *= STEP
    text = '\t"%s": {\n\t\t"loops": [\n' % name
    save(os.path.join(ROOT, "audio", name + "_idle.wav"), loop(idle, None, rng) / rms(loop(idle, None, np.random.default_rng(1))) * IDLE)
    text += '\t\t\t["%s_idle", %.2f, 0],\n' % (name, idle)
    for bank, load, level in (("on", 1.0, ON), ("off", 0.0, OFF)):
        clips = {s: loop(s, load, rng) for s in speeds}
        mean = np.exp(np.mean([np.log(rms(c)) for c in clips.values()]))
        for s, c in clips.items():
            # Louder as it spins faster, but half as much as the sound itself grows, like the other engines
            gain = level * float(np.clip((rms(c) / mean) ** 0.5, 0.6, 1.4)) / rms(c)
            save(os.path.join(ROOT, "audio", "%s_%s%d.wav" % (name, bank, s)), c * gain)
            text += '\t\t\t["%s_%s%d", %.2f, %d],\n' % (name, bank, s, s, 1 if bank == "on" else 2)
    far = loop(top * 0.55, 0.8, rng)
    save(os.path.join(ROOT, "audio", name + "_far.wav"), far / rms(far) * FAR)
    text += '\t\t],\n\t\t"shifts": [\n\t\t],\n\t},\n'
    path = os.path.join(ROOT, "scripts/sound/engine_clips.gd")
    clips = open(path, encoding="utf-8").read()
    old = re.search(r'^\t"%s": \{\n.*?^\t\},\n' % name, clips, re.M | re.S)
    clips = clips[:old.start()] + text + clips[old.end():] if old else clips[:clips.rindex("}")] + text + "}\n"
    open(path, "w", encoding="utf-8", newline="\n").write(clips)
    print("made %s: %d loops" % (name, 2 * len(speeds) + 1))


if __name__ == "__main__":
    for n in sys.argv[1:] or list(CARS):
        make(n)
