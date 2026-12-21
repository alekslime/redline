"""Makes the game's sounds beside the engines: audio/fx/*.wav and *.ogg. Run from the project folder:

    python tools/make_sounds.py            everything
    python tools/make_sounds.py made       only the ones made here from nothing
    python tools/make_sounds.py recorded   only the ones cut from recordings

Two kinds:
- Made here, because the real sound is mostly physics or a plain tone: tyre roar, wind, kerb rumble, spray, gear
  whine, turbo, shifts, handbrake, air brakes, the menus. Loops are shaped in the frequency domain, so they repeat
  without a seam; the game turns them up and changes their pitch with speed, revs and boost.
- Cut from recordings on freesound.org, all CC0 (see SOURCES; the README credits them): crashes, scraping,
  gravel, snow, crowd, rain, birds, crickets, thunder. They are downloaded to sources/sounds/ the first time
  (Freesound's previews, which need no account), then cut, looped and levelled.

Needs numpy, scipy and ffmpeg (with libvorbis).
"""
import os, re, subprocess, sys, urllib.request, wave
import numpy as np
from scipy import signal

SR = 44100
OUT = "audio/fx"
RAW = "sources/sounds"
rng = np.random.default_rng(7)


# ------------------------------------------------------------------ helpers

def save_wav(name, x, peak=0.89):
    x = np.asarray(x, dtype=np.float64)
    m = np.max(np.abs(x))
    if m > 0:
        x = x / m * peak
    os.makedirs(OUT, exist_ok=True)
    with wave.open(f"{OUT}/{name}.wav", "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
    print(f"  {name}.wav  {len(x) / SR:.2f} s")


def save_ogg(name, x, peak=0.89, rms=None):
    x = np.asarray(x, dtype=np.float64)
    if rms is not None:                       # loops are levelled by loudness, then kept from clipping
        x = x * (rms / max(np.sqrt(np.mean(x ** 2)), 1e-9))
        m = np.max(np.abs(x))
        if m > 0.97:
            x = x / m * 0.97
    else:
        x = x / max(np.max(np.abs(x)), 1e-9) * peak
    os.makedirs(OUT, exist_ok=True)
    p = subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-",
                        "-c:a", "libvorbis", "-q:a", "5", f"{OUT}/{name}.ogg"], input=x.astype("<f4").tobytes())
    assert p.returncode == 0, name
    print(f"  {name}.ogg  {len(x) / SR:.2f} s")


def t_of(seconds):
    return np.arange(int(seconds * SR)) / SR


def shaped(seconds, gain_of_hz, seed=None):
    """Noise of exactly `seconds` with the spectrum gain_of_hz(f). Made in the frequency domain, so it loops."""
    n = int(seconds * SR)
    r = np.random.default_rng(seed) if seed is not None else rng
    spec = np.fft.rfft(r.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / SR)
    f[0] = 1.0
    spec *= gain_of_hz(f)
    spec[0] = 0
    return np.fft.irfft(spec, n)


def bump(f, centre, octaves, weight=1.0):
    """A smooth hill on a log-frequency axis."""
    return weight * np.exp(-0.5 * (np.log2(f / centre) / octaves) ** 2)


def periodic_wobble(seconds, parts, seed):
    """1 + slow changes that repeat with the loop: [(cycles per loop, depth), ...]."""
    t = t_of(seconds)
    r = np.random.default_rng(seed)
    m = np.ones_like(t)
    for k, depth in parts:
        m += depth * np.sin(2 * np.pi * k * t / seconds + r.uniform(0, 2 * np.pi))
    return m


