// The online leaderboard of REDLINE, for Cloudflare Workers with a D1 database (README.md here says how to set it up).
//
//   GET    /v1/top?version=1&track=monza&road=dry&class=all   the ten best players, and your own place
//   POST   /v1/lap    {version, track, road, car, ms, name}      a lap; kept if it is your best with that car
//   DELETE /v1/me                                                 every lap of yours
//
// The header X-Player is a random key the game makes once. Only its hash is stored, and it is never sent to anybody
// else, so nobody can write laps for another player. No account, no e-mail, no address is kept.
// The game itself measures the laps, so a determined cheat can invent one. What the server can refuse: cars and circuits that
// do not exist, and times no car could drive (faster than FASTEST times the computer's lap, in boards.json).

import boards from "./boards.json" with { type: "json" };

const FASTEST = 0.8;
const SLOWEST_MS = 20 * 60 * 1000;
const ROWS = 10;
const BETWEEN = 5;            // seconds between two laps of one player
const MOST_BYTES = 1000;

const json = (body, status = 200) => new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });
const refuse = (why, status = 400) => json({ error: why }, status);
const whole = (v, from, to) => Number.isInteger(v) && v >= from && v <= to;
const has = (o, k) => typeof k === "string" && Object.hasOwn(o, k);

async function playerOf(request) {
	const key = request.headers.get("x-player") ?? "";
	if (!/^[0-9a-f]{32}$/.test(key)) return null;
	const hash = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(key));
	return [...new Uint8Array(hash)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

// Capitals, digits and a few signs, as the game's own font shows them
const cleanName = (n) => (typeof n === "string" ? n : "").toUpperCase().replace(/[^\p{L}\p{N} ._-]/gu, "").trim().slice(0, 12) || "DRIVER";

async function top(url, request, db) {
	const q = url.searchParams;
	const version = Number(q.get("version"));
	const [track, road, kind] = [q.get("track"), q.get("road"), q.get("class") ?? "all"];
	if (!whole(version, 1, 1000) || !has(boards.laps, track) || !boards.roads.includes(road)) return refuse("no such board");
	if (kind !== "all" && !Object.values(boards.classes).includes(kind)) return refuse("no such class");
	const where = "version = ?1 AND track = ?2 AND road = ?3 AND (?4 = 'all' OR class = ?4)";
	// SQLite: beside MIN(), the other columns come from the row that has the minimum
	const best = await db.prepare(`SELECT player, name, car, MIN(ms) AS ms, at FROM laps WHERE ${where} GROUP BY player ORDER BY ms, at LIMIT ${ROWS}`)
		.bind(version, track, road, kind).all();
	const me = await playerOf(request);
	let you = null;
	if (me) {
		const mine = await db.prepare(`SELECT car, MIN(ms) AS ms FROM laps WHERE ${where} AND player = ?5`).bind(version, track, road, kind, me).first();
		if (mine?.ms) {
			const ahead = await db.prepare(`SELECT COUNT(DISTINCT player) AS n FROM laps WHERE ${where} AND ms < ?5 AND player != ?6`)
				.bind(version, track, road, kind, mine.ms, me).first();
			you = { place: ahead.n + 1, car: mine.car, ms: mine.ms };
		}
	}
	return json({ rows: best.results.map((r) => ({ name: r.name, car: r.car, ms: r.ms, you: r.player === me })), you });
}

async function lap(request, env) {
	const me = await playerOf(request);
	if (!me) return refuse("no player key", 401);
	const text = await request.text();
	if (text.length > MOST_BYTES) return refuse("too long", 413);
	let l;
	try { l = JSON.parse(text); } catch { return refuse("not JSON"); }
	if (l === null || typeof l !== "object") return refuse("not a lap");
	if (!whole(l.version, 1, 1000) || !has(boards.laps, l.track) || !boards.roads.includes(l.road) || !has(boards.classes, l.car)) return refuse("no such board");
	const par = boards.laps[l.track][l.car][boards.roads.indexOf(l.road)];
	if (!whole(l.ms, Math.ceil(par * 1000 * FASTEST), SLOWEST_MS)) return refuse("no such time", 422);
	const now = Math.floor(Date.now() / 1000);
	const last = await env.DB.prepare("SELECT MAX(at) AS at FROM laps WHERE player = ?1").bind(me).first();
	if (last?.at && now - last.at < BETWEEN) return refuse("too soon", 429);
	const name = cleanName(l.name);
	await env.DB.batch([
		env.DB.prepare(`INSERT INTO laps (version, track, road, car, class, player, name, ms, at) VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9)
			ON CONFLICT DO UPDATE SET ms = excluded.ms, at = excluded.at WHERE excluded.ms < laps.ms`)
			.bind(l.version, l.track, l.road, l.car, boards.classes[l.car], me, name, l.ms, now),
		env.DB.prepare("UPDATE laps SET name = ?2 WHERE player = ?1 AND name != ?2").bind(me, name),
	]);
	return json({ ok: true });
}

async function forget(request, db) {
	const me = await playerOf(request);
	if (!me) return refuse("no player key", 401);
	await db.prepare("DELETE FROM laps WHERE player = ?1").bind(me).run();
	return json({ ok: true });
}

export default {
	async fetch(request, env) {
		const url = new URL(request.url);
		const what = `${request.method} ${url.pathname}`;
		try {
			if (what === "GET /v1/top") return await top(url, request, env.DB);
			if (what !== "POST /v1/lap" && what !== "DELETE /v1/me") return refuse("nothing here", 404);
			if (env.WRITES && !(await env.WRITES.limit({ key: request.headers.get("cf-connecting-ip") ?? "" })).success) return refuse("too many", 429);
			return what === "POST /v1/lap" ? await lap(request, env) : await forget(request, env.DB);
		} catch (e) {
			console.error(e);
			return refuse("the server has a problem", 500);
		}
	},
};
