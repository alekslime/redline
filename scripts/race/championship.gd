class_name Championship
extends RefCounted
## The career: a short championship for every class of car, and the open one for any car, each against the same nine
## drivers with points for each place. Every championship is saved after every race and goes on another day, also when
## another one was driven meanwhile. While one of its races runs, it lends GameSettings its own circuit, weather, car
## and so on; what you chose for single races comes back afterwards.
##
## What it gives: the first car of every class is yours from the start. A place on the podium of a race wins the next
## one in the list, the title wins all that are left, and a place on the podium of the championship opens the next.
## Only your own cars are locked; opponents drive any. Settings > Driving > Everything unlocked ends all of that.

const PATH := "user://championship.cfg"
const POINTS: Array[int] = [25, 18, 15, 12, 10, 8, 6, 4, 2, 1]
const RIVALS := 3                        ## index into GameSettings.RIVAL_CHOICES: a full grid
const YOU := "YOU"
const PODIUM := 3
const FIELD := 5                         ## opponents come in the cars of the class nearest to yours in pace, this many kinds
const OPEN := 6                          ## index into SEASONS: any car, and your choice of opponents

## Every championship. `cars` by file name, the first one yours from the start, the others in the order they are won.
## `rounds`: [circuit, look], see GameSettings.TRACKS and LOOK_NAMES. `after`: the championship that opens it.
const SEASONS := [
	{id = "road", name = "ROAD", about = "Everyday cars, and a few that only look it", after = -1,
		cars = ["toyota_corolla_runx", "opel_zafira", "smart_fortwo", "renault_twingo", "hyundai_tucson", "range_rover_evoque",
				"mercedes_s500", "ford_raptor_r", "mercedes_s65"],
		rounds = [[5, 0], [0, 0], [3, 1], [4, 2]]},
	{id = "classics", name = "CLASSICS", about = "Old cars, little grip and no electronics", after = 0,
		cars = ["mazda_mx5", "golf_gti", "bmw_m3_e30", "chevrolet_corvette_1953", "lancia_delta_integrale", "porsche_930_turbo",
				"bentley_blue_train"],
		rounds = [[5, 1], [3, 0], [1, 2], [0, 4]]},
	{id = "heavy", name = "HEAVY", about = "A lorry, a van and a bus, on circuits not made for them", after = 0,
		cars = ["daf_cf", "lct_3000", "scania_bus"],
		rounds = [[5, 1], [4, 5], [0, 2], [3, 0]]},
	{id = "sports", name = "SPORTS", about = "Fast road cars from three continents", after = 1,
		cars = ["porsche_911", "dodge_challenger", "nissan_350z_rachel", "nissan_skyline_r34", "mitsubishi_evo9",
				"dodge_charger_hellcat", "mazda_rx7_veilside", "dodge_demon", "dodge_viper_patrol"],
		rounds = [[4, 0], [1, 1], [5, 3], [2, 4]]},
	{id = "supercars", name = "SUPERCARS", about = "The posters from the bedroom wall", after = 3,
		cars = ["lamborghini_countach", "lamborghini_aventador", "pagani_zonda_c12", "ferrari_enzo", "xiaomi_su7_ultra",
				"ferrari_f40", "bugatti_veyron"],
		rounds = [[3, 1], [0, 3], [1, 0], [2, 6]]},
	{id = "race", name = "RACE", about = "Cars that were built to race", after = 4,
		cars = ["maserati_gt3", "derby_car", "hoonicorn", "bmw_m3_gtr", "infiniti_q50_btcc", "opel_astra_dtm", "mercedes_c_dtm",
				"mercedes_amg_gt3", "ligier_js2_r", "ferrari_296_challenge"],
		rounds = [[0, 0], [1, 4], [4, 3], [2, 0]]},
	{id = "open", name = "OPEN", about = "Any car of yours, against whom you like, over six races", after = -1, cars = [],
		rounds = [[0, 0], [1, 1], [2, 2], [0, 4], [1, 3], [0, 5]]},
]