def band(x, lo, hi, order=4):
    sos = signal.butter(order, [lo, hi], btype="band", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def low(x, hz, order=4):
    return signal.sosfilt(signal.butter(order, hz, btype="low", fs=SR, output="sos"), x)


def high(x, hz, order=4):
    return signal.sosfilt(signal.butter(order, hz, btype="high", fs=SR, output="sos"), x)


def decay(t, tau):
    return np.exp(-t / tau)


def bell(hz, seconds, partials=((1.0, 1.0, 1.0), (2.0, 0.45, 0.6), (2.76, 0.25, 0.4), (5.4, 0.08, 0.2))):
    """A small struck bell: (ratio, loudness, share of the length it rings) for each partial."""
    t = t_of(seconds)
    x = np.zeros_like(t)
    for ratio, a, ring in partials:
        x += a * np.sin(2 * np.pi * hz * ratio * t) * decay(t, seconds * ring / 4.0)
    return x * np.minimum(t / 0.002, 1.0)


def place(dst, src, at_seconds, gain=1.0):
    i = int(at_seconds * SR)
    j = min(len(dst), i + len(src))
    dst[i:j] += src[: j - i] * gain


# ------------------------------------------------------------------ made here

def made():
    print("made here:")
    # Tyre roar on asphalt at 100 km/h: the tread hums around 1 kHz, the road's grain rumbles below
    s = 4.0
    x = shaped(s, lambda f: bump(f, 950, 0.9) + bump(f, 110, 1.1, 0.75) + 0.12 * (f / 500) ** -0.5)
    x *= periodic_wobble(s, [(3, 0.1), (7, 0.06), (11, 0.05)], 1)
    save_wav("road", x, 0.6)

    # Wind at speed: a low rush with slow gusts and a little hiss on top
    s = 6.0
    x = shaped(s, lambda f: bump(f, 260, 1.3) + bump(f, 3200, 0.8, 0.06))
    x *= periodic_wobble(s, [(1, 0.3), (2, 0.15), (5, 0.08)], 2)
    save_wav("wind", x, 0.6)

    # Kerb rumble at 100 km/h: a tyre knocks over a ridge every 0.3 m, so 92.6 knocks a second.
    # The game raises the pitch with speed, which is how a real kerb sounds faster.
    knocks = 100
    s = knocks * 0.3 / (100 / 3.6)
    t = t_of(s)
    x = shaped(s, lambda f: bump(f, 70, 0.8, 0.6))     # the body booming along
    r = np.random.default_rng(3)
    one = t_of(s / knocks * 1.6)
    for k in range(knocks):
        hit = np.sin(2 * np.pi * 170 * one) * decay(one, 0.004) * r.uniform(0.75, 1.2)
        click = band(r.standard_normal(len(one)), 1500, 4500) * decay(one, 0.0012) * 0.5
        at = k * s / knocks
        wrapped = np.zeros_like(t)
        place(wrapped, hit + click, at)
        spill = int(at * SR) + len(one) - len(t)        # the end of the last knock goes round to the start
        if spill > 0:
            wrapped[:spill] += (hit + click)[len(one) - spill:]
        x += wrapped * 3.0
    save_wav("kerb", x, 0.7)

    # Spray from wet tyres: a fizzing hiss that flutters
    s = 4.0
    x = shaped(s, lambda f: bump(f, 4200, 1.0) + bump(f, 1500, 0.8, 0.4))
    x *= periodic_wobble(s, [(23, 0.15), (37, 0.12), (51, 0.08)], 4)
    save_wav("wet", x, 0.6)

    # Grass: the car bumping over soft ground, with the blades swishing along the floor
    s = 4.0
    x = shaped(s, lambda f: bump(f, 90, 1.0) + bump(f, 1800, 1.0, 0.25))
    x *= periodic_wobble(s, [(9, 0.35), (14, 0.25), (21, 0.2)], 5)
    save_wav("grass", x, 0.6)

    # Straight-cut gears: a hard tone at 1100 Hz (7000 rpm), its harmonics, and the mesh beating at 23 Hz
    s = 1.0
    t = t_of(s)
    x = (np.sin(2 * np.pi * 1100 * t) + 0.35 * np.sin(2 * np.pi * 2200 * t) + 0.12 * np.sin(2 * np.pi * 3300 * t)
         + 0.2 * np.sin(2 * np.pi * 1077 * t) + 0.2 * np.sin(2 * np.pi * 1123 * t))
    x += shaped(s, lambda f: bump(f, 1100, 0.15, 0.4), seed=6) * 0.6
    save_wav("whine", x, 0.5)

    # Turbo spooling: a whistle near 3 kHz with air rushing through it; the game bends its pitch with boost
    s = 1.0
    t = t_of(s)
    x = np.sin(2 * np.pi * 3000 * t) + 0.2 * np.sin(2 * np.pi * 6000 * t)
    x += shaped(s, lambda f: bump(f, 3000, 0.12) + bump(f, 1200, 1.0, 0.1), seed=8) * 1.2
    save_wav("turbo", x, 0.5)

    # Blow-off valve: a burst of air that falls in pitch; and a flutter, the valve chattering shut
    for k, (flutter, top, bottom, seconds) in enumerate([(0, 4500, 1200, 0.5), (18, 2400, 700, 0.6)]):
        t = t_of(seconds)
        noise = np.random.default_rng(10 + k).standard_normal(len(t))
        x = np.zeros_like(t)
        steps = 24
        for i in range(steps):          # the band slides down in steps, faded into each other
            centre = top * (bottom / top) ** (i / (steps - 1))
            part = band(noise, centre / 1.5, centre * 1.5, 2)
            w = np.exp(-0.5 * ((t / seconds * (steps - 1) - i) / 0.8) ** 2)
            x += part * w
        x *= np.minimum(t / 0.004, 1.0) * decay(t, seconds * 0.35)
        if flutter:
            x *= 0.55 + 0.45 * np.sign(np.sin(2 * np.pi * flutter * t * (1 - 0.4 * t / seconds)))
        save_wav(f"blowoff_{k}", x)

    # Gear shifts: the gearbox clunks, a metal click on top
    for k in range(3):
        r = np.random.default_rng(20 + k)
        t = t_of(0.16)
        thud = np.sin(2 * np.pi * r.uniform(90, 130) * t) * decay(t, 0.03)
        click = band(r.standard_normal(len(t)), 2500, 6500) * decay(t, 0.004) * 0.7
        ring = np.sin(2 * np.pi * r.uniform(1700, 2200) * t) * decay(t, 0.02) * 0.15
        save_wav(f"shift_{k}", thud + click + ring)

    # Handbrake: the ratchet clicking up the lever
    t = t_of(0.45)
    x = np.zeros_like(t)
    at = 0.0
    for i in range(7):
        one = t_of(0.03)
        c = band(rng.standard_normal(len(one)), 3000, 7000) * decay(one, 0.0018) + np.sin(2 * np.pi * 620 * one) * decay(one, 0.005) * 0.4
        place(x, c, at, 1.0 - i * 0.05)
        at += 0.05 - i * 0.004
    save_wav("handbrake", x)

    # Air brakes of the lorry and the bus letting go: a short pop, then a long hiss
    t = t_of(1.1)
    x = high(rng.standard_normal(len(t)), 2200) + 0.5 * band(rng.standard_normal(len(t)), 5000, 9000)
    x *= np.minimum(t / 0.015, 1.0) * decay(t, 0.35)
    x[: int(0.03 * SR)] += band(rng.standard_normal(int(0.03 * SR)), 300, 1500) * decay(t_of(0.03), 0.006) * 2
    save_wav("airbrake", x)

    # The springs hitting their stops on a big bump
    for k in range(2):
        r = np.random.default_rng(30 + k)
        t = t_of(0.3)
        x = (np.sin(2 * np.pi * r.uniform(48, 62) * t) * decay(t, 0.07) + 0.5 * np.sin(2 * np.pi * 140 * t) * decay(t, 0.025)
             + band(r.standard_normal(len(t)), 400, 2000) * decay(t, 0.006) * 0.4)
        save_wav(f"thump_{k}", x)

    # Menus and signals
    t = t_of(0.05)
    save_wav("ui_move", np.sin(2 * np.pi * 1760 * t) * decay(t, 0.012) * np.minimum(t / 0.001, 1), 0.5)
    t = t_of(0.035)
    save_wav("ui_tick", np.sin(2 * np.pi * 2350 * t) * decay(t, 0.007) * np.minimum(t / 0.0008, 1), 0.45)

    def pluck(hz, seconds=0.12):
        t = t_of(seconds)
        return (np.sin(2 * np.pi * hz * t) + 0.3 * np.sin(2 * np.pi * hz * 2 * t)) * decay(t, 0.035) * np.minimum(t / 0.002, 1)

    for name, notes in (("ui_confirm", (659.3, 987.8)), ("ui_back", (987.8, 659.3))):
        x = np.zeros(int(0.2 * SR))
        place(x, pluck(notes[0]), 0.0)
        place(x, pluck(notes[1]), 0.055)
        save_wav(name, x, 0.55)
    t = t_of(0.24)
    noise = rng.standard_normal(len(t))
    x = sum(band(noise, c / 1.4, c * 1.4, 2) * np.exp(-0.5 * ((t / 0.24 * 11 - i) / 0.9) ** 2)
            for i, c in enumerate(600 * 5 ** (np.arange(12) / 11)))
    save_wav("ui_car", x * np.sin(np.pi * t / 0.24), 0.45)
    save_wav("lap", bell(1318.5, 0.9), 0.6)
    x = np.zeros(int(1.4 * SR))
    for i, hz in enumerate((1318.5, 1661.2, 1975.5)):
        place(x, bell(hz, 1.1), i * 0.09)
    save_wav("best_lap", x, 0.6)
    x = np.zeros(int(2.0 * SR))
    for i, hz in enumerate((659.3, 987.8, 1318.5, 1661.2)):
        place(x, bell(hz, 1.8), i * 0.06)
    save_wav("finish", x, 0.65)
    # The start lights: a short beep for each red light, a long high one when they go out
    for name, hz, seconds in (("light", 440.0, 0.16), ("go", 880.0, 0.55)):
        t = t_of(seconds)
        edge = np.minimum(np.minimum(t / 0.006, (seconds - t) / 0.05), 1)
        x = np.sin(2 * np.pi * hz * t) + 0.25 * np.sin(2 * np.pi * hz * 2 * t) + 0.08 * np.sin(2 * np.pi * hz * 3 * t)
        save_wav(name, x * edge, 0.55)


# ------------------------------------------------------------------ recorded

## Freesound id: (author, title). All CC0 1.0.
SOURCES = {
    237375: ("squareal", "Car Crash"),
    592388: ("magnuswaker", "Car Crash (with Glass)"),
    151624: ("qubodup", "Clank Car Crash Collision"),
    332056: ("qubodup", "Fast Collision"),
    332058: ("qubodup", "Collision"),
    329516: ("LPA134", "Hood Impact"),
    321482: ("dslrguide", "Metal Hit 2"),
    340539: ("mickyman5000", "Car_Door_Hit.wav"),
    383794: ("deleted_user_7146007", "Metal Scraping on Concrete"),
    251662: ("OBXJohn", "Tires on Gravel Road 2"),
    71099: ("dunebuggy", "tires_snow_ice_slow.wav"),
    328623: ("timmyg62", "College Football Game.wav"),
    397434: ("FoolBoyMedia", "Crowd Cheer"),
    514550: ("Kinoton", "Countryside Ambience Spring"),
    175020: ("sengjinn", "AMBIENCE NIGHT FIELD CRICKET 01.wav"),
    194364: ("Dave Welsh", "Thunder Clap OWB KY 441x16.wav"),
    244053: ("lennyboy", "Thunder.ogg"),
    399656: ("bajko", "sfx_thunder blast.wav"),
    56311: ("Q.K.", "Rain_06.wav"),
}


def fetch(sid):
    path = f"{RAW}/{sid}.mp3"
    if not os.path.exists(path):
        os.makedirs(RAW, exist_ok=True)
        page = urllib.request.urlopen(urllib.request.Request(f"https://freesound.org/s/{sid}/", headers={"User-Agent": "Mozilla/5.0"})).read().decode()
        assert "publicdomain/zero" in page, f"{sid} is not CC0 any more"
        mp3 = re.search(r'data-mp3="([^"]*)"', page)[1].replace("-lq.mp3", "-hq.mp3")
        data = urllib.request.urlopen(urllib.request.Request(mp3, headers={"User-Agent": "Mozilla/5.0"})).read()
        open(path, "wb").write(data)
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-ac", "1", "-ar", str(SR), "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype="<f4").astype(np.float64)


