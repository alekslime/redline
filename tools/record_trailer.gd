extends SceneTree
## Records the takes of the trailer with Godot's movie maker: every frame at exactly 50 per second, however slow the
## computer, with the game's own sound. Run through tools/record_trailer.sh, which sets the size to 1920x1080:
##   bash tools/record_trailer.sh <take> <folder>      take: garage, menus, start or swaps
## start and swaps take an angle after a "_" (swaps_front, start_wheel...): the race runs the same every time, so
## the takes of one race from several angles cut together frame for frame. See ANGLES.
## Times are in beats of the music (Tayla - Resolution, 83.4 per minute). The script prints "MARK <name> <frame>"
## lines, so the editing knows which frame is which beat.
##   garage  close-ups of the details of seven cars in the studio, one for each beat
##   menus   the main menu, then the car selection with a new car on every beat
##   start   on the grid at Spa: the five lights come on, one per beat, go out on the next, and the race starts
##   swaps   at full speed on Spa's long stretch: the car turns into another one on the beat, keeping its speed
##   silverstone, suzuka   the same in other weather on the other circuits, a new car every two beats (see LAPS)
##   snow, nightrain       short laps in snow at Spa and in the rain at night at Silverstone
##   change  golden hour at Spa turns to rain in a few seconds: the game's changing weather, sped up
##   race    a race at Suzuka against nine opponents, from the back of the grid (see RACE); "raceprep" races it
##           first, without a window, and saves it
##   trial   a time trial at Spa against the ghost of a slower lap; "trialprep" drives that lap first (headless)
##   split   two players on one screen at Silverstone, both driven by the computer
##   lobby   an online lobby with eight people: this game hosts, seven copies of it join over this computer
##   online  an online race, played back: "onlineprep" hosts it for real with copies joining ("join_<n>"), in
##           real time and without a window, and saves the race; this take shows it again from every angle
##   crash   a car runs into a wall in slow motion, with the damage on
##   hero, boys, bus, night, rain, super, super2, jdm, muscle, trucks, snowlap, germans, wetnight
##           longer laps for the Instagram reels, best with the close angles low, kerb, livery, golden and rear:
##           four to six cars, in colours of their own (see LAPS)
## The *prep and join takes record nothing and run without a window: run raceprep and trialprep with --headless
## (as record_trailer.sh does, without --write-movie); tools/record_online.sh runs the online ones.

