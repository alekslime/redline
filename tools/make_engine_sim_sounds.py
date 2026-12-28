#!/usr/bin/env python3
"""Makes engine sounds with engine-sim (https://github.com/ange-yaghi/engine-sim, MIT, by Ange Yaghi).

engine-sim simulates an engine and makes its sound as it runs; it has no recordings. This tool fetches it at a fixed
commit, builds a small recorder without its window (tools/engine_sim/record.cpp) and runs it for each engine below:
loops at held engine speeds with and without throttle, an idle loop, a quieter loop for opponents, and whole gear changes.
Then it sets their loudness like the game's other engines and writes audio/<name>_*.wav and the engine's entry in
scripts/sound/engine_clips.gd. The other entries there (tools/make_engine_sounds.js) stay as they are.

  python tools/make_engine_sim_sounds.py <empty work folder> [name, name, ...]

Needs git, curl, CMake and Visual Studio (Windows). With names only those engines are made.
"""
import concurrent.futures
import os
import re
import subprocess
import sys
import wave

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
COMMIT = "85f7c3b"                     # engine-sim's latest, 22 January 2023
FLEX_BISON = "https://github.com/lexxmark/winflexbison/releases/download/v2.5.25/win_flex_bison-2.5.25.zip"
RATE = 44100

# A name is that of a car in cars/*.tres, which gives gears, final drive, wheel, mass, idle and redline.
# engine: an engine file of engine-sim's assets/engines and its node; swap: changes to its text, as few as possible;
# top: the highest engine speed recorded, where it must be below the car's redline.
ENGINES = {
    "ferrari_f40": {"engine": ("atg-video-2/08_ferrari_f136_v8.mr", "f136_v8")},                 # a flat-plane V8
    "ferrari_enzo": {"engine": ("atg-video-2/12_ferrari_412_t2.mr", "ferrari_412_t2_v12")},     # a Ferrari V12
    # The same V12 through a road car's silencer
    "mercedes_s65": {"engine": ("atg-video-2/12_ferrari_412_t2.mr", "ferrari_412_t2_v12"),
                     "swap": {"ir_lib.minimal_muffling_01": "ir_lib.mild_exhaust_0_reverb"}},
    "dodge_charger_hellcat": {"engine": ("chevrolet/chev_truck_454.mr", "chev_truck_454")},      # a big-block V8
    "dodge_viper_patrol": {"engine": ("atg-video-2/10_lfa_v10.mr", "lr_gue_v10")},               # a V10
    # A 6-litre cross-plane V8, its limiter moved up to the race car's redline
    "mercedes_amg_gt3": {"engine": ("atg-video-2/07_gm_ls.mr", "ls_v8"),
                         "swap": {"rev_limit: 6800 * units.rpm": "rev_limit: 7800 * units.rpm"}},
    "mitsubishi_evo9": {"engine": ("atg-video-2/01_subaru_ej25_eh.mr", "subaru_ej25"),           # a rally car's four
                        "swap": {"rev_limit: 6800 * units.rpm": "rev_limit: 7500 * units.rpm"}},
    "toyota_corolla_runx": {"engine": ("atg-video-1/05_honda_vtec.mr", "honda_vtec_i4")},        # a high-revving four
    # The Skyline's twin-turbo straight six, by Toyota's straight six
    "nissan_skyline_r34": {"engine": ("atg-video-2/03_2jz.mr", "t2jz"),
                           "swap": {"rev_limit: 7500 * units.rpm": "rev_limit: 7900 * units.rpm"}},
    "bmw_m3_e30": {"engine": ("atg-video-1/05_honda_vtec.mr", "honda_vtec_i4")},                 # a four that loves to rev
    "lancia_delta_integrale": {"engine": ("atg-video-1/07_audi_i5.mr", "audi_i5_2_2L")},          # a rally car's turbo five
    # A touring car's two-litre four: a motorcycle four, through a race exhaust, its limiter at the car's redline
    "infiniti_q50_btcc": {"engine": ("atg-video-1/04_hayabusa.mr", "hayabusa_i4"),
                          "swap": {"rev_limit: 11500 * units.rpm": "rev_limit: 7600 * units.rpm"}},
    "porsche_930_turbo": {"engine": ("atg-video-2/02_subaru_ej25_uh.mr", "subaru_ej25")},        # a flat engine's beat
    # A race V6, revving past the road engine's limiter, through an open exhaust
    "ferrari_296_challenge": {"engine": ("atg-video-2/04_60_degree_v6.mr", "v6_60"),
                              "swap": {"rev_limit: 5600 * units.rpm": "rev_limit: 8400 * units.rpm",
                                       "ir_lib.mild_exhaust_0_reverb": "ir_lib.minimal_muffling_01"}},
    "nissan_350z_rachel": {"engine": ("atg-video-2/06_even_fire_v6.mr", "even_fire_v6_90"),     # Nissan's V6
                           "swap": {"rev_limit: 5600 * units.rpm": "rev_limit: 7000 * units.rpm"}},
    "ligier_js2_r": {"engine": ("atg-video-2/04_60_degree_v6.mr", "v6_60"),                     # Ford's V6, raced
                     "swap": {"rev_limit: 5600 * units.rpm": "rev_limit: 7700 * units.rpm"}},
    "chevrolet_corvette_1953": {"engine": ("bmw/M52B28.mr", "M52B28")},                          # a straight six, held low
    "bentley_blue_train": {"engine": ("bmw/M52B28.mr", "M52B28")},                               # a big, slow straight six
    # A V12; recorded up to 8200 rpm like the Enzo: from full throttle at 8500 the simulation runs away
    "lamborghini_countach": {"engine": ("atg-video-2/12_ferrari_412_t2.mr", "ferrari_412_t2_v12"), "top": 8200},
    # The Zonda's V12, a little more muffled than Ferrari's race engine
    "pagani_zonda_c12": {"engine": ("atg-video-2/12_ferrari_412_t2.mr", "ferrari_412_t2_v12"),
                         "swap": {"ir_lib.minimal_muffling_01": "ir_lib.mild_exhaust_0"}},
}