def onset(x, share=0.25):
    """Where the sound really starts: a few ms before it first reaches `share` of its peak."""
    i = int(np.argmax(np.abs(x) > share * np.max(np.abs(x))))
    return max(0, i - int(0.004 * SR))


def cut(x, start, seconds, fade=0.15):
    y = x[int(start * SR): int((start + seconds) * SR)].copy()
    f = min(int(fade * SR), len(y))
    y[len(y) - f:] *= np.linspace(1, 0, f) ** 2
    y[: int(0.002 * SR)] *= np.linspace(0, 1, int(0.002 * SR))
    return y


def steadiest(x, seconds, skip=1.0):
    """The start of the `seconds` long part whose loudness changes least."""
    step = int(0.25 * SR)
    blocks = len(x) // step
    env = np.sqrt(np.mean((x[: blocks * step] ** 2).reshape(blocks, step), axis=1))     # loudness every 0.25 s
    n = int(seconds / 0.25)
    first = int(skip / 0.25)
    best, at = 1e9, first
    for i in range(first, len(env) - n - 4):
        w = env[i: i + n]
        v = np.std(np.log(w + 1e-6))
        if v < best:
            best, at = v, i
    return at * 0.25


def loop(x, start, seconds, xfade=0.5):
    """`seconds` of x from `start`, its end faded into its start so it repeats without a seam."""
    a = int(start * SR)
    n = int(seconds * SR)
    f = int(xfade * SR)
    y = x[a: a + n].copy()
    tail = x[a + n: a + n + f]
    w = np.linspace(0, 1, f)
    y[:f] = y[:f] * np.sqrt(w) + tail * np.sqrt(1 - w)
    return y