const BEAT := 0.72672                ## seconds; 64 beats from 1:56.98 to 2:43.49 in the song
const TRACK := 2                     ## Spa, for the start
const LOOK := 1                      ## golden hour
## The flying laps. track and look: as in GameSettings; from: the point of the racing line where it starts, at
## speed (metres per second); first: the car; swaps: [beat after the first mark, car]; beats: how long it is.
const LAPS := {
	# Spa from the dip of Eau Rouge: a car every bar, then every half bar
	"swaps": {"track": 2, "look": 1, "from": 60, "speed": 24.5, "first": 0, "beats": 24,
			"swaps": [[4, 4], [8, 21], [12, 22], [16, 28], [18, 25], [20, 15], [22, 11]]},
	# Silverstone in the rain, out of Luffield onto the long run to Copse
	"silverstone": {"track": 0, "look": 4, "from": 784, "speed": 35.5, "first": 10, "beats": 16,
			"swaps": [[2, 8], [4, 29], [6, 31], [8, 12], [10, 27], [12, 9], [14, 17]]},
	# Suzuka at night, from Spoon onto the back straight and 130R
	"suzuka": {"track": 1, "look": 3, "from": 760, "speed": 50.0, "first": 30, "beats": 16,
			"swaps": [[2, 26], [4, 24], [6, 23], [8, 13], [10, 20], [12, 16], [14, 14]]},
	# Snow at Spa, through Eau Rouge; the night rain at Silverstone, the same run as in "silverstone"
	"snow": {"track": 2, "look": 5, "from": 60, "speed": 22.0, "first": 22, "beats": 4, "swaps": [[2, 12]]},
	"nightrain": {"track": 0, "look": 10, "from": 784, "speed": 35.5, "first": 4, "beats": 4, "swaps": [[2, 15]]},
	# Golden hour turns to rain on the long run up to Les Combes: to = the look it turns into, over `beats`
	"change": {"track": 2, "look": 1, "from": 60, "speed": 24.5, "first": 28, "beats": 8, "swaps": [], "to": 7},
	# Laps for the Instagram reels, filmed with the close angles. paints: car -> its colour; colours: car -> a colour of
	# our own, for a shade the car does not offer
	"hero": {"track": 0, "look": 1, "from": 120, "speed": 30.0, "first": 10, "beats": 24,
			"swaps": [[6, 4], [12, 15], [18, 7]], "paints": {10: 2, 4: 7, 15: 7, 7: 0}},
	"boys": {"track": 2, "look": 1, "from": 60, "speed": 24.5, "first": 14, "beats": 24,
			"swaps": [[4, 1], [8, 8], [12, 27], [16, 13], [20, 17]], "paints": {14: 0, 8: 7, 27: 0, 13: 6, 17: 0},
			"colours": {1: Color(0.2, 0.21, 0.22)}},
	"bus": {"track": 0, "look": 0, "from": 330, "speed": 22.0, "first": 20, "beats": 16, "swaps": [], "paints": {20: 0}},
	"night": {"track": 1, "look": 3, "from": 760, "speed": 40.0, "first": 31, "beats": 24,
			"swaps": [[6, 22], [12, 11], [18, 0]], "paints": {31: 0, 22: 0, 11: 0, 0: 6}},
	"rain": {"track": 0, "look": 4, "from": 330, "speed": 30.0, "first": 6, "beats": 24,
			"swaps": [[6, 7], [12, 25], [18, 29]], "paints": {6: 0, 7: 0, 25: 6, 29: 0}},
	"super": {"track": 2, "look": 1, "from": 60, "speed": 24.5, "first": 21, "beats": 24,
			"swaps": [[6, 22], [12, 28], [18, 15]], "paints": {21: 0, 22: 0, 28: 0, 15: 4}},
	# The same without the Enzo, which cannot take the F40's speed into Raidillon and crashes there
	"super2": {"track": 2, "look": 1, "from": 60, "speed": 24.5, "first": 21, "beats": 24,
			"swaps": [[6, 28], [12, 15], [18, 11]], "paints": {21: 0, 28: 0, 15: 4, 11: 0}},
	"jdm": {"track": 1, "look": 1, "from": 760, "speed": 45.0, "first": 31, "beats": 24,
			"swaps": [[6, 29], [12, 17], [18, 27]], "paints": {31: 0, 29: 0, 17: 0, 27: 0}},
	"muscle": {"track": 0, "look": 6, "from": 784, "speed": 35.5, "first": 2, "beats": 24,
			"swaps": [[6, 23], [12, 26], [18, 30]], "paints": {2: 6, 23: 0, 26: 1, 30: 0}},
	"trucks": {"track": 2, "look": 1, "from": 60, "speed": 22.0, "first": 18, "beats": 24,
			"swaps": [[6, 19], [12, 12], [18, 9]], "paints": {18: 6, 19: 6, 12: 7, 9: 7}},
	"snowlap": {"track": 2, "look": 5, "from": 60, "speed": 22.0, "first": 21, "beats": 24,
			"swaps": [[6, 12], [12, 11], [18, 28]], "paints": {21: 0, 12: 7, 11: 0, 28: 0}},
	"germans": {"track": 0, "look": 1, "from": 120, "speed": 30.0, "first": 3, "beats": 24,
			"swaps": [[6, 24], [12, 8], [18, 25]], "paints": {3: 0, 24: 0, 8: 7, 25: 0}},
	"wetnight": {"track": 0, "look": 10, "from": 784, "speed": 35.5, "first": 26, "beats": 24,
			"swaps": [[6, 22], [12, 15], [18, 0]], "paints": {26: 1, 22: 0, 15: 7, 0: 6}},
}
const CHANGE_SKY := 0.55             ## share of the change in which the sky closes; the rain starts half way
## The race: the opponents' cars are of your car's class; "Easy" opponents, so you pass them
const RACE := {"track": 1, "look": 6, "car": 25, "rivals": 3, "opponents": 1, "level": 0}
const RACE_LENGTH := 30.0            ## seconds of the race saved, from lights out
const RACE_SEEK := 8.0               ## where the race takes start showing it
## The time trial: ghost = how good the driver of the ghost's lap was (1 = as good as you), ahead = seconds it starts
## in front of you
const TRIAL := {"track": 2, "look": 0, "car": 21, "from": 60, "speed": 24.5, "beats": 14, "ghost": 0.96, "ahead": 0.3}
const SPLIT := {"track": 0, "look": 2, "car": 28, "car2": 22}
## Online: [name, car] of the host, then of everyone who joins; the race has the first `racing` of them
const ONLINE := {"track": 2, "look": 9, "racing": 6, "people": [["REDLINE", 21], ["KAITO", 22], ["NOVA", 15],
		["MARLOW", 28], ["RENZO", 4], ["IVY", 25], ["OSKAR", 11], ["DASH", 23]]}
