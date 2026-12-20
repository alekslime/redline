class_name Championship
extends RefCounted
## A season of five races against the same nine drivers, with points for each place. It is saved after every race,
## so it can go on another day. While one of its races runs, it lends GameSettings its own circuit, weather, car and
## so on; what you chose for single races comes back afterwards.

const PATH := "user://championship.cfg"
const ROUNDS := [[0, 0], [1, 1], [0, 4], [1, 3], [0, 5]]           ## [circuit, look]: GameSettings.TRACKS, LOOK_NAMES
const POINTS: Array[int] = [25, 18, 15, 12, 10, 8, 6, 4, 2, 1]
const RIVALS := 3                        ## index into GameSettings.RIVAL_CHOICES: a full grid
const YOU := "YOU"

static var running := false              ## one has been started, and is not over or given up
static var round := 0                    ## the next race; ROUNDS.size() = all driven
static var points := {}                  ## driver -> points
static var gained := {}                  ## the same for the last race alone
static var places: Array = []            ## your place in each race so far
static var dice := 0                     ## makes the drivers sit in the same cars at every race
# Chosen before the first race
static var car := 0
static var level := 1                    ## index into GameSettings.LEVEL_NAMES
static var opponents := 1                ## index into GameSettings.FIELD_NAMES
static var length := 2                   ## index into GameSettings.LAP_CHOICES, at least 1


static func start() -> void:
	running = true
	round = 0
	points = {}
	gained = {}
	places = []
	dice = randi() % 1000000
	car = GameSettings.car
	save()


static func give_up() -> void:
	running = false
	round = 0
	save()


static func is_over() -> bool:
	return round >= ROUNDS.size()


## Puts the next race into the settings.
static func prepare() -> void:
	var r: Array = ROUNDS[mini(round, ROUNDS.size() - 1)]
	GameSettings.lend({"track": r[0], "look": r[1], "car": car, "race_length": length, "rivals": RIVALS,
			"level": level, "opponents": opponents})


## The race is over: `order` is the names from first to last.
static func score(order: Array[String]) -> void:
	gained = {}
	for i in order.size():
		gained[order[i]] = POINTS[i] if i < POINTS.size() else 0
		points[order[i]] = int(points.get(order[i], 0)) + gained[order[i]]
	places.append(order.find(YOU) + 1)
	round += 1
	save()


## The table: [name, points, points of the last race, is it you], best first. Who won the last race goes first on a tie.
static func table() -> Array:
	var rows := []
	for who: String in points:
		rows.append([who, int(points[who]), int(gained.get(who, 0)), who == YOU])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1] if a[1] != b[1] else a[2] > b[2])
	return rows


## Your place in the table, 1 = leading.
static func standing() -> int:
	var rows := table()
	for i in rows.size():
		if rows[i][3]:
			return i + 1
	return 0


static func load_all() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	running = cfg.get_value("season", "running", false)
	round = clampi(int(cfg.get_value("season", "round", 0)), 0, ROUNDS.size())
	var p: Variant = cfg.get_value("season", "points", {})
	points = p if p is Dictionary else {}
	var g: Variant = cfg.get_value("season", "gained", {})
	gained = g if g is Dictionary else {}
	var pl: Variant = cfg.get_value("season", "places", [])
	places = pl if pl is Array else []
	dice = int(cfg.get_value("season", "dice", 0))
	car = clampi(int(cfg.get_value("season", "car", 0)), 0, GameSettings.CARS.size() - 1)
	level = clampi(int(cfg.get_value("season", "level", 1)), 0, GameSettings.LEVEL_NAMES.size() - 1)
	opponents = clampi(int(cfg.get_value("season", "opponents", 1)), 0, GameSettings.FIELD_NAMES.size() - 1)
	length = clampi(int(cfg.get_value("season", "length", 2)), 1, GameSettings.LAP_CHOICES.size() - 1)


static func save() -> void:
	var cfg := ConfigFile.new()
	for pair: Array in [["running", running], ["round", round], ["points", points], ["gained", gained], ["places", places],
			["dice", dice], ["car", car], ["level", level], ["opponents", opponents], ["length", length]]:
		cfg.set_value("season", pair[0], pair[1])
	cfg.save(PATH)