def recorded():
    print("recorded (CC0, freesound.org):")
    # Crashes: hard ones, middle ones, and light bumps
    for name, sid, seconds in (("crash_hard_0", 237375, 1.9), ("crash_hard_1", 329516, 1.6), ("crash_hard_2", 321482, 1.3),
                               ("crash_hard_3", 592388, 1.1), ("crash_mid_0", 151624, 0.5), ("crash_mid_1", 332058, 0.9),
                               ("crash_mid_2", 332056, 0.3), ("bump_0", 340539, 0.45)):
        x = fetch(sid)
        save_ogg(name, cut(x, onset(x) / SR, seconds, min(0.5, seconds * 0.4)))

    # Scraping along a wall: the separate scrapes of the recording, joined into one long grind
    x = fetch(383794)
    step = int(0.02 * SR)
    env = np.sqrt(np.convolve(x ** 2, np.ones(step) / step, mode="same"))
    on = env > 0.3 * np.max(env)
    edges = np.flatnonzero(np.diff(on.astype(int)))
    strokes = []
    for a, b in zip(edges[::2], edges[1::2]):
        if b - a > 0.15 * SR:
            strokes.append(x[a + int(0.03 * SR): b - int(0.03 * SR)])
    joined = strokes[0]
    f = int(0.05 * SR)
    order = np.random.default_rng(1).permutation(len(strokes))
    for i in list(order) * 2:
        s = strokes[i]
        if len(s) <= f:
            continue
        w = np.linspace(0, 1, f)
        joined = np.concatenate([joined[:-f], joined[-f:] * np.sqrt(1 - w) + s[:f] * np.sqrt(w), s[f:]])
        if len(joined) > 7 * SR:
            break
    print(f"  scrape: {len(strokes)} strokes joined")
    save_ogg("scrape", loop(joined, 0.3, 5.0, 0.3), rms=0.18)

    # Ground: gravel and snow under the tyres
    x = fetch(251662)
    save_ogg("gravel", loop(x, steadiest(x, 6.0), 6.0), rms=0.2)
    x = fetch(71099)
    save_ogg("snow", loop(x, steadiest(x, 5.0, 0.5), 5.0), rms=0.2)

    # The grandstands, and their cheer at the start and the flag
    x = fetch(328623)
    save_ogg("crowd", loop(x, steadiest(x, 16.0), 16.0, 1.0), rms=0.2)
    x = fetch(397434)
    save_ogg("cheer", cut(x, 0.0, 9.0, 3.0))

    # Weather and nature
    x = fetch(56311)
    at = steadiest(x, 16.0)
    save_ogg("rain", loop(x, at, 16.0, 1.0), rms=0.2)
    save_ogg("rain_inside", loop(low(x, 1100, 2) * 1.0, at, 16.0, 1.0), rms=0.2)      # through the roof and glass
    x = fetch(514550)
    save_ogg("birds", loop(x, steadiest(x, 24.0), 24.0, 1.5), rms=0.2)
    x = fetch(175020)
    save_ogg("crickets", loop(x, steadiest(x, 20.0), 20.0, 1.5), rms=0.2)
    for name, sid, seconds in (("thunder_0", 194364, 12.0), ("thunder_1", 244053, 14.0), ("thunder_2", 399656, 9.0)):
        x = fetch(sid)
        save_ogg(name, cut(x, max(0.0, onset(x, 0.3) / SR - 0.6), seconds, 3.0))


if __name__ == "__main__":
    which = sys.argv[1:] or ["made", "recorded"]
    if "made" in which:
        made()
    if "recorded" in which:
        recorded()