const ONLINE_SEEK := 3.0             ## seconds after lights out the online take starts showing the race
## The crash: driven from `from` until line point `turn`, then it steers into the nearest wall. slow: time runs at
## this speed from `slow_after` seconds after it turns (just before it hits, found with a run without a window)
const CRASH := {"track": 1, "look": 1, "car": 4, "from": 20, "speed": 50.0, "turn": 45, "steer": 1.0, "slow": 0.25, "slow_after": 5.0}
const DATA := "res://.godot/trailer_%s.dat"     ## what the *prep takes save for the takes; .godot is not in git
const MENU_CAR := 21                 ## the Ferrari F40, from straight above behind the main menu
const LIFT := 0.12                   ## metres a new car starts above where the last one was
const WARM := 3.0                    ## seconds of driving before the first mark
## Garage: [car, close-up], the close-ups of the studio camera (MenuCamera), through its long lens
const SHOTS := [
	[21, "light"], [21, "wheel"], [21, "wing_close"],
	[22, "grille"], [22, "rear_wheel"], [22, "light"],
	[28, "wheel"], [28, "grille"], [28, "bonnet"],
	[4, "light"], [4, "wing_close"], [4, "rear_wheel"],
	[15, "light"], [15, "wheel"],
	[11, "grille"], [11, "wheel"],
	[25, "wing_close"], [25, "light"],
]
const SHOT_TIME := 1.3               ## seconds; a beat is 0.73, the rest is room to cut
## Race angles. Cameras of the game: [ChaseCamera mode]. Cameras on the car: [from, looks at, field of view], in
## metres in the car's space (x to the right, y up, -z ahead), held still on the car like a camera rig.
const ANGLES := {
	"": [0],
	"bonnet": [4],
	"cinematic": [6],
	"front": [Vector3(0.0, 0.85, -7.5), Vector3(0.0, 0.55, 0.0), 38.0],
	"wheel": [Vector3(-2.0, 0.32, -3.3), Vector3(-0.85, 0.45, 1.5), 48.0],
	"heli": [Vector3(4.5, 5.5, 8.5), Vector3(0.0, 0.4, -2.0), 34.0],
	# Close and low, the way the first cinematic pictures were taken (cinematic.gd); a fourth number tilts it, degrees
	"low": [Vector3(2.6, 0.5, -4.0), Vector3(0.0, 0.4, 0.0), 36.0, 4.0],
	"kerb": [Vector3(1.1, 0.28, -4.6), Vector3(0.0, 0.45, 0.2), 42.0, -5.0],
	"livery": [Vector3(1.7, 0.55, 2.0), Vector3(0.0, 0.55, -0.6), 62.0, -8.0],
	"golden": [Vector3(-3.2, 0.55, -4.4), Vector3(0.0, 0.5, -0.3), 30.0, -4.0],
	"rear": [Vector3(-2.8, 0.9, 5.4), Vector3(0.0, 0.5, -0.5), 38.0],
	"above": [Vector3(-9.0, 14.0, 5.0), Vector3(0.0, 0.0, -3.0), 32.0],
	# The same, far enough back for the bus and the lorries (the car angles are inside a bus)
	"busfront": [Vector3(4.2, 0.6, -10.5), Vector3(0.0, 1.4, -1.0), 46.0, 3.0],
	"busside": [Vector3(-8.0, 1.0, -2.0), Vector3(0.0, 1.3, 0.5), 40.0, -3.0],
	"busrear": [Vector3(-3.6, 1.8, 12.0), Vector3(0.0, 1.3, -1.0), 40.0],
}

var _frame := 0
var _game: Node
var _rig: Camera3D                   # the camera on the car, for those angles
var _rig_at: Array                   # [from, looks at, field of view, tilt]
var _colours := {}                   # car -> a colour of our own (LAPS colours)
var _rig_grows := false              # the rig moves out on big cars (see _process)


func _initialize() -> void:
	GameSettings.track = TRACK
	GameSettings.look = LOOK
	GameSettings.msaa = 2
	GameSettings.resolution = 100        # never Auto: a take is not watched live
	GameSettings.ghost = false
	GameSettings.camera = 0
	GameSettings.car = 0
	GameSettings.damage = GameSettings.Damage.OFF     # a swap would look like a crash to it: the new car "jumps" to full speed
	GameSettings.qualifying = false
	GameSettings.changing_weather = false
	seed(7)                          # the opponents' cars, reactions and moves: the same in every take of one race
	_run.call_deferred()