# How loud the game's other engines are (RMS of 16-bit samples): with throttle, without, idling and an opponent's
ON, OFF, IDLE, FAR = 13000.0, 4500.0, 5000.0, 0.17 * 32767


def sh(cmd, cwd=None):
    print("  $", " ".join(cmd), flush=True)
    subprocess.run(cmd, cwd=cwd, check=True)


def car(name):
    """The numbers of the car itself, with the defaults of car_spec.gd where its file says nothing."""
    spec = open(os.path.join(ROOT, "scripts/car/car_spec.gd"), encoding="utf-8").read()
    own = open(os.path.join(ROOT, "cars", name + ".tres"), encoding="utf-8").read()

    def get(key):
        m = re.search(r"^%s = (.+)$" % key, own, re.M) or re.search(r"var %s[^=]*= *(.+?)(?: *##.*)?$" % key, spec, re.M)
        lst = re.search(r"\[([-0-9., ]+)\]", m.group(1))
        return [float(x) for x in lst.group(1).split(",")] if lst else float(m.group(1))
    return {"idle": get("idle_rpm"), "top": get("redline_rpm"), "gears": get("gear_ratios"), "final": get("final_drive"),
            "wheel": get("wheel_radius"), "mass": get("car_mass"), "shift": get("shift_time")}


def fetch(work):
    es = os.path.join(work, "engine-sim")
    if not os.path.isdir(es):
        sh(["git", "clone", "-q", "https://github.com/ange-yaghi/engine-sim.git", es])
        sh(["git", "checkout", "-q", COMMIT], cwd=es)
        sh(["git", "submodule", "update", "-q", "--init", "--recursive", "--depth", "1"], cwd=es)
    fb = os.path.join(work, "flex-bison")
    if not os.path.isdir(fb):
        sh(["curl", "-sfL", "-o", os.path.join(work, "fb.zip"), FLEX_BISON])
        import zipfile
        zipfile.ZipFile(os.path.join(work, "fb.zip")).extractall(fb)
    return es


def patch(es):
    """Small changes so it builds without Boost and its window, and hands over the sound before rounding."""
    def edit(rel, pairs):
        p = os.path.join(es, rel)
        s = open(p, encoding="utf-8").read()
        for a, b in pairs:
            if b not in s:
                s = s.replace(a, b)
        open(p, "w", encoding="utf-8", newline="\n").write(s)
    pi = "dependencies/submodules/piranha/"
    edit(pi + "include/path.h", [("""// Forward Boost declaration
namespace boost {
    namespace filesystem {
        class path;
    } /* namespace filesystem */
} /* namespace boost */""", "#include <filesystem>")])
    edit(pi + "include/path.h", [("boost::filesystem::path", "std::filesystem::path")] * 3)
    p = os.path.join(es, pi + "src/path.cpp")
    s = open(p, encoding="utf-8").read().replace("#include <boost/filesystem.hpp>", "#include <filesystem>")
    s = s.replace("boost::filesystem", "std::filesystem").replace("is_complete()", "is_absolute()")
    open(p, "w", encoding="utf-8", newline="\n").write(s)
    edit("src/synthesizer.cpp", [
        ('#include "../include/delta.h"\n', "#include <vector>\nstd::vector<float> *g_capture = nullptr;     // the recorder keeps every sample here\n"),
        ("    const float v_leveled = m_levelingFilter.f(signal) * m_audioParameters.volume;\n",
         "    const float v_leveled = m_levelingFilter.f(signal) * m_audioParameters.volume;\n"
         "    if (g_capture != nullptr) g_capture->push_back(v_leveled);\n")])