static var which := 0                    ## the championship on show, index into SEASONS
static var running := false              ## it has been started, and is not over or given up
static var round := 0                    ## the next race; rounds().size() = all driven
static var points := {}                  ## driver -> points
static var gained := {}                  ## the same for the last race alone
static var places: Array = []            ## your place in each race so far
static var dice := 0                     ## makes the drivers sit in the same cars at every race
# Chosen before the first race
static var car := 0
static var level := 1                    ## index into GameSettings.LEVEL_NAMES
static var opponents := 1                ## index into GameSettings.FIELD_NAMES; only the open championship asks
static var length := 2                   ## index into GameSettings.LAP_CHOICES, at least 1
# The whole career
static var trophies := {}                ## id of a championship -> your best final place
static var won := {}                     ## file name of a car -> true: won in the career
# What the last race brought, for the results screen
static var new_cars: Array[int] = []     ## indices into GameSettings.CARS
static var opened: Array[int] = []       ## indices into SEASONS


static func season() -> Dictionary:
	return SEASONS[which]


static func rounds() -> Array:
	return SEASONS[which].rounds


# ------------------------------------------------------------------ what is yours

static func file_of(i: int) -> String:
	return GameSettings.CARS[i].get_file().get_basename()


static func _index_of(file: String) -> int:
	return GameSettings.CARS.find("res://cars/%s.tres" % file)


## Which championship car `i` belongs to, or -1.
static func class_of(i: int) -> int:
	for n in SEASONS.size():
		if file_of(i) in SEASONS[n].cars:
			return n
	return -1


## The cars of championship `n` that are installed here, in the order they are won; every car for the open one.
static func cars_of(n: int) -> Array[int]:
	var out: Array[int] = []
	var files: Array = SEASONS[n].cars
	for i: int in (range(GameSettings.CARS.size()) if files.is_empty() else files.map(_index_of)):
		if GameSettings.installed(i):
			out.append(i)
	return out


## Whether you may drive car `i`.
static func owns(i: int) -> bool:
	if GameSettings.all_unlocked or won.has(file_of(i)):
		return true
	var n := class_of(i)
	return n < 0 or (GameSettings.installed(i) and cars_of(n)[0] == i)


static func owned_of(n: int) -> int:
	return cars_of(n).filter(owns).size()


## Whether championship `n` may be driven. One that is running always goes on.
static func is_open(n: int) -> bool:
	var before: int = SEASONS[n].after
	return before < 0 or GameSettings.all_unlocked or trophies.has(SEASONS[n].id) \
			or int(trophies.get(SEASONS[before].id, 99)) <= PODIUM or is_running(n)


static func is_running(n: int) -> bool:
	return _read(n, "running", false)


static func round_of(n: int) -> int:
	return mini(int(_read(n, "round", 0)), SEASONS[n].rounds.size() - 1)


static func titles() -> int:
	return trophies.values().count(1)


## The next car a place on the podium wins, or -1 when all are yours.
static func next_prize() -> int:
	if season().cars.is_empty():
		return -1
	for i in cars_of(which):
		if not owns(i):
			return i
	return -1


## No car that is still locked stays chosen: the first one of its class takes its place.
static func check_cars() -> void:
	if not owns(GameSettings.car):
		GameSettings.car = cars_of(class_of(GameSettings.car))[0]
	if not owns(GameSettings.car2):
		GameSettings.car2 = cars_of(class_of(GameSettings.car2))[0]


# ------------------------------------------------------------------ one championship

## Puts championship `n` on show, as it was left.
static func select(n: int) -> void:
	which = clampi(n, 0, SEASONS.size() - 1)
	running = _read(which, "running", false)
	round = clampi(int(_read(which, "round", 0)), 0, rounds().size())
	points = _read(which, "points", {})
	gained = _read(which, "gained", {})
	places = _read(which, "places", [])
	dice = int(_read(which, "dice", 0))
	level = clampi(int(_read(which, "level", 1)), 0, GameSettings.LEVEL_NAMES.size() - 1)
	opponents = clampi(int(_read(which, "opponents", 1)), 0, GameSettings.FIELD_NAMES.size() - 1)
	length = clampi(int(_read(which, "length", 2)), 1, GameSettings.LAP_CHOICES.size() - 1)
	var cars := cars_of(which)
	car = GameSettings.stand_in(int(_read(which, "car", GameSettings.car if which == OPEN else cars[0])))
	if not car in cars or not owns(car):
		car = GameSettings.car if which == OPEN else cars[0]


