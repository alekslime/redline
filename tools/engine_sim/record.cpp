// Records an engine of engine-sim (https://github.com/ange-yaghi/engine-sim, MIT, by Ange Yaghi) without its window.
// Built and run by tools/make_engine_sim_sounds.py, which also patches engine-sim a little (see there):
// loops at held engine speeds with and without throttle, and whole gear changes, as the game's engine sounds want them.
//   es_record <script.mr> <out folder> <idle rpm> <top rpm> <gears, comma> <final drive> <wheel radius> <mass> <shift time>
// Writes <out>/<name>.f32 (mono float, 44100 Hz) and prints one line per clip.
#include <algorithm>
#include <atomic>
#include <chrono>
#include <cmath>
#include <condition_variable>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <filesystem>
#include <iostream>
#include <map>
#include <mutex>
#include <sstream>
#include <string>
#include <thread>
#include <vector>

#define protected public
#include "engine-sim/include/simulator.h"
#include "engine-sim/include/engine.h"
#include "engine-sim/include/transmission.h"
#include "engine-sim/include/vehicle.h"
#include "engine-sim/include/units.h"
#undef protected
#include "engine-sim/scripting/include/compiler.h"

extern std::vector<float> *g_capture;

static const int RATE = 44100;
static Simulator *sim;
static Engine *engine;
static Transmission *box;
static Vehicle *car;
static std::string outdir;

static std::vector<int16_t> readWav(const std::string &path) {
    std::ifstream f(path, std::ios::binary);
    std::vector<char> b((std::istreambuf_iterator<char>(f)), std::istreambuf_iterator<char>());
    std::vector<int16_t> out;
    int channels = 1;
    for (size_t at = 12; at + 8 <= b.size();) {
        uint32_t size;
        std::memcpy(&size, &b[at + 4], 4);
        if (!std::memcmp(&b[at], "fmt ", 4)) {
            uint16_t c;
            std::memcpy(&c, &b[at + 10], 2);
            channels = c;
        }
        else if (!std::memcmp(&b[at], "data", 4)) {
            const size_t n = std::min<size_t>(size, b.size() - at - 8) / 2 / channels;
            out.resize(n);
            for (size_t i = 0; i < n; ++i) std::memcpy(&out[i], &b[at + 8 + i * 2 * channels], 2);
        }
        at += 8 + size + (size & 1);
    }
    return out;
}

static double rpm() { return engine->getRpm(); }

/// Runs the simulation for about `samples` of sound; `until` may stop it early. Returns the sound.
template <typename F>
static std::vector<float> run(int samples, F until) {
    std::vector<float> out;
    g_capture = &out;
    const double frame = 64.0 / RATE;
    int16_t scratch[4096];
    while ((int)out.size() < samples) {
        sim->startFrame(frame);
        while (sim->simulateStep()) {}
        sim->endFrame();
        if (sim->synthesizer().m_inputChannels[0].data.size() > 0) sim->synthesizer().renderAudio();
        while (sim->readAudioOutput(4096, scratch) > 0) {}
        if (until()) break;
    }
    g_capture = nullptr;
    return out;
}
static std::vector<float> run(int samples) { return run(samples, [] { return false; }); }

static void save(const std::string &name, const std::vector<float> &a) {
    std::ofstream f(outdir + "/" + name + ".f32", std::ios::binary);
    f.write(reinterpret_cast<const char *>(a.data()), a.size() * sizeof(float));
}

static void hold(double at) {
    sim->m_dyno.m_enabled = true;
    sim->m_dyno.m_hold = true;
    sim->m_dyno.m_rotationSpeed = units::rpm(at);
}

/// The sound between two fractional places, as `n` samples (cubic).
static std::vector<float> cut(const std::vector<float> &a, double from, double to, int n) {
    std::vector<float> out(n);
    auto at = [&](long k) { return (k >= 0 && k < (long)a.size()) ? a[k] : 0.0f; };
    for (int i = 0; i < n; ++i) {
        const double x = from + (to - from) * i / n;
        const long k = (long)std::floor(x);
        const double t = x - k;
        const double p = at(k - 1), q = at(k), r = at(k + 1), u = at(k + 2);
        out[i] = (float)(q + 0.5 * t * (r - p + t * (2 * p - 5 * q + 4 * r - u + t * (3 * (q - r) + u - p))));
    }
    return out;
}