func _process(_delta: float) -> bool:
	_frame += 1
	if _rig and _game and _game.car:
		var tr: Transform3D = _game.car.get_global_transform_interpolated()
		# the close angles are set for a car: on a lorry or the bus they move out with its size
		var k := maxf(1.0, _game.car.wheelbase / 2.75) if _rig_grows else 1.0
		_rig.global_position = tr * ((_rig_at[0] as Vector3) * k)
		_rig.look_at(tr * ((_rig_at[1] as Vector3) * k), tr.basis.y)
		if _rig_at.size() > 3:
			_rig.rotate_object_local(Vector3.BACK, deg_to_rad(_rig_at[3]))
	return false


## Points the race at one of ANGLES.
func _use_angle(angle: String) -> void:
	var a: Array = ANGLES[angle]
	if a.size() == 1:
		_game.cam.set_mode(a[0])
		return
	_rig_at = a
	_rig_grows = angle in ["low", "kerb", "livery", "golden", "rear"]
	_rig = Camera3D.new()
	_rig.far = 4000.0
	# Moved every frame by _process: the engine must not also glide it between physics steps, or it judders
	_rig.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_rig.fov = a[2]
	_rig.near = 0.05
	_game.add_child(_rig)
	_rig.make_current()


func _mark(what: String) -> void:
	var c: Car = _game.car if _game else null
	var off := 0
	if c:
		for w: VehicleWheel3D in c.wheels():
			if not c.is_on_road(w):
				off += 1
	print("MARK %s %d  %s %.0f km/h, %d wheels off the road, line point %d, gear %d" % [what, _frame, c.spec.label if c else "", c.linear_velocity.length() * 3.6 if c else 0.0, off, _game.circuit.nearest_index(c.global_position) if c and _game.circuit else -1, c.gear if c else 0])


## Waits until `seconds` after the frame `from`.
func _until(from: int, seconds: float) -> void:
	while _frame < from + roundi(seconds * 50.0):
		await process_frame


func _run() -> void:
	var full: String = OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else "swaps"
	var take := full.get_slice("_", 0)
	var angle := full.substr(take.length() + 1)
	var person := 0                     # join_<n>: who of ONLINE.people
	if take == "join":
		person = int(angle)
		angle = ""
	assert(ANGLES.has(angle), "no angle " + angle)
	GameSettings.race_length = 0
	GameSettings.rivals = 0
	match take:
		"start":
			GameSettings.race_length = 1
			GameSettings.rivals = 3
			GameSettings.opponents = 1
		"race", "raceprep":
			_use(RACE)
			GameSettings.race_length = 1 if take == "raceprep" else 0     # a playback is practice: no race of its own
			GameSettings.rivals = RACE.rivals if take == "raceprep" else 0
			GameSettings.opponents = RACE.opponents
			GameSettings.level = RACE.level
		"trial", "trialprep":
			_use(TRIAL)
			GameSettings.ghost = true
		"split":
			_use(SPLIT)
			GameSettings.car2 = SPLIT.car2
			GameSettings.race_length = 1
		"lobby", "onlineprep", "join", "online":
			_use(ONLINE)
			GameSettings.race_length = 0 if take == "online" else 1
			GameSettings.player_name = ONLINE.people[person][0]
			GameSettings.car = ONLINE.people[person][1]
		"crash":
			_use(CRASH)
			GameSettings.damage = GameSettings.Damage.FULL
		"menus":
			GameSettings.car = MENU_CAR
		_:
			if LAPS.has(take):
				_use(LAPS[take])
				GameSettings.car = LAPS[take].first
				for c: int in LAPS[take].get("paints", {}):
					GameSettings.paints[c] = LAPS[take].paints[c]
				_colours = LAPS[take].get("colours", {})
	# Ultra on the circuit; High in the studio, whose very soft shadow at Ultra is more than a laptop card can draw
	GameSettings.quality = 2 if take == "garage" or take == "menus" else 3
	if take in ["onlineprep", "join", "trialprep", "raceprep"]:
		GameSettings.quality = 0        # nothing is seen: these run without a window
	GameSettings.save_all()         # the game reads its settings again when it starts (a data folder of its own, see the .sh)
	change_scene_to_file("res://game.tscn")
	while current_scene == null or current_scene.get("menu") == null:
		await process_frame
	_game = current_scene
	if take == "join":
		await _join()
		return
	if take == "onlineprep":
		await _online_prep()
		return
	await _until(_frame, 0.5)
	match take:
		"garage":
			await _garage()
		"menus":
			await _menus()
		"start":
			await _start(angle)
		"race":
			await _playback("race", angle, RACE_SEEK, RACE_LENGTH - RACE_SEEK)
		"raceprep":
			await _race_prep()
		"trial":
			await _trial(angle, false)
		"trialprep":
			await _trial(angle, true)
		"split":
			await _split()
		"lobby":
			await _lobby()
		"online":
			await _playback("online", angle, ONLINE_SEEK, 9.0)
		"crash":
			await _crash(angle)
		_:
			await _swaps(LAPS[take], angle)
	_mark("end")
	Engine.time_scale = 1.0
	quit()


