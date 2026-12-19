#!/usr/bin/env -S gjs -m
// Makes an engine's loops with the simulator at https://keir.is/revving by @probabletrain, used with permission.
// Its code is not part of this project: the tool fetches it, runs it here and keeps only the sound.
//   gjs -m tools/make_engine_sounds.js <empty folder for the site's scripts> [engine]
// Writes audio/<engine>_*.wav and prints the rows for EngineSound.SETS. The speed of the crankshaft is held while
// a loop is made, and a loop is a whole number of engine cycles, so it repeats without a seam.
import Gio from "gi://Gio";
import GLib from "gi://GLib";
import System from "system";

const SITE = "https://keir.is";
const RATE = 44100;
const TOP_PITCH = 293;          // EngineSound.TOP_PITCH
const LEVEL = 0.17;             // loudness of every loop; the game makes the engine louder with its speed
const STEP = 1.22;              // each loop is this much faster than the one before

// base: an engine of the site, by the start of its name. The rest replaces its numbers.
const ENGINES = {
	hoonicorn: {base: "Ford Mustang '69", idleRpm: 1100, redline: 7600, peakTorque: 976, muffler: 0.08, headerLength: 0.75, tailLength: 1.1,
		sound: {idleRough: 1.5, camOverlap: 1, chamberGain: 1.3}},
};
// How the site's page sets the mixer, but close to the exhaust, and without the wind, cabin, pops and echo: the game has its own
const MIX = {mic: 0.3, body: 2.5, room: 0.08, tunnel: false, scene: "none", tractionControl: false, master: 0.25, clip: 0, cabin: 0, wind: 0, openAir: true};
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

function params(e) {
	return {...e, firing: page.cA(e), banks: e.layout === "inline" ? 1 : 2, cycle: 720, limCut: e.limCut ?? 0.06, brakeG: 1, redline: e.redline * 1.3,      // or its limiter cuts in at the top
		...page.qL(e), vtecRpm: e.vtec ?? 0, twoStep: false, ...SOUND, ...e.sound, pops: 0, ...MIX};
}

/// Holds one engine speed and returns `cycles` turns of the engine, with the end faded into the beginning.
function loop(engine, rpm, throttle) {
	const p = new Processor();
	const send = data => p.port.onmessage({data});
	send({type: "params", params: params(engine)});
	send({type: "controls", controls: {throttle, clutch: 0, brake: 0, gear: 0, ignition: true, starter: true, launch: 0}});
	const one = RATE * 120 / rpm;                                  // samples in an engine cycle (two turns)
	const cycles = Math.max(8, Math.round(1.6 * RATE / one));      // long enough that the ear finds no pattern
	const length = Math.round(cycles * one), fade = Math.round(0.06 * RATE), warm = Math.round(1.5 * RATE);
	const out = new Float32Array(warm + length + fade + 128);
	const l = new Float32Array(128), r = new Float32Array(128);
	for (let at = 0; at + 128 <= out.length; at += 128) {
		p.process([], [[l, r]]);
		p.synth.omega = p.synth.omegaIn = rpm * Math.PI / 30;
		if (at > 0.5 * RATE)
			p.synth.c.starter = false;
		for (let i = 0; i < 128; i++)
			out[at + i] = (l[i] + r[i]) / 2;
	}
	if (!p.synth.running)
		print(`  ${rpm} rpm: the engine does not run`);
	const a = out.slice(warm, warm + length);
	for (let i = 0; i < fade; i++) {                                // what would come next, going over into the start
		const t = i / fade;
		a[i] = a[i] * Math.sqrt(t) + out[warm + length + i] * Math.sqrt(1 - t);
	}
	return a;
}

function save(path, a) {
	const mean = a.reduce((s, v) => s + v, 0) / a.length;
	const loud = Math.sqrt(a.reduce((s, v) => s + (v - mean) ** 2, 0) / a.length);
	const top = a.reduce((s, v) => Math.max(s, Math.abs(v - mean)), 0);
	const k = Math.min(LEVEL / loud, 0.97 / top);
	const b = new DataView(new ArrayBuffer(44 + a.length * 2));
	[0x52494646, 36 + a.length * 2, 0x57415645, 0x666d7420, 16, 0x00010001, RATE, RATE * 2, 0, 0x64617461, a.length * 2].forEach((v, i) => {
		if (i === 5) { b.setUint16(20, 1, true); b.setUint16(22, 1, true); }
		else if (i === 8) { b.setUint16(32, 2, true); b.setUint16(34, 16, true); }
		else b.setUint32(i * 4, v, [1, 4, 6, 7, 10].includes(i));
	});
	a.forEach((v, i) => b.setInt16(44 + i * 2, Math.round((v - mean) * k * 32767), true));
	GLib.file_set_contents(path, new Uint8Array(b.buffer));
	return [loud, top / loud];
}

for (const [name, own] of Object.entries(ENGINES)) {
	if (System.programArgs[1] && System.programArgs[1] !== name)
		continue;
	const base = page.PG.find(e => e.name.startsWith(own.base));
	const engine = {...base, ...own, sound: {...base.sound, ...own.sound}};
	const pitch = rpm => (rpm / engine.redline * TOP_PITCH).toFixed(1);
	print(`\t"${name}": [`);
	save(`audio/${name}_idle.wav`, loop(engine, engine.idleRpm, 0.06));
	print(`\t\t["idle", ${pitch(engine.idleRpm)}, 0],`);
	const speeds = [];
	for (let rpm = engine.redline; rpm > engine.idleRpm * 1.25; rpm /= STEP)
		speeds.unshift(Math.round(rpm / 10) * 10);
	for (const [kind, throttle, bank] of [["on", 1, 1], ["off", 0, 2]])
		for (const rpm of speeds) {
			const [loud, peak] = save(`audio/${name}_${kind}${rpm}.wav`, loop(engine, rpm, throttle));
			print(`\t\t["${kind}${rpm}", ${pitch(rpm)}, ${bank}],      // ${loud.toFixed(3)} ${peak.toFixed(1)}`);
		}
	print("\t],");
}
