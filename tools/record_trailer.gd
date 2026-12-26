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
}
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
}

var _frame := 0
var _game: Node
var _rig: Camera3D                   # the camera on the car, for those angles
var _rig_at: Array                   # [from, looks at, field of view]


func _initialize() -> void:
	GameSettings.track = TRACK
	GameSettings.look = LOOK
	GameSettings.msaa = 2
	GameSettings.ghost = false
	GameSettings.camera = 0
	GameSettings.car = 0
	GameSettings.damage = GameSettings.Damage.OFF     # a swap would look like a crash to it: the new car "jumps" to full speed
	_run.call_deferred()


func _process(_delta: float) -> bool:
	_frame += 1
	if _rig and _game and _game.car:
		var tr: Transform3D = _game.car.get_global_transform_interpolated()
		_rig.global_position = tr * (_rig_at[0] as Vector3)
		_rig.look_at(tr * (_rig_at[1] as Vector3), tr.basis.y)
	return false


## Points the race at one of ANGLES.
func _use_angle(angle: String) -> void:
	var a: Array = ANGLES[angle]
	if a.size() == 1:
		_game.cam.set_mode(a[0])
		return
	_rig_at = a
	_rig = Camera3D.new()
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
	assert(ANGLES.has(angle), "no angle " + angle)
	if take == "start":
		GameSettings.race_length = 1
		GameSettings.rivals = 2
	elif LAPS.has(take):
		GameSettings.track = LAPS[take].track
		GameSettings.look = LAPS[take].look
		GameSettings.car = LAPS[take].first
		GameSettings.race_length = 0
		GameSettings.rivals = 0
	else:
		GameSettings.race_length = 0
		GameSettings.rivals = 0
	# Ultra on the circuit; High in the studio, whose very soft shadow at Ultra is more than a laptop card can draw
	GameSettings.quality = 3 if take == "start" or LAPS.has(take) else 2   # (take without its angle)
	if take == "menus":
		GameSettings.car = MENU_CAR
	GameSettings.save_all()         # the game reads its settings again when it starts (a data folder of its own, see the .sh)
	change_scene_to_file("res://game.tscn")
	while current_scene == null or current_scene.get("menu") == null:
		await process_frame
	_game = current_scene
	await _until(_frame, 0.5)
	match take:
		"garage":
			await _garage()
		"menus":
			await _menus()
		"start":
			await _start(angle)
		_:
			await _swaps(LAPS[take], angle)
	_mark("end")
	quit()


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
	while out_at[0] < 0:
		await process_frame
	await _until(out_at[0], 8.0)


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
	for s: Array in lap.swaps:
		await _until(from, BEAT * s[0])
		_swap(s[1])
		_mark("swap")
		_game.hud.visible = false
	await _until(from, BEAT * lap.beats + 1.0)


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