## Takes the circuit, weather and car of one of the settings above.
func _use(d: Dictionary) -> void:
	GameSettings.track = d.track
	GameSettings.look = d.look
	if d.has("car"):
		GameSettings.car = d.car


## Hides the HUD but for the start lights, every frame until `done` holds true.
func _lights_only(done: Array) -> void:
	while not done[0]:
		if _game.hud:
			for n: Node in _game.hud.get_children():
				if n is CanvasItem:
					(n as CanvasItem).visible = n is StartLights
		await process_frame


func _garage() -> void:
	_game.menu.show_garage()
	await _until(_frame, 1.0)
	_game.menu.visible = false
	var cam: MenuCamera = _game.menu_cam      # the studio's own camera and its close-ups
	cam.set_process(false)                    # it picks no shots by itself: this take does
	_game._show_car(1)                        # hiding the menu hid the car on show: a change of car brings it back
	cam.idle = true
	for s: Array in SHOTS:
		if s[0] != _game._car_shown:
			_game._show_car(s[0])
			await _until(_frame, 0.4)          # the new car settles
		cam._measure()
		cam._shot = cam._make(s[1])
		cam._age = 0.0
		cam.set_process(true)                  # its own slow drift and focus
		_mark("shot")
		await _until(_frame, SHOT_TIME)
		cam.set_process(false)


func _menus() -> void:
	var cam: MenuCamera = _game.menu_cam
	await _until(_frame, 0.5)
	var top := cam._make("overhead")       # straight down on the car, closer than the menu's own
	top.from = Vector3(0.0, cam._hi.y + 11.0, 0.25)
	top.to = Vector3(0.0, cam._hi.y + 9.5, -0.25)
	top.look = Vector3(0.0, cam._ground, 0.2)
	top.look_end = Vector3(0.0, cam._ground, -0.2)
	cam._shot = top
	cam._age = 0.0
	cam.shot_seconds = 60.0                # no cut to another shot while it is on
	await _until(_frame, 1.0)
	_mark("main")
	await _until(_frame, 5.0)
	GameSettings.car = 0                   # the car selection starts at the first car, as before
	_game._show_car(0)
	_game.menu.show_garage()
	await _until(_frame, 1.5)
	var from := _frame
	_mark("browse")
	for k in 7:
		await _until(from, BEAT * (k + 1))
		_mark("beat")
		for pressed in [true, false]:
			var ev := InputEventAction.new()
			ev.action = "ui_right"
			ev.pressed = pressed
			Input.parse_input_event(ev)
			await process_frame
	await _until(_frame, 1.0)


func _start(angle: String) -> void:
	var race: Race = _game.race
	race.first_wait = 2.0
	race.light_gap = BEAT
	race.hold_min = BEAT
	race.hold_max = BEAT
	race.light_on.connect(func(n: int) -> void: _mark("light%d" % n))
	var out_at := [-1]
	race.lights_out.connect(func() -> void:
		_mark("out")
		out_at[0] = _frame
		_game.car.driver = RacingDriver.new(_game.car, _game.circuit))
	_game.menu.start_game()
	_use_angle(angle)
	var done := [false]
	_lights_only(done)                    # the lights on the beat, without the rest of the HUD
	while out_at[0] < 0:
		await process_frame
	await _until(out_at[0], 8.0)
	done[0] = true