def build(work, es):
    def srcs(cm, target, base):
        t = open(os.path.join(es, cm), encoding="utf-8").read()
        m = re.search(r"add_library\(%s STATIC(.*?)\)" % re.escape(target), t, re.S)
        return [base + x for x in re.findall(r"((?:scripting/)?src/[\w/]+\.cpp)", m.group(1))]
    d = "dependencies/submodules/"
    lists = {
        "piranha": srcs(d + "piranha/CMakeLists.txt", "piranha", d + "piranha/"),
        "scs": srcs(d + "simple-2d-constraint-solver/CMakeLists.txt", "simple-2d-constraint-solver", d + "simple-2d-constraint-solver/"),
        "csvio": srcs(d + "csv-io/CMakeLists.txt", '"${ProjectName}"', d + "csv-io/"),
        "esim": srcs("CMakeLists.txt", "engine-sim", "") + srcs("CMakeLists.txt", "engine-sim-script-interpreter", ""),
    }
    j = lambda k: "\n    ".join("${E}/" + x for x in lists[k])
    fb = os.path.join(work, "flex-bison").replace("\\", "/")
    rec = os.path.join(ROOT, "tools/engine_sim/record.cpp").replace("\\", "/")
    text = f"""cmake_minimum_required(VERSION 3.16)
project(es_record CXX)
set(CMAKE_CXX_STANDARD 17)
set(E {es.replace(chr(92), "/")})
set(D ${{E}}/dependencies/submodules)
add_compile_options(/O2 /MP /W0 /bigobj /D_CRT_SECURE_NO_WARNINGS /DNOMINMAX)
set(FLEX_EXECUTABLE {fb}/win_flex.exe)
set(BISON_EXECUTABLE {fb}/win_bison.exe)
find_package(FLEX REQUIRED)
find_package(BISON REQUIRED)
flex_target(lexer ${{D}}/piranha/flex-bison/scanner.l ${{CMAKE_CURRENT_BINARY_DIR}}/scanner.auto.cpp DEFINES_FILE ${{CMAKE_CURRENT_BINARY_DIR}}/scanner.auto.h)
bison_target(parser ${{D}}/piranha/flex-bison/specification.y ${{CMAKE_CURRENT_BINARY_DIR}}/parser.auto.cpp DEFINES_FILE ${{CMAKE_CURRENT_BINARY_DIR}}/parser.auto.h)
add_flex_bison_dependency(lexer parser)
add_library(piranha STATIC
    {j("piranha")}
    ${{BISON_parser_OUTPUTS}} ${{FLEX_lexer_OUTPUTS}})
target_include_directories(piranha PUBLIC ${{CMAKE_CURRENT_BINARY_DIR}} ${{D}}/piranha/include ${{D}}/piranha/dependencies/libraries/flex/include)
add_library(scs STATIC
    {j("scs")})
add_library(csvio STATIC
    {j("csvio")})
add_library(esim STATIC
    {j("esim")})
target_include_directories(esim PUBLIC ${{D}})
target_link_libraries(esim scs csvio piranha)
add_executable(es_record {rec})
target_include_directories(es_record PRIVATE ${{E}}/..)
target_link_libraries(es_record esim)
"""
    src = os.path.join(work, "recorder")
    os.makedirs(src, exist_ok=True)
    open(os.path.join(src, "CMakeLists.txt"), "w", newline="\n").write(text)
    sh(["cmake", "-S", src, "-B", os.path.join(src, "build"), "-A", "x64"])
    sh(["cmake", "--build", os.path.join(src, "build"), "--config", "Release", "-j", "8"])
    return os.path.join(src, "build", "Release", "es_record.exe")


