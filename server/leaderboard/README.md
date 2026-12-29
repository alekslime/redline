# The online leaderboard

A small server for the best laps: one file (`worker.js`) for [Cloudflare Workers](https://workers.cloudflare.com), with a D1 database. Cloudflare's free plan is enough to begin with. Needs Node.

## Setting it up
In this folder:

1. `npx wrangler login` opens the browser; make a free account there or sign in.
2. `npx wrangler d1 create redline-leaderboard` prints a `database_id`. Put it into `wrangler.toml`.
3. `npx wrangler d1 execute redline-leaderboard --remote --file schema.sql` makes the table.
4. `npx wrangler deploy` puts it online and prints its address, like `https://redline-leaderboard.<you>.workers.dev`.
5. Put that address into `SERVER` at the top of `scripts/race/leaderboard.gd`, without a slash at the end.

As long as `SERVER` is empty, the game's leaderboard shows only the laps of its own computer and sends nothing.

## Trying it on this computer
`npx wrangler d1 execute redline-leaderboard --local --file schema.sql`, then `npx wrangler dev`, and `http://127.0.0.1:8787` as `SERVER`.

## Looking after it
- After a new car, a new circuit or new lap times: `python tools/make_boards.py` in the project folder, then `npx wrangler deploy` here. The server refuses cars it does not know.
- When the driving changes so much that old laps can't be compared: raise `VERSION` in `leaderboard.gd`. The boards begin empty; the old laps stay in the database.
- To take a name or a lap off: `npx wrangler d1 execute redline-leaderboard --remote --command "DELETE FROM laps WHERE name = 'NAME'"`

## What it keeps
Only for players who switch on "Share my laps": name, car, circuit, road, time, the moment, and the hash of a random key the game made. "Delete my laps" in the game removes all of it.

The game measures the laps itself, so somebody who changes the game can send an invented one. The server refuses times faster than 80 % of the computer's lap, and more than 30 laps a minute from one address; the rest is up to you.