## From the back of the grid at Suzuka: the lights at the game's own pace, then the first corners in the field. The
## loading of the opponents takes a different time on every run, and so they race a little differently: "raceprep"
## races once without a window and saves the replay, and every angle of "race" shows that same race again.
func _race_prep() -> void:
	var out_at := [-1]
	_game.race.lights_out.connect(func() -> void:
		_mark("out")
		out_at[0] = _frame
		_game.car.driver = RacingDriver.new(_game.car, _game.circuit))
	_game.menu.start_game()
	while out_at[0] < 0:
		await process_frame
	while _frame < out_at[0] + RACE_LENGTH * 50:
		if (_frame - out_at[0]) % 50 == 0:
			print("place %d at %d s, %.0f km/h" % [_game.rivals.place(0) + 1, (_frame - out_at[0]) / 50, _game.car.linear_velocity.length() * 3.6])
		await process_frame
	_save_replay("race")


## Two players on one screen: the computer drives both cars from the grid.
func _split() -> void:
	var out_at := [-1]
	_game.race.lights_out.connect(func() -> void:
		_mark("out")
		out_at[0] = _frame
		_game.car.driver = RacingDriver.new(_game.car, _game.circuit)
		_game.two.car.driver = RacingDriver.new(_game.two.car, _game.circuit))
	GameSettings.players = 2              # here: the main menu sets it back to one when it opens
	_game.menu.start_game()
	while out_at[0] < 0:
		await process_frame
	while _frame < out_at[0] + 22 * 50:
		if (_frame - out_at[0]) % 50 == 0:
			print("split %d s: %.0f and %.0f km/h" % [(_frame - out_at[0]) / 50, _game.car.linear_velocity.length() * 3.6, _game.two.car.linear_velocity.length() * 3.6])
		await process_frame


## A time trial against a ghost. `prep` drives the ghost's lap, more slowly, and saves it in the ghost's own form
## (ghost_car.gd: time, place, turn, steering); the take drives the same stretch at full skill with that ghost
## `ahead` seconds in front.
func _trial(angle: String, prep: bool) -> void:
	_game.menu.start_game()
	await _until(_frame, 1.0)
	var car: Car = _game.car
	_game.circuit.place_car(car, TRIAL.from)
	car.linear_velocity = -car.global_basis.z * TRIAL.speed
	car.gear = _gear_for(car, TRIAL.speed)
	car.driver = RacingDriver.new(car, _game.circuit)
	car.driver.skill = TRIAL.ghost if prep else 1.0
	_game.cam.snap_to_target()
	var ghost: GhostCar = _game.ghost
	ghost.set_physics_process(false)      # it follows a lap clock; this take moves it itself
	var steps := [0]
	var saved := PackedFloat32Array()
	var frames := PackedFloat32Array()
	if not prep:
		frames = FileAccess.open(DATA % "ghost", FileAccess.READ).get_var()
		ghost._frames = frames
		_use_angle(angle)
	var length := WARM + BEAT * TRIAL.beats + 1.5
	var step := func() -> void:
		var t: float = steps[0] / float(Engine.physics_ticks_per_second)
		steps[0] += 1
		if prep:
			if steps[0] % 3 == 1:
				var q := car.global_basis.get_rotation_quaternion()
				var p := car.global_position
				saved.append_array([t, p.x, p.y, p.z, q.x, q.y, q.z, q.w, car.steering])
		else:
			ghost._replay(t + TRIAL.ahead)
			ghost._measure_gap(t)
	physics_frame.connect(step)
	_game.hud.visible = false
	await _until(_frame, WARM)
	_mark("first")
	while steps[0] < length * Engine.physics_ticks_per_second:
		if not prep and _frame % 25 == 0:
			print("ghost gap %.2f s, %.1f m" % [ghost.gap, ghost.global_position.distance_to(car.global_position)])
		await process_frame
	physics_frame.disconnect(step)
	if prep:
		FileAccess.open(DATA % "ghost", FileAccess.WRITE).store_var(saved)


## Hosts on this computer like the game's own host(), without asking the router to open a port: the lobby is
## only for the people joining here.
func _host() -> void:
	var p := ENetMultiplayerPeer.new()
	var err := p.create_server(Net.PORT, Net.MOST - 1)
	assert(err == OK, "the port is in use")
	var net: Net = _game.net
	net.multiplayer.multiplayer_peer = p
	net.people = {1: Net._clean(net._me())}
	net.people_changed.emit()


## The lobby, full: the address lines are left out, they are this computer's.
func _lobby() -> void:
	_host()
	_game.menu.show_lobby()
	_game.menu._online.say("")
	var wait := _frame
	while _game.net.people.size() < ONLINE.people.size() and _frame < wait + 50 * 60:
		_game.menu._online.say("")
		await process_frame
	await _until(_frame, 0.5)
	_mark("lobby")
	await _until(_frame, 4.0)