/// A loop at one engine speed: whole engine cycles from the same crankshaft angle as every other loop, its end faded
/// into its start so it repeats without a seam.
static void loop(const std::string &name, double at, double throttle, int bank) {
    box->changeGear(-1);
    hold(at);
    engine->setSpeedControl(throttle);
    run(RATE);
    const int cycles = std::max(12, (int)std::round(at / 120.0));
    const double guess = RATE * 120.0 / at;
    std::vector<float> t;
    std::vector<double> wraps;                 // fractional samples where the crankshaft starts a new cycle
    double sum = 0;
    int count = 0;
    g_capture = &t;
    int16_t scratch[4096];
    double last = engine->getOutputCrankshaft()->getCycleAngle();
    while (t.size() < (cycles + 4) * guess) {
        const double before = (double)t.size();
        sim->startFrame(8.0 / RATE);
        while (sim->simulateStep()) {}
        sim->endFrame();
        if (sim->synthesizer().m_inputChannels[0].data.size() > 0) sim->synthesizer().renderAudio();
        while (sim->readAudioOutput(4096, scratch) > 0) {}
        const double now = engine->getOutputCrankshaft()->getCycleAngle();
        const double turn = 4 * constants::pi;
        if (std::abs(now - last) > turn / 2) {  // the cycle angle wraps once every two turns: up to 0, or down from 0
            const bool rising = now < last;
            const double to = rising ? turn - last : last, moved = rising ? now + turn - last : last + turn - now;
            wraps.push_back(before + ((double)t.size() - before) * (to / moved));
        }
        last = now;
        sum += rpm();
        ++count;
    }
    g_capture = nullptr;
    if (wraps.size() < 2 + (size_t)cycles) {
        std::fprintf(stderr, "%s: the crankshaft did not turn as expected\n", name.c_str());
        std::exit(2);
    }
    const double from = wraps[1], to = wraps[1 + cycles];
    const int n = (int)std::round(to - from), fade = (int)std::round(RATE * 120.0 / (sum / count));
    std::vector<float> a = cut(t, from, to, n);
    const std::vector<float> next = cut(t, to, to + fade, fade);
    for (int i = 0; i < fade; ++i) a[i] = a[i] * i / fade + next[i] * (1.0f - (float)i / fade);
    save(name, a);
    std::fprintf(stderr, "  %s torque %.0f Nm\n", name.c_str(), sim->getFilteredDynoTorque());
    std::printf("loop %s %.2f %d\n", name.c_str(), cycles * 120.0 * RATE / n, bank);
    std::fflush(stdout);
}

/// Sets the engine and the car to one speed in a gear, clutch closed.
static void moving(int gear, double at) {
    box->changeGear(gear - 1);
    box->setClutchPressure(1.0);
    const double sign = engine->isSpinningCw() ? -1.0 : 1.0;
    for (int i = 0; i < engine->getCrankshaftCount(); ++i) engine->getCrankshaft(i)->m_body.v_theta = sign * units::rpm(at);
    box->m_rotatingMass->v_theta = sign * units::rpm(at);
}

/// A gear change as a driver makes it: throttle closed and clutch open, then the clutch bites and the throttle returns.
/// Down a gear the engine is first brought up to the speed it will need.
static void shift(const std::string &name, int gear, int to, double at, double shiftTime, const std::vector<double> &ratios) {
    const bool up = to > gear;
    sim->m_dyno.m_enabled = false;
    moving(gear, at * (up ? 0.94 : 1.03));
    engine->setSpeedControl(up ? 1.0 : 0.0);
    run(2 * RATE, [&] { return up ? rpm() >= at : rpm() <= at; });
    const double before = rpm();
    const double carShaft = rpm() / ratios[gear - 1];         // engine speed per gear ratio stays with the car
    std::vector<float> all;
    double left = up ? shiftTime : 0.7, engage = up ? std::min(0.18, shiftTime + 0.05) : 0.12, clutch = 0, after = 0;
    box->setClutchPressure(0.0);
    engine->setSpeedControl(0.0);
    box->changeGear(to - 1);
    const double dt = 64.0 / RATE;
    while (after < 0.35) {
        double throttle = 0;
        if (left > 0) {
            left -= dt;
            if (!up) {
                const double wanted = carShaft * ratios[to - 1];
                throttle = std::clamp((1.02 * wanted - rpm()) / 800.0 + 0.15, 0.0, 1.0);
                if (std::abs(rpm() - wanted) < 0.03 * wanted) left = 0;
            }
        }
        else {
            clutch = std::min(1.0, clutch + dt / engage);
            if (clutch >= 0.98) {
                after += dt;
                throttle = up ? 1.0 : 0.0;
            }
        }
        box->setClutchPressure(clutch);
        engine->setSpeedControl(throttle);
        const std::vector<float> part = run(64);
        all.insert(all.end(), part.begin(), part.end());
    }
    save(name, all);
    std::printf("shift %s %d %d %.0f %.0f\n", name.c_str(), gear, to, before, rpm());
    std::fflush(stdout);
}

