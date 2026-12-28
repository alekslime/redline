#!/usr/bin/env -S gjs -m
// Makes an engine's loops with the simulator at https://keir.is/revving by @probabletrain, used with permission.
// Its code is not part of this project: the tool fetches it, runs it here and keeps only the sound.
//   gjs -m tools/make_engine_sounds.js <empty folder for the site's scripts> [name, name, ...]
// With names only those engines are made; the others stay as they are.
// Without gjs (Windows): node --import ./tools/gjs_for_node.mjs tools/make_engine_sounds.js ...
// Writes audio/<engine>_*.wav and scripts/sound/engine_clips.gd (keeping the engines of make_engine_sim_sounds.py), which
// sim_engine.gd plays: loops at many engine speeds with and
// without throttle, and whole gear changes. Nothing is done to the sound: the mixer stands as on the site's page.
// Every loop begins at the same place of the crankshaft and holds whole turns, so they run in step.
import Gio from "gi://Gio";
import GLib from "gi://GLib";
import System from "system";

const SITE = "https://keir.is";
const RATE = 44100;
const SECONDS = 1.0;            // a loop lasts about this long, but at least 12 engine cycles (two turns of the crankshaft)
const STEP = 1.12;              // each loop is this much faster than the one before

// A name is that of a car in cars/*.tres, which gives gears, axle, wheel, mass, idle and redline.
// base: an engine of the site, by the start of its name. The rest replaces its numbers: as little as possible.
const ENGINES = {
	hoonicorn: {base: "Ford Mustang '69", cycles: 48, wheelRadius: 0.34, grip: 1.8},
	dodge_challenger: {base: "Shelby Cobra 427"},
	ford_raptor_r: {base: "Dodge Challenger Hellcat", gearbox: "auto"},
	porsche_911: {base: "Porsche 911 GT3 (992)", gearbox: "dct"},
	// A 4.0 race V8 that revs like this one, with the straight-cut gears such a car is known for
	bmw_m3_gtr: {base: "Ferrari 458", gearbox: "seq", muffler: 0.05, sound: {gearWhine: 0.8, pops: 0.5}},
	opel_astra_dtm: {base: "Ferrari 458", gearbox: "seq", muffler: 0.1, headerLength: 0.75, tailLength: 1.5, sound: {gearWhine: 0.45, pops: 0.4}},
	mercedes_c_dtm: {base: "NASCAR Cup V8", gearbox: "seq"},
	// A twin-turbo V6, through a race exhaust
	maserati_gt3: {base: "Nissan GT-R R35", gearbox: "seq", muffler: 0.1, sound: {pops: 0.4, gearWhine: 0.3}},
	mercedes_s500: {base: "Ford Mustang GT (5.0", gearbox: "auto", muffler: 0.75, sound: {pops: 0, popBang: 0, idleRough: 0.8}},
	range_rover_evoque: {base: "Volkswagen Golf GTI Mk5", gearbox: "auto", muffler: 0.5, sound: {pops: 0, popBang: 0, bov: "vent", whine: 0.2}},
	hyundai_tucson: {base: "Volkswagen Golf GTI Mk5", gearbox: "dct", muffler: 0.6, sound: {pops: 0, popBang: 0, bov: "none", boost: 0.8, whine: 0.15}},
	golf_gti: {base: "Toyota AE86", sound: {idleRough: 1.1, camOverlap: 0.2, pops: 0.3}},
	opel_zafira: {base: "Mazda MX-5", muffler: 0.6},
	smart_fortwo: {base: "Triumph Rocket 3", muffler: 0.45, sound: {induction: "turbo", boost: 0.5, lag: 0.4, whine: 0.25, whinePitch: 1.3, bov: "vent", pops: 0}},
	renault_twingo: {base: "Honda Civic Type R EK9", vtec: 0, sound: {pops: 0}},
	lamborghini_aventador: {base: "Lamborghini Aventador"},
	// A worn-out big block with hardly any silencer left
	derby_car: {base: "Ford Mustang '69", muffler: 0.1, sound: {idleRough: 1.5, pops: 0.8}},
	mazda_mx5: {base: "Mazda MX-5 NA"},
	daf_cf: {base: "Kenworth W900"},
	lct_3000: {base: "Ram 2500", sound: {pops: 0, popBang: 0}},
	scania_bus: {base: "Scania R730", muffler: 0.6, sound: {pops: 0, popBang: 0}},
	// The cars added later
	nissan_skyline_r34: {base: "Nissan Skyline GT-R R34"},
	lancia_delta_integrale: {base: "Lancia Delta Integrale Group A", muffler: 0.3, sound: {pops: 0.6}},
	pagani_zonda_c12: {base: "McLaren F1 (BMW", muffler: 0.15, sound: {pops: 0.5}},
	lamborghini_countach: {base: "Lamborghini Aventador", muffler: 0.15, tailLength: 1.3, sound: {pops: 0.6}},
	// A race V6 with twin turbos, as it sounds in Formula 1, at the road car's own speeds
	ferrari_296_challenge: {base: "Formula 1 2026 V6", gearbox: "seq", sound: {pops: 0.5, gearWhine: 0.4, mguk: 0}},
	ligier_js2_r: {base: "Alfa Romeo 156 GTA", gearbox: "seq", muffler: 0.1, sound: {pops: 0.5, gearWhine: 0.4}},
	nissan_350z_rachel: {base: "Jaguar F-Type V6 S", muffler: 0.25, sound: {induction: "na", pops: 0.5}},
	infiniti_q50_btcc: {base: "Volkswagen Golf GTI Mk5", gearbox: "seq", muffler: 0.08, sound: {pops: 0.6, gearWhine: 0.6, bov: "vent"}},
	porsche_930_turbo: {base: "Porsche 911 Carrera (993", sound: {induction: "turbo", boost: 1.0, lag: 0.85, whine: 0.35, bov: "vent", pops: 0.5}},
	bmw_m3_e30: {base: "Ford Escort Mk2 RS1800", muffler: 0.35, sound: {pops: 0.4}},
	chevrolet_corvette_1953: {base: "Toyota Supra MkIV", muffler: 0.6, sound: {induction: "na", idleRough: 1.4, pops: 0, popBang: 0}},
	bentley_blue_train: {base: "Rolls-Royce Merlin V12", muffler: 0.55, sound: {pops: 0.15, popBang: 0}},
};

