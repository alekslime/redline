-- One row for every player, circuit, road and car: their best lap. Times in milliseconds.
CREATE TABLE IF NOT EXISTS laps (
	version INTEGER NOT NULL,     -- of the driving; see Leaderboard.VERSION in the game
	track   TEXT NOT NULL,
	road    TEXT NOT NULL,        -- dry, wet or snow
	car     TEXT NOT NULL,
	class   TEXT NOT NULL,
	player  TEXT NOT NULL,        -- SHA-256 of the key only that player's game knows
	name    TEXT NOT NULL,
	ms      INTEGER NOT NULL,
	at      INTEGER NOT NULL,     -- seconds since 1970
	PRIMARY KEY (version, track, road, car, player)
);
CREATE INDEX IF NOT EXISTS by_time ON laps (version, track, road, ms);
CREATE INDEX IF NOT EXISTS by_player ON laps (player, at);
