// Lets Node run tools/make_engine_sounds.js where there is no gjs: the few calls it needs from the GNOME libraries.
import {registerHooks} from "node:module";
import {existsSync, readFileSync, writeFileSync} from "node:fs";
import {spawnSync} from "node:child_process";

globalThis.print = console.log;
globalThis.gjsForNode = {
	"gi://GLib": {
		FileTest: {EXISTS: 0},
		file_test: existsSync,
		file_get_contents: path => [true, readFileSync(path)],
		file_set_contents: (path, data) => writeFileSync(path, data),
	},
	"gi://Gio": {
		SubprocessFlags: {NONE: 0},
		Subprocess: {new: ([command, ...args]) => ({wait_check() {
			if (spawnSync(command, args, {stdio: "inherit"}).status !== 0)
				throw new Error(`${command} failed`);
		}})},
	},
	system: {programArgs: process.argv.slice(2)},
};
registerHooks({
	resolve: (name, context, next) => name in gjsForNode ? {url: `gjs:${name}`, shortCircuit: true} : next(name, context),
	load: (url, context, next) => url.startsWith("gjs:")
		? {format: "module", source: `export default globalThis.gjsForNode[${JSON.stringify(url.slice(4))}];`, shortCircuit: true}
		: url.endsWith("make_engine_sounds.js") ? {format: "module", source: readFileSync(new URL(url)), shortCircuit: true} : next(url, context),
});