static func start() -> void:
	running = true
	round = 0
	points = {}
	gained = {}
	places = []
	new_cars = []
	opened = []
	dice = randi() % 1000000
	save()


static func give_up() -> void:
	running = false
	round = 0
	save()


static func is_over() -> bool:
	return round >= rounds().size()


## The cars of the class nearest to yours in pace: the slowest could not follow the fastest, however hard it tried.
static func field_cars() -> Array[int]:
	var out: Array[int] = []
	if which == OPEN:
		return out
	var pace := func(i: int) -> float: return (load(GameSettings.CARS[i]) as CarSpec).lap_seconds
	var mine: float = pace.call(car)
	out = cars_of(which)
	out.sort_custom(func(a: int, b: int) -> bool: return absf(pace.call(a) - mine) < absf(pace.call(b) - mine))
	return out.slice(0, FIELD)


## Puts the next race into the settings.
static func prepare() -> void:
	var r: Array = rounds()[mini(round, rounds().size() - 1)]
	new_cars = []
	opened = []
	GameSettings.lend({"track": r[0], "look": r[1], "car": car, "race_length": length, "rivals": RIVALS,
			"level": level, "opponents": opponents if which == OPEN else 1, "field_cars": field_cars()})


## The race is over: `order` is the names from first to last.
static func score(order: Array[String]) -> void:
	gained = {}
	for i in order.size():
		gained[order[i]] = POINTS[i] if i < POINTS.size() else 0
		points[order[i]] = int(points.get(order[i], 0)) + gained[order[i]]
	places.append(order.find(YOU) + 1)
	round += 1
	_reward(places.back())
	save()


## The prizes of the race just driven, and of the championship when it was the last one.
static func _reward(place: int) -> void:
	new_cars = []
	opened = []
	var shut := range(SEASONS.size()).filter(func(n: int) -> bool: return not is_open(n))
	if place <= PODIUM and next_prize() >= 0:
		_win(next_prize())
	if is_over():
		var final := standing()
		trophies[season().id] = mini(final, int(trophies.get(season().id, 99)))
		while final == 1 and next_prize() >= 0:
			_win(next_prize())
	for n: int in shut:
		if is_open(n):
			opened.append(n)


static func _win(i: int) -> void:
	won[file_of(i)] = true
	new_cars.append(i)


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


# ------------------------------------------------------------------ on disk

static var _file: ConfigFile = null


## The open championship keeps the place of the only one there was before the career, so that one goes on.
static func _section(n: int) -> String:
	return "season" if n == OPEN else "season_" + SEASONS[n].id


## A saved value of championship `n`, or `otherwise` when there is none of that kind.
static func _read(n: int, key: String, otherwise: Variant) -> Variant:
	var v: Variant = _file.get_value(_section(n), key, otherwise) if _file else otherwise
	return v if typeof(v) == typeof(otherwise) else otherwise


static func load_all() -> void:
	_file = ConfigFile.new()
	_file.load(PATH)                     # a missing file just leaves a career not begun
	trophies = _dictionary("trophies")
	won = _dictionary("won")
	if not _file.has_section("career"):
		# The first time with a career: the cars you drive already stay yours
		for i: int in [GameSettings.car, GameSettings.car2]:
			if not owns(i):
				won[file_of(i)] = true
	select(int(_file.get_value("career", "which", OPEN if _read(OPEN, "running", false) else 0)))
	check_cars()


static func _dictionary(key: String) -> Dictionary:
	var v: Variant = _file.get_value("career", key, {})
	return v if v is Dictionary else {}


static func save() -> void:
	if _file == null:
		_file = ConfigFile.new()
	for pair: Array in [["which", which], ["trophies", trophies], ["won", won]]:
		_file.set_value("career", pair[0], pair[1])
	for pair: Array in [["running", running], ["round", round], ["points", points], ["gained", gained], ["places", places],
			["dice", dice], ["car", car], ["level", level], ["opponents", opponents], ["length", length]]:
		_file.set_value(_section(which), pair[0], pair[1])
	_file.save(PATH)