def record(exe, es, work, name):
    own = ENGINES[name]
    path, node = own["engine"]
    rel = "engines/" + path
    if own.get("swap"):                # a changed copy beside the original, so its own imports still work
        text = open(os.path.join(es, "assets", rel), encoding="utf-8").read()
        for a, b in own["swap"].items():
            assert a in text, a
            text = text.replace(a, b)
        rel = rel[:-3] + "_" + name + ".mr"
        open(os.path.join(es, "assets", rel), "w", encoding="utf-8", newline="\n").write(text)
    job = os.path.join(es, "assets", "job_%s.mr" % name)
    open(job, "w", newline="\n").write('import "engine_sim.mr"\nimport "%s"\nset_engine(%s())\n' % (rel, node))
    c = car(name)
    c["top"] = own.get("top", c["top"])   # a lower top where the simulation goes wrong at the car's redline
    out = os.path.join(work, "out", name)
    run = os.path.join(es, "run_" + name)
    os.makedirs(run, exist_ok=True)
    args = [exe, "../assets/job_%s.mr" % name, out, "%g" % c["idle"], "%g" % c["top"], ",".join("%g" % g for g in c["gears"]),
            "%g" % c["final"], "%g" % c["wheel"], "%g" % c["mass"], "%g" % c["shift"]]
    with open(os.path.join(work, "out", name + ".log"), "w") as log:
        lines = subprocess.run(args, cwd=run, check=True, stdout=subprocess.PIPE, stderr=log, text=True).stdout.split("\n")
    return name, out, [l.split() for l in lines if l.startswith(("loop ", "shift "))]


def rms(a):
    return float(np.sqrt(np.mean(a.astype(np.float64) ** 2)))


def save(path, a):
    a = 32767.0 * np.tanh(a / 32767.0)                  # rounds off the odd peak rather than clipping it
    s = np.round(a).astype(np.int16)
    with wave.open(path, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(np.stack([s, s], axis=1).tobytes())


def finish(name, out, clips):
    """Sets the loudness like the game's other engines: each kind at its level, the engine's own changes with speed halved."""
    raw = {c[1]: np.fromfile(os.path.join(out, c[1] + ".f32"), dtype=np.float32) for c in clips}
    loops = [c for c in clips if c[0] == "loop"]
    level = {}
    for bank, target, lo, hi in (("1", ON, 0.7, 1.3), ("2", OFF, 0.55, 1.5)):
        mine = [c for c in loops if c[3] == bank]
        mean = np.exp(np.mean([np.log(rms(raw[c[1]])) for c in mine]))
        for c in mine:
            level[c[1]] = target * float(np.clip((rms(raw[c[1]]) / mean) ** 0.5, lo, hi))
    level["idle"], level["far"] = IDLE, FAR
    gain = {k: v / rms(raw[k]) for k, v in level.items()}
    on = sorted((float(c[2]), gain[c[1]]) for c in loops if c[3] == "1")
    on_gain = lambda r: float(np.interp(np.log(r), [np.log(x) for x, _ in on], [g for _, g in on]))
    text = '\t"%s": {\n\t\t"loops": [\n' % name
    for c in loops:
        save(os.path.join(ROOT, "audio", "%s_%s.wav" % (name, c[1])), raw[c[1]] * gain[c[1]])
        if c[1] != "far":
            text += '\t\t\t["%s_%s", %.2f, %s],\n' % (name, c[1], float(c[2]), c[3])
    text += '\t\t],\n\t\t"shifts": [\n'
    for c in clips:
        if c[0] == "shift":
            save(os.path.join(ROOT, "audio", "%s_%s.wav" % (name, c[1])), raw[c[1]] * on_gain(float(c[4])))
            text += '\t\t\t["%s_%s", %s, %s, %s, %s],\n' % (name, c[1], c[2], c[3], c[4], c[5])
    return text + "\t\t],\n\t},\n"


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    work = os.path.abspath(sys.argv[1])
    names = sys.argv[2:] or list(ENGINES)
    os.makedirs(os.path.join(work, "out"), exist_ok=True)
    es = fetch(work)
    patch(es)
    exe = build(work, es)
    clips_path = os.path.join(ROOT, "scripts/sound/engine_clips.gd")
    def attempt(n):
        try:
            return record(exe, es, work, n)
        except subprocess.CalledProcessError as e:
            print("FAILED", n, e, "(see %s)" % os.path.join(work, "out", n + ".log"), flush=True)
            return None
    with concurrent.futures.ThreadPoolExecutor(max(1, os.cpu_count() - 1)) as pool:
        for made in pool.map(attempt, names):
            if made is None:
                continue
            name, out, clips = made
            text = open(clips_path, encoding="utf-8").read()
            block = finish(name, out, clips)
            old = re.search(r'^\t"%s": \{\n.*?^\t\},\n' % name, text, re.M | re.S)
            text = text[:old.start()] + block + text[old.end():] if old else text[:text.rindex("}")] + block + "}\n"
            open(clips_path, "w", encoding="utf-8", newline="\n").write(text)
            print("made", name, flush=True)


if __name__ == "__main__":
    main()