int main(int argc, char **argv) {
    if (argc < 10) {
        std::fprintf(stderr, "es_record <script.mr> <out folder> <idle> <top> <gears> <final> <wheel> <mass> <shift time> [only]\n");
        return 1;
    }
    outdir = argv[2];
    std::filesystem::create_directories(outdir);
    const double idle = std::atof(argv[3]), top = std::atof(argv[4]);
    std::vector<double> ratios;
    {
        std::stringstream s(argv[5]);
        std::string x;
        while (std::getline(s, x, ',')) ratios.push_back(std::atof(x.c_str()));
    }
    const double finalDrive = std::atof(argv[6]), wheel = std::atof(argv[7]), mass = std::atof(argv[8]), shiftTime = std::atof(argv[9]);
    const std::string only = argc > 10 ? argv[10] : "";

    es_script::Compiler compiler;
    compiler.initialize();
    if (!compiler.compile(argv[1])) {
        std::fprintf(stderr, "does not compile: %s (see error_log.log)\n", argv[1]);
        return 1;
    }
    const es_script::Compiler::Output output = compiler.execute();
    engine = output.engine;
    if (engine == nullptr) {
        std::fprintf(stderr, "no engine in %s\n", argv[1]);
        return 1;
    }

    Vehicle::Parameters vp;
    vp.mass = mass;
    vp.diffRatio = finalDrive;
    vp.tireRadius = wheel;
    vp.dragCoefficient = 0.32;
    vp.crossSectionArea = 2.0;
    vp.rollingResistance = 0.015 * mass * 9.81;
    car = new Vehicle;
    car->initialize(vp);
    Transmission::Parameters tp;
    tp.GearCount = (int)ratios.size();
    tp.GearRatios = ratios.data();
    tp.MaxClutchTorque = units::torque(1500.0, units::ft_lb);
    box = new Transmission;
    box->initialize(tp);

    sim = engine->createSimulator(car, box);
    engine->calculateDisplacement();
    sim->setSimulationFrequency(engine->getSimulationFrequency());
    Synthesizer::AudioParameters ap = sim->synthesizer().getAudioParameters();
    ap.inputSampleNoise = (float)engine->getInitialJitter();
    ap.airNoise = (float)engine->getInitialNoise();
    ap.dF_F_mix = (float)engine->getInitialHighFrequencyGain();
    ap.levelerMinGain = ap.levelerMaxGain = 1.0f;                       // one fixed loudness: louder with throttle, as it is
    sim->synthesizer().setAudioParameters(ap);
    sim->synthesizer().m_levelingFilter.p_minLevel = sim->synthesizer().m_levelingFilter.p_maxLevel = 1.0f;
    for (int i = 0; i < engine->getExhaustSystemCount(); ++i) {
        ImpulseResponse *response = engine->getExhaustSystem(i)->getImpulseResponse();
        const std::vector<int16_t> ir = readWav(response->getFilename());
        if (ir.empty()) {
            std::fprintf(stderr, "no sound in %s\n", response->getFilename().c_str());
            return 1;
        }
        sim->synthesizer().initializeImpulseResponse(ir.data(), (unsigned int)ir.size(), (float)response->getVolume(), i);
    }
    engine->getIgnitionModule()->m_enabled = true;

    // The engine turns the way its starter turns it (most clockwise, some not); from rest the dyno could turn it backwards
    const double way = engine->getStarterSpeed() >= 0 ? -1.0 : 1.0;
    for (int i = 0; i < engine->getCrankshaftCount(); ++i) engine->getCrankshaft(i)->m_body.v_theta = way * units::rpm(idle);
    hold(idle);
    engine->setSpeedControl(0.0);
    run(2 * RATE);

    std::vector<int> speeds;
    for (double r = top; r > idle * 1.12; r /= 1.12) speeds.insert(speeds.begin(), (int)std::round(r / 10.0) * 10);
    if (only.empty() || only == "loops") {
        loop("idle", idle, 0.0, 0);
        for (int r : speeds) loop("on" + std::to_string(r), r, 1.0, 1);
        for (int r : speeds) loop("off" + std::to_string(r), r, 0.0, 2);
        loop("far", top * 0.55, 1.0, 3);
    }
    if (only.empty() || only == "shifts") {
        for (int g = 1; g < (int)ratios.size(); ++g) {
            const double shares[4][3] = {{(double)g, g + 1.0, 0.93}, {(double)g, g + 1.0, 0.62}, {g + 1.0, (double)g, 0.42}, {g + 1.0, (double)g, 0.62}};
            for (auto &s : shares) {
                const int from = (int)s[0], to = (int)s[1];
                shift("shift" + std::to_string(from) + std::to_string(to) + "_" + std::to_string((int)std::round(s[2] * 100)),
                    from, to, top * s[2], shiftTime, ratios);
            }
        }
    }
    std::printf("done\n");
    std::_Exit(0);
}