## One of the people joining: no window, in real time. Joins this computer, and drives its car in the race the host
## calls. Ends when the host leaves.
func _join() -> void:
	var net: Net = _game.net
	net.ended.connect(func(_why: String) -> void: quit())
	_game.race.lights_out.connect(func() -> void: _game.car.driver = RacingDriver.new(_game.car, _game.circuit))
	await create_timer(1.0).timeout
	net.join("127.0.0.1")
	await create_timer(600.0).timeout
	quit()


## Hosts the online race, in real time and without a window: waits for ONLINE.racing people, calls the race, and
## saves the game's own replay of it (every car, from lights out) with what each car is.
func _online_prep() -> void:
	_host()
	var net: Net = _game.net
	while net.people.size() < ONLINE.racing:
		await create_timer(0.5).timeout
	await create_timer(2.0).timeout
	var out := [false]
	_game.race.lights_out.connect(func() -> void:
		out[0] = true
		print("lights out with %d cars" % _game.rivals.field.size())
		_game.car.driver = RacingDriver.new(_game.car, _game.circuit))
	_game.menu.start_game()               # as the host's START: the game calls the race (game.gd _on_start)
	while not out[0]:
		await create_timer(0.1).timeout
	await create_timer(40.0).timeout
	_save_replay("online")
	net.leave()
	await create_timer(1.0).timeout
	quit()


## Saves the game's replay of the race (every car from lights out, replay.gd) with what each car is.
func _save_replay(what: String) -> void:
	var replay: Replay = _game.replay
	var cars := []
	for c: Car in replay.cars:
		cars.append({"spec": c.spec.resource_path, "paint": c.paint_color, "design": c.design, "mine": c == _game.car})
	FileAccess.open(DATA % what, FileAccess.WRITE).store_var({"times": replay._times, "frames": replay._frames, "cars": cars})
	print("saved %.1f s of %d cars" % [replay._times[-1] - replay._times[0], cars.size()])


## A saved race again (see _save_replay): every car is put where it was, every frame. The first mark is `seek`
## seconds after lights out; it runs `length` seconds from there.
func _playback(what: String, angle: String, seek: float, length: float) -> void:
	var data: Dictionary = FileAccess.open(DATA % what, FileAccess.READ).get_var()
	_game.menu.start_game()
	await _until(_frame, 1.0)
	var replay: Replay = _game.replay
	var cars: Array[Car] = []
	for d: Dictionary in data.cars:
		if d.mine:
			cars.append(_game.car)
			continue
		var c := Car.new()
		c.light = true
		c.spec = load(d.spec)
		c.paint_color = d.paint
		c.design = d.design
		_game.add_child(c)
		cars.append(c)
	replay.cars = cars
	replay._times = data.times
	replay._frames = data.frames
	replay.play()
	replay.seek(replay._times[0] + maxf(seek - WARM, 0.0))
	for layer in _game.get_children():
		for n in layer.get_children():
			if n is ReplayBar:
				n.queue_free()            # the keys of a replay along the bottom: this is shown as the race itself
	_game.cam.snap_to_target()
	_use_angle(angle)
	_game.hud.visible = false
	await _until(_frame, minf(WARM, seek))
	_mark("first")
	var at := _frame
	while _frame < at + roundi(length * 50.0):
		if (_frame - at) % 50 == 0:
			var near := INF
			for c in cars:
				if c != _game.car:
					near = minf(near, c.global_position.distance_to(_game.car.global_position))
			print("%s %d s: %.0f km/h, nearest car %.0f m" % [what, (_frame - at) / 50, _game.car.linear_velocity.length() * 3.6, near])
		await process_frame
	replay.stop()


## Drives at speed, then steers into the nearest wall; time slows down just before the hit.
func _crash(angle: String) -> void:
	_game.menu.start_game()
	await _until(_frame, 1.0)
	var car: Car = _game.car
	_game.circuit.place_car(car, CRASH.from)
	car.linear_velocity = -car.global_basis.z * CRASH.speed
	car.gear = _gear_for(car, CRASH.speed)
	car.driver = RacingDriver.new(car, _game.circuit)
	_game.cam.snap_to_target()
	_use_angle(angle)
	_game.hud.visible = false
	var hit_at := [-1]
	car.hit.connect(func(strength: float, _towards: Vector3) -> void:
		print("hit %.1f m/s" % strength)
		if hit_at[0] < 0:
			hit_at[0] = _frame
			_mark("hit"))
	await _until(_frame, 1.0)
	while _game.circuit.nearest_index(car.global_position) < CRASH.turn:
		await process_frame
	var right := car.global_basis.x
	var r: Vector3 = _game.circuit.wall_beside(car.global_position, right, 40.0)
	var l: Vector3 = _game.circuit.wall_beside(car.global_position, -right, 40.0)
	var side := 1.0 if car.global_position.distance_to(r) < car.global_position.distance_to(l) else -1.0
	car.driver = AimDriver.new(car, _game.circuit)
	car.driver.steer = CRASH.steer * side
	_mark("turn")
	await _until(_frame, CRASH.slow_after)
	Engine.time_scale = CRASH.slow
	_mark("slow")
	var from := _frame
	while hit_at[0] < 0 and _frame < from + 200:
		await process_frame
	await _until(_frame, 7.0)