/// The numbers of the car itself, with the defaults of car_spec.gd where its file says nothing.
function car(name) {
	const spec = read("scripts/car/car_spec.gd"), own = read(`cars/${name}.tres`);
	const get = key => {
		const found = own.match(new RegExp(`^${key} = (.+)$`, "m")) ?? spec.match(new RegExp(`var ${key}[^=]*= *(.+?)(?: *##.*)?$`, "m"));
		const list = found[1].match(/\[([-0-9., ]+)\]/);
		return list ? list[1].split(",").map(Number) : parseFloat(found[1]);
	};
	return {idleRpm: get("idle_rpm"), top: get("redline_rpm"), gears: get("gear_ratios"), finalDrive: get("final_drive"),
		wheelRadius: get("wheel_radius"), mass: get("car_mass"), grip: get("front_grip")};
}

// What the page itself sends with every engine, except the wind, which the game has of its own
const MIX = {mic: 0.3, body: 2.5, room: 0.4, tunnel: false, scene: "none", tractionControl: true, master: 1, clip: 0.15, cabin: 0.5, wind: 0, openAir: false};
const SOUND = {popRate: 1, popSub: 4, popSpread: 10, popCrack: 1, popThump: 1, popBang: 0, popPitch: 1, popBright: 1, popWhump: 0.1,
	popTone: 0, induction: "na", boost: 0.8, whine: 0.3, whinePitch: 1, lag: 0.6, bov: "vent", mguk: 0, gearWhine: 0, gearWhineOrder: 11,
	gearWhineOrderIn: 23, gearWhineIn: 0.3, idleRough: 1, camOverlap: 0, chamberGain: 0.5, bankBalance: 0, blowdownSharp: 0, flRate: 14,
	flPitch: 650, flPitchEnd: 130, flDur: 1.2, flHiss: 0.6, flLevel: 0.5};

const folder = System.programArgs[0];
const read = path => new TextDecoder().decode(GLib.file_get_contents(path)[1]);