## Full throttle and a fixed steer: into the wall.
class AimDriver extends RacingDriver:
	func drive(_delta: float) -> void:
		throttle = 1.0
		brake = 0.0


func _swaps(lap: Dictionary, angle: String) -> void:
	_game.menu.start_game()
	await _until(_frame, 1.0)
	var car: Car = _game.car
	_game.circuit.place_car(car, lap.from)
	car.linear_velocity = -car.global_basis.z * lap.speed
	car.gear = _gear_for(car, lap.speed)
	car.driver = RacingDriver.new(car, _game.circuit)
	_game.cam.snap_to_target()
	_use_angle(angle)
	_game.hud.visible = false
	await _until(_frame, WARM)
	var from := _frame
	_mark("first")
	if lap.has("to"):
		_change(lap, from)
	for s: Array in lap.swaps:
		await _until(from, BEAT * s[0])
		_swap(s[1])
		_mark("swap")
		_game.hud.visible = false
	await _until(from, BEAT * lap.beats + 1.0)


## The game's changing weather (weather_change.gd) from LAPS look to lap.to, in `beats` instead of minutes: the sky
## closes, the rain comes half way, the road gets wet.
func _change(lap: Dictionary, from: int) -> void:
	var w: WeatherChange = _game.weather
	w.plan(lap.look, 0.0, 0.0)
	w.set_process(false)                  # its own clock waits for a race; this take moves it on itself
	var span: float = BEAT * lap.beats
	while _frame < from + roundi(span * 50.0):
		var k := (_frame - from) / (span * 50.0)
		var sky := clampf(k / CHANGE_SKY, 0.0, 1.0)
		w._blend(sky, clampf((k - CHANGE_SKY * 0.5) / CHANGE_SKY, 0.0, 1.0), clampf((k - CHANGE_SKY * 0.6) / 0.4, 0.0, 1.0))
		w._touched = true
		_game.atmosphere.look = w._mix
		_game.atmosphere.apply()
		w.changed.emit()
		await process_frame


## Turns the car into another one where it is, at the speed it has. The camera is left as it was, so it is a cut
## in the car and nothing else.
func _swap(index: int) -> void:
	var car: Car = _game.car
	var at := car.global_transform
	var v := car.linear_velocity
	var spin := car.angular_velocity
	GameSettings.car = index
	car.set_spec(load(GameSettings.CARS[index]))
	car.set_paint(GameSettings.colours(car.base_spec)[GameSettings.paints[index]][1], GameSettings.design(car.base_spec, GameSettings.paints[index]))
	if _colours.has(index):
		car.set_paint(_colours[index], "")
	at.origin += at.basis.y * LIFT         # a little higher: a lower body would start inside the road and be thrown off it
	at.origin += v / Engine.physics_ticks_per_second     # the rebuilt car misses one physics step: it makes up for it here
	# Through the physics server, not global_transform: that counts as a jump, and the car's smoothing between
	# physics steps would start again and hitch the picture for two frames
	PhysicsServer3D.body_set_state(car.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, at)
	car.linear_velocity = v
	car.angular_velocity = spin
	car.was_moved()                     # moved on purpose: no hit to feel
	var speed := v.dot(-at.basis.z)
	car.gear = _gear_for(car, speed)
	car.rpm = speed / car.wheel_radius * car._total_ratio(car.gear) * 60.0 / TAU
	car.throttle_in = 1.0
	car.driver = RacingDriver.new(car, _game.circuit)


## The lowest gear that keeps the engine under its shift point.
func _gear_for(car: Car, speed: float) -> int:
	for g in range(1, car.gear_ratios.size() + 1):
		if speed / car.wheel_radius * car._total_ratio(g) * 60.0 / TAU < car.upshift_rpm * 0.97:
			return g
	return car.gear_ratios.size()