function site(path, name) {
	const file = `${folder}/${name}`;
	if (!GLib.file_test(file, GLib.FileTest.EXISTS))
		Gio.Subprocess.new(["curl", "-sfL", "-m", "60", SITE + path, "-o", file], Gio.SubprocessFlags.NONE).wait_check(null);
	return read(file);
}

// The page's list of engines, and its function that turns a layout into a firing order
site("/revving", "index.html");
const chunk = read(`${folder}/index.html`).match(/\/_next\/static\/chunks\/2856-[^"?\\]+\.js/)[0];
const queue = [];
new Function("self", "window", site(chunk, "engines.js"))({webpackChunk_N_E: queue}, {});
const modules = queue[0][1];
const load = id => {
	const out = {};
	const need = load;
	need.d = (to, from) => Object.entries(from).forEach(([k, get]) => Object.defineProperty(to, k, {get}));
	modules[id]({exports: out}, out, need);
	return out;
};
const page = load(59654);

// The sound itself
let Processor;
new Function("AudioWorkletProcessor", "registerProcessor", "sampleRate", site("/revving/worklet.js", "worklet.js"))(
	class { constructor() { this.port = {postMessage() {}}; } }, (_, c) => { Processor = c; }, RATE);

function params(e, pops) {
	const all = {...SOUND, ...e.sound};
	return {...e, firing: page.cA(e), banks: e.layout === "inline" ? 1 : 2, cycle: 720, limCut: e.limCut ?? 0.06, brakeG: e.brakeG ?? 1,
		redline: e.top * 1.3,                                          // or its limiter cuts in at the top
		...page.qL(e), vtecRpm: e.vtec ?? 0, twoStep: false, ...all, pops: pops ? all.pops ?? 0.5 : 0, ...MIX};
}

/// A running engine: run(samples) returns what it sounds like from now on.
class Engine {
	constructor(e, pops) {
		this.e = e;
		this.p = new Processor();
		this.send({type: "params", params: params(e, pops)});
		this.set({throttle: 0.1, clutch: 0, brake: 0, gear: 0, ignition: true, starter: true, launch: 0});
		this.run(0.6 * RATE);
		this.set({starter: false});
		this.run(0.4 * RATE);
		for (let more = 1; more <= 6 && !this.synth.running; more++) {         // a heavy diesel turns over for longer
			this.set({starter: true, throttle: 0.3});
			this.run(more * RATE);
			this.set({starter: false, throttle: 0.1});
			this.run(0.4 * RATE);
		}
		if (!this.synth.running)
			throw new Error("the engine does not start");
	}
	get synth() { return this.p.synth; }
	get rpm() { return this.synth.omega * 30 / Math.PI; }
	send(data) { this.p.port.onmessage({data}); }
	set(controls) { this.send({type: "controls", controls}); }

	/// `hold` keeps the engine at one speed. Stops early when until() says so.
	run(samples, hold = 0, until = null) {
		const l = [], r = [], theta = [];
		const step = hold ? 8 : 64;
		const a = new Float32Array(step), b = new Float32Array(step);
		for (let at = 0; at < samples; at += step) {
			if (hold)
				this.synth.omega = this.synth.omegaIn = hold * Math.PI / 30;
			const before = this.synth.theta;
			this.synth.process(a, b);
			for (let i = 0; i < step; i++)
				l.push(a[i]), r.push(b[i]);
			theta.push(before);
			if (until && until())
				break;
		}
		return {l, r, theta, step};
	}
}

/// The crankshaft's angle wraps every two turns: these are the samples where it does, with their fraction.
function turns(t) {
	const out = [];
	for (let i = 1; i < t.theta.length; i++)
		if (t.theta[i] < t.theta[i - 1]) {
			const by = (t.theta[i] + 720 - t.theta[i - 1]) / t.step;
			out.push((i - 1) * t.step + (720 - t.theta[i - 1]) / by);
		}
	return out;
}

/// The sound between two fractional places, as `n` samples.
function cut(a, from, to, n) {
	const out = new Float32Array(n);
	for (let i = 0; i < n; i++) {
		const x = from + (to - from) * i / n, k = Math.floor(x), t = x - k;
		const [p, q, r, s] = [a[k - 1] ?? 0, a[k] ?? 0, a[k + 1] ?? 0, a[k + 2] ?? 0];
		out[i] = q + 0.5 * t * (r - p + t * (2 * p - 5 * q + 4 * r - s + t * (3 * (q - r) + s - p)));
	}
	return out;
}

function loop(e, rpm, throttle) {
	const m = new Engine(e, false), cycles = e.cycles ?? Math.max(12, Math.round(SECONDS * rpm / 120));
	m.set({throttle});
	m.run(1.0 * RATE, rpm);
	const t = m.run((cycles + 4) * 120 / rpm * RATE + 0.1 * RATE, rpm);
	const at = turns(t), from = at[1], to = at[1 + cycles];
	const n = Math.round(to - from), fade = Math.round(120 / rpm * RATE);
	const sides = [t.l, t.r].map(side => {
		const a = cut(side, from, to, n), next = cut(side, to, to + fade, fade);
		for (let i = 0; i < fade; i++)                // what would come next goes over into the start
			a[i] = a[i] * i / fade + next[i] * (1 - i / fade);
		return a;
	});
	return {sides, rpm: cycles * 120 * RATE / n};
}

/// A gear change. With some engines the site's exhaust pops turn the sound into NaN in the middle of one (saved, that
/// is silence): tried again from a slightly different speed, then without the pops (the game adds real ones itself).
function shift(e, gear, to, rpm) {
	for (let attempt = 0; attempt < 8; attempt++) {
		const made = shiftOnce(e, gear, to, rpm * (1 - 0.012 * (attempt % 4)), attempt < 4);
		const [l] = made.sides;
		let sum = 0, broken = false;
		for (let i = 0; i < l.length; i++) {
			if (!Number.isFinite(l[i])) { broken = true; break; }
			sum += l[i] * l[i];
		}
		if (!broken && Math.sqrt(sum / l.length) > 0.03)
			return made;
		if (attempt === 3)
			print(`  ${gear}->${to} at ${Math.round(rpm)}: its pops break the sound; made without them`);
	}
	throw new Error(`the change ${gear}->${to} never sounds`);
}

/// A gear change as the page does it: throttle closed and clutch open, then the clutch bites and the throttle returns.
/// Down a gear the engine is first brought up to the speed it will need.
function shiftOnce(e, gear, to, rpm, pops) {
	const m = new Engine(e, pops), up = to > gear;
	const box = page.ok(e), ratio = g => e.gears[g - 1] * e.finalDrive;
	const start = rpm * (up ? 0.94 : 1.03) * Math.PI / 30;
	m.set({gear, clutch: 1, throttle: up ? 1 : 0, brake: up ? 0 : 0.3});
	m.synth.omega = m.synth.omegaIn = start;
	m.synth.speed = start / ratio(gear) * e.wheelRadius;
	m.run(2 * RATE, 0, () => up ? m.rpm >= rpm : m.rpm <= rpm);
	const before = m.rpm, l = [], r = [];
	const wanted = () => m.synth.speed / e.wheelRadius * ratio(to) * 30 / Math.PI;
	let left = up ? box.shift : 0.7, engage = Math.min(0.18, box.engage), clutch = 0, after = 0;
	m.set({gear: to, clutch: 0, throttle: 0});
	while (after < 0.35) {
		const dt = 64 / RATE;
		let throttle = 0;
		if (left > 0) {
			left -= dt;
			if (!up) {
				throttle = Math.max(0, Math.min(1, (1.02 * wanted() - m.rpm) / 800 + 0.15));
				if (Math.abs(m.rpm - wanted()) < 0.03 * wanted())
					left = 0, engage = Math.min(0.12, box.engage);
			}
		} else {
			clutch = Math.min(1, clutch + dt / engage);
			if (clutch >= 0.98)
				after += dt, throttle = up ? 1 : 0;
		}
		m.set({clutch, throttle});
		const t = m.run(64);
		l.push(...t.l), r.push(...t.r);
	}
	return {sides: [Float32Array.from(l), Float32Array.from(r)], before, after: m.rpm};
}

function save(path, [l, r]) {
	const n = l.length, b = new DataView(new ArrayBuffer(44 + n * 4));
	[..."RIFF"].forEach((c, i) => b.setUint8(i, c.charCodeAt(0)));
	[..."WAVEfmt "].forEach((c, i) => b.setUint8(8 + i, c.charCodeAt(0)));
	[..."data"].forEach((c, i) => b.setUint8(36 + i, c.charCodeAt(0)));
	[[4, 36 + n * 4], [16, 16], [24, RATE], [28, RATE * 4], [40, n * 4]].forEach(([at, v]) => b.setUint32(at, v, true));
	[[20, 1], [22, 2], [32, 4], [34, 16]].forEach(([at, v]) => b.setUint16(at, v, true));
	for (let i = 0; i < n; i++) {
		b.setInt16(44 + i * 4, Math.round(Math.max(-1, Math.min(1, l[i])) * 32767), true);
		b.setInt16(46 + i * 4, Math.round(Math.max(-1, Math.min(1, r[i])) * 32767), true);
	}
	GLib.file_set_contents(path, new Uint8Array(b.buffer));
}

let text = "class_name EngineClips\nextends RefCounted\n## Made by tools/make_engine_sounds.js and tools/make_engine_sim_sounds.py: change those, not this.\n" +
	"## loops: [file, engine speed, 0 idle / 1 throttle / 2 none]. shifts: [file, from gear, to gear, speed before, speed after].\n\nconst ENGINES := {\n";
const only = System.programArgs.slice(1);
const before = read("scripts/sound/engine_clips.gd");
for (const [name, own] of Object.entries(ENGINES)) {
	const made = before.match(new RegExp(`^\\t"${name}": \\{\\n[^]*?^\\t\\},\\n`, "m"));
	if (only.length && !only.includes(name)) {
		text += made?.[0] ?? "";
		continue;
	}
	print(name);
	const base = page.PG.find(e => e.name.startsWith(own.base));
	const engine = {...base, ...car(name), ...own, sound: {...base.sound, ...own.sound}};
	text += `\t"${name}": {\n\t\t"loops": [\n`;
	const speeds = [];
	for (let rpm = engine.top; rpm > engine.idleRpm * 1.12; rpm /= STEP)
		speeds.unshift(Math.round(rpm / 10) * 10);
	const wanted = [["idle", engine.idleRpm, 0.04, 0], ...speeds.map(r => [`on${r}`, r, 1, 1]), ...speeds.map(r => [`off${r}`, r, 0, 2])];
	for (const [file, rpm, throttle, bank] of wanted) {
		const made = loop(engine, rpm, throttle);
		save(`audio/${name}_${file}.wav`, made.sides);
		text += `\t\t\t["${name}_${file}", ${made.rpm.toFixed(2)}, ${bank}],\n`;
	}
	// One quieter loop for the same car driven by an opponent, as loud as the other engines' loops
	const far = loop(engine, engine.top * 0.55, 1);
	const loud = Math.sqrt(far.sides[0].reduce((sum, v) => sum + v * v, 0) / far.sides[0].length);
	save(`audio/${name}_far.wav`, far.sides.map(side => side.map(v => v * 0.17 / loud)));
	text += '\t\t],\n\t\t"shifts": [\n';
	for (let g = 1; g < engine.gears.length; g++)
		for (const [from, to, share] of [[g, g + 1, 0.93], [g, g + 1, 0.62], [g + 1, g, 0.42], [g + 1, g, 0.62]]) {
			const made = shift(engine, from, to, engine.top * share);
			const file = `${name}_shift${from}${to}_${Math.round(share * 100)}`;
			save(`audio/${file}.wav`, made.sides);
			text += `\t\t\t["${file}", ${from}, ${to}, ${made.before.toFixed(0)}, ${made.after.toFixed(0)}],\n`;
		}
	text += "\t\t],\n\t},\n";
}
// Engines made by tools/make_engine_sim_sounds.py stay as they are
for (const made of before.matchAll(/^\t"(\w+)": \{\n[^]*?^\t\},\n/gm))
	if (!(made[1] in ENGINES))
		text += made[0];
GLib.file_set_contents("scripts/sound/engine_clips.gd", new TextEncoder().encode(text + "}\n"));
