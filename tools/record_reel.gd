extends SceneTree
## Records upright takes (1080x1920) for the Instagram reels with Godot's movie maker. Run through
## tools/record_reel.sh, which makes the game draw at that size:
##   bash tools/record_reel.sh <name> <folder> kind=<kind> key=value ...
## Kinds:
##   (any)   msaa=0..3: smoothing of edges (2 if left out). colour=r,g,b: a colour of our own for your car (colour2 and paint2: the second car in split screen)
##   prep    races once without a window and saves the race under <name> (the game's own replay of every car).
##           track, look, car, paint, laps, rivals (index into RIVAL_CHOICES: 0 none, 1 three, 2 six, 3 nine),
##           field (0 same car, 1 my class, 2 all cars), level (0 easy to 2 hard), seconds (most to keep).
##           A line a second tells your place, speed and the nearest car, to find where the action is.
##   shots   plays a saved race (race=<name>) from a list of shots, one after another in one take:
##           rain_at, rain_span: the weather turns to rain that many seconds after lights out (see _rain)
##           shots=t/len/camera/car/slow,...  t: seconds after lights out; len: seconds; camera: one of CAMERAS;
##           car: which car of the race to film, by its place in the replay (-1 or left out = yours); slow: the
##           speed of time (1 or left out = normal, 0.4 = slow motion). The script prints "MARK shot <n> <frame>".
##   split   two players on one screen, one half above the other, both driven by the computer, from the grid:
##           track, look, car, car2, seconds, camera (the game's camera for both, default 2 = far)
##   garage  the studio: shots=car/closeup/seconds,...  closeup: one of the studio camera's own (menu_camera.gd);
##           seconds: how long, or `each` (2.4) when left out
## Every take looks at the cars through cameras that keep the width of the picture: an upright picture then shows
## more of the sky and the road, not less of the car.

const DATA := "res://.godot/reel_%s.dat"    ## saved races; .godot is not in git
const WARM := 1.0                           ## seconds before the first mark
## The game's own cameras: [ChaseCamera mode, field of view at rest, at full speed, height looked at]. The lens is
## narrower than in the game and the camera looks above the car, so the car sits low in the tall picture
const GAME_CAMERAS := {
	"chase": [ChaseCamera.Mode.CHASE, 50.0, 60.0, 1.75],
	"close": [ChaseCamera.Mode.CLOSE, 54.0, 64.0, 1.5],
	"far": [ChaseCamera.Mode.FAR, 46.0, 56.0, 2.2],
	"bonnet": [ChaseCamera.Mode.BONNET],
	"cockpit": [ChaseCamera.Mode.COCKPIT],
	"tv": [ChaseCamera.Mode.CINEMATIC],
}
## Cameras of our own: [from, looks at, field of view (across), tilt in degrees, how it follows]. In metres in the
## car's space (x to the right, y up, -z ahead). Follows: "body" = held on the car like a rig, "road" = turns with
## the car's heading but not its lean, smoothly, like a camera car or a helicopter, "orbit" = goes round the car.
const RIGS := {
	"front": [Vector3(0.0, 0.9, -8.0), Vector3(0.0, 0.7, 0.0), 52.0, 0.0, "road"],
	"low": [Vector3(2.3, 0.45, -3.8), Vector3(0.0, 0.5, 0.0), 62.0, 4.0, "body"],
	"wheel": [Vector3(-1.7, 0.32, -2.6), Vector3(-0.85, 0.42, 0.9), 66.0, -3.0, "body"],
	"rearlow": [Vector3(-1.9, 0.42, 4.6), Vector3(0.0, 0.55, 0.0), 60.0, -4.0, "body"],
	"side": [Vector3(6.0, 1.1, -0.5), Vector3(0.0, 0.7, 0.0), 50.0, 0.0, "road"],
	"heli": [Vector3(12.0, 16.0, 18.0), Vector3(0.0, 0.0, -6.0), 40.0, 0.0, "road"],
	"drone": [Vector3(0.0, 5.0, -15.0), Vector3(0.0, 0.6, 0.0), 50.0, 0.0, "road"],
	"top": [Vector3(0.0, 24.0, 2.0), Vector3(0.0, 0.0, -1.5), 34.0, 0.0, "road"],
	"orbit": [Vector3(0.0, 1.1, 6.5), Vector3(0.0, 0.6, 0.0), 54.0, 0.0, "orbit"],
}
const ORBIT_TURN := 28.0                    ## degrees a second the orbit goes round
## The studio's turning shot of the whole car keeps the width, through a longer lens, so the car fills it from side
## to side; the others keep the height, so a detail (or the car seen from above, nose to tail) fills the picture
const STUDIO_WIDE := ["studio"]
const STUDIO_ZOOM := 0.6

var _frame := 0
var _game: Node
var _args := {}
var _rig: Camera3D                   # our own camera, for the RIGS
var _rig_at: Array = []
var _rig_car: Car
var _rig_age := 0.0
var _heading := Vector3.FORWARD      # the filmed car's heading, smoothed, for the "road" and "orbit" rigs


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.contains("="):
			_args[a.get_slice("=", 0)] = a.substr(a.find("=") + 1)
	GameSettings.track = int(_args.get("track", 2))
	GameSettings.look = int(_args.get("look", 1))
	GameSettings.car = int(_args.get("car", 21))
	if _args.has("paint"):
		GameSettings.paints[GameSettings.car] = int(_args.paint)
	if _args.has("paint2"):
		GameSettings.paints[int(_args.get("car2", 22))] = int(_args.paint2)
	GameSettings.resolution = 100                    # never Auto: a take is not watched live
	GameSettings.msaa = int(_args.get("msaa", 2))    # 0 to lighten a take that hangs the graphics card
	GameSettings.ghost = false
	GameSettings.camera = 0
	GameSettings.damage = GameSettings.Damage.OFF
	GameSettings.qualifying = false
	GameSettings.changing_weather = false
	GameSettings.race_length = 0
	GameSettings.rivals = 0
	seed(int(_args.get("seed", 7)))
	_run.call_deferred()


func _process(delta: float) -> bool:
	_frame += 1
	if _rig and is_instance_valid(_rig_car):
		_place_rig(delta)
	return false


func _run() -> void:
	var kind: String = _args.get("kind", "shots")
	match kind:
		"scan":
			GameSettings.quality = 0
		"prep":
			GameSettings.race_length = int(_args.get("laps", 1))
			GameSettings.rivals = int(_args.get("rivals", 2))
			GameSettings.opponents = int(_args.get("field", 1))
			GameSettings.level = int(_args.get("level", 1))
			GameSettings.quality = 0        # nothing is seen: it runs without a window
		"split":
			GameSettings.car2 = int(_args.get("car2", 22))
			GameSettings.race_length = 1
			GameSettings.split_layout = 0   # one half above the other
			GameSettings.camera = int(_args.get("camera", 2))     # far: above the other car when they run side by side
			GameSettings.camera2 = GameSettings.camera
			GameSettings.quality = 3
		"garage":
			GameSettings.quality = 2        # the studio's soft shadow at Ultra is more than a laptop card can draw
		_:
			GameSettings.quality = 3
	GameSettings.save_all()             # the game reads its settings again when it starts (a data folder of its own)
	change_scene_to_file("res://game.tscn")
	while current_scene == null or current_scene.get("menu") == null:
		await process_frame
	_game = current_scene
	await _until(_frame, 0.5)
	match kind:
		"prep":
			await _prep()
		"scan":
			await _scan()
		"split":
			await _split()
		"garage":
			await _garage()
		_:
			await _shots()
	_mark("end")
	Engine.time_scale = 1.0
	quit()


func _mark(what: String) -> void:
	print("MARK %s %d" % [what, _frame])


## Waits until `seconds` of picture after the frame `from`.
func _until(from: int, seconds: float) -> void:
	while _frame < from + roundi(seconds * 50.0):
		await process_frame


## The race, once, without a window; then it is saved with what each car is.
func _prep() -> void:
	var out_at := [-1]
	var done := [false]
	_game.race.lights_out.connect(func() -> void:
		out_at[0] = _frame
		_game.car.driver = RacingDriver.new(_game.car, _game.circuit))
	_game.race.finished.connect(func(_t: Array[float], _total: float) -> void: done[0] = true)
	_game.menu.start_game()
	_colour(_game.car, "colour")
	while out_at[0] < 0:
		await process_frame
	# Times by the replay's own clock: without a window the game may run slower than the clock on the wall
	var longest := float(_args.get("seconds", 200))
	var replay_clock: Replay = _game.replay
	var place := -1
	var said := -1
	while not done[0] and replay_clock._rec_clock < longest:
		var t: float = replay_clock._rec_clock
		var p: int = _game.rivals.place(0) + 1 if _game.rivals and _game.rivals.active() else 1
		if p != place:
			if place > 0:
				print("PLACE %d to %d at %.1f s" % [place, p, t])
			place = p
		if int(t) != said:
			said = int(t)
			var near := INF
			var who := -1
			var replay: Replay = _game.replay
			for i in replay.cars.size():
				var c: Car = replay.cars[i]
				if c != _game.car:
					var d := c.global_position.distance_to(_game.car.global_position)
					if d < near:
						near = d
						who = i
			print("%d s: place %d, %.0f km/h, line point %d, nearest car %d at %.0f m" % [said, p, _game.car.linear_velocity.length() * 3.6, _game.circuit.nearest_index(_game.car.global_position), who, near])
		await process_frame
	var replay: Replay = _game.replay
	if replay.recording:
		replay.stop_recording()
	var cars := []
	for c: Car in replay.cars:
		cars.append({"spec": c.spec.resource_path, "paint": c.paint_color, "design": c.design, "mine": c == _game.car})
	FileAccess.open(DATA % _args.get("name", "race"), FileAccess.WRITE).store_var({"times": replay._times, "frames": replay._frames, "cars": cars})
	print("saved %.1f s of %d cars" % [replay._times[-1] - replay._times[0], cars.size()])


## What happens in a saved race, a line a second: your place, speed and the nearest car; and every change of
## place. Reads the saved race only, nothing is driven (kind=scan race=<name>).
func _scan() -> void:
	var data: Dictionary = FileAccess.open(DATA % _args.get("race", "race"), FileAccess.READ).get_var()
	var times: PackedFloat32Array = data.times
	var frames: Array = data.frames
	var circuit: Circuit = _game.circuit
	var n := circuit.line_points().size()
	var mine := 0
	for i in data.cars.size():
		if data.cars[i].mine:
			mine = i
	var laps := []                       # per car: laps done and the line point before, to count laps
	for i in data.cars.size():
		laps.append([0, -1])
	var place := -1
	var pending := -1
	var pending_at := 0.0
	var said := -1
	for f in frames.size():
		var t := times[f] - times[0]
		var progress := []
		for i in data.cars.size():
			var st: PackedFloat32Array = frames[f][i]
			if st.is_empty():
				progress.append(-1.0)
				continue
			var at := circuit.nearest_index(Vector3(st[1], st[2], st[3]))
			if laps[i][1] > n * 0.8 and at < n * 0.2:
				laps[i][0] += 1
			laps[i][1] = at
			progress.append(laps[i][0] * n + at)
		var p := 1
		for i in progress.size():
			if i != mine and progress[i] > progress[mine]:
				p += 1
		# A change of place counts when it holds for half a second: side by side, it flickers
		if p != place and (pending != p):
			pending = p
			pending_at = t
		elif p == place:
			pending = -1
		if pending > 0 and t - pending_at >= 0.5:
			if place > 0:
				print("PLACE %d to %d at %.1f s" % [place, pending, pending_at])
			place = pending
			pending = -1
		if int(t) != said:
			said = int(t)
			var me: PackedFloat32Array = frames[f][mine]
			var pos := Vector3(me[1], me[2], me[3])
			var near := INF
			var who := -1
			for i in data.cars.size():
				var st: PackedFloat32Array = frames[f][i]
				if i != mine and not st.is_empty():
					var d := pos.distance_to(Vector3(st[1], st[2], st[3]))
					if d < near:
						near = d
						who = i
			print("%d s: place %d, %.0f km/h, line point %d of %d, nearest car %d at %.0f m" % [said, p, Vector3(me[8], me[9], me[10]).length() * 3.6, laps[mine][1], n, who, near])


## A saved race, shot by shot (see the top of this file).
func _shots() -> void:
	var data: Dictionary = FileAccess.open(DATA % _args.get("race", "race"), FileAccess.READ).get_var()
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
	_colour(_game.car, "colour")
	replay.cars = cars
	replay._times = data.times
	replay._frames = data.frames
	replay.play()
	for layer in _game.get_children():
		for n in layer.get_children():
			if n is ReplayBar:
				n.queue_free()                # the keys of a replay along the bottom: this is shown as the race itself
	_game.cam.keep_aspect = Camera3D.KEEP_WIDTH
	if _args.has("rain_at"):
		_rain(replay)
	var list: Array = []
	for s: String in String(_args.get("shots", "0/5/chase")).split(","):
		list.append(s.split("/"))
	for i in list.size():
		var s: Array = list[i]
		var c: Car = _game.car
		if s.size() > 3 and int(s[3]) >= 0:
			c = cars[int(s[3])]
		Engine.time_scale = float(s[4]) if s.size() > 4 else 1.0
		replay.seek(replay._times[0] + float(s[0]))
		_use_camera(s[2], c)
		_game.hud.visible = false
		if i == 0:
			await _until(_frame, WARM)     # the first picture settles: the take starts at the first mark
		_mark("shot %d %s" % [i, s[2]])
		await _until(_frame, float(s[1]))
	replay.stop()


## A colour of our own for a car, for a shade it does not offer: <key>=r,g,b (0 to 1).
func _colour(car: Car, key: String) -> void:
	if _args.has(key):
		var c: PackedStringArray = String(_args[key]).split(",")
		car.set_paint(Color(float(c[0]), float(c[1]), float(c[2])), "")


## The weather turns in a played race (the replay keeps the cars, not the sky): from rain_at seconds after lights out,
## over rain_span seconds, the look turns into its rainy one (weather_change.gd); the sky closes first, then the rain
## comes and the road gets wet. Follows the race's clock, so slow motion and jumps back and forth show the right sky.
func _rain(replay: Replay) -> void:
	var w: WeatherChange = _game.weather
	w.plan(GameSettings.look, 0.0, 0.0)
	w.set_process(false)                  # its own clock waits for a race; this take moves it on itself
	var at := float(_args.rain_at)
	var span := float(_args.get("rain_span", 16))
	while replay.playing:
		var k := clampf((replay.clock - replay._times[0] - at) / span, 0.0, 1.0)
		var sky := clampf(k / 0.55, 0.0, 1.0)
		w._blend(sky, clampf((k - 0.275) / 0.55, 0.0, 1.0), clampf((k - 0.33) / 0.4, 0.0, 1.0))
		w._touched = true
		_game.atmosphere.look = w._mix
		_game.atmosphere.apply()
		w.changed.emit()
		await process_frame


## Films `car` through one of GAME_CAMERAS or RIGS.
func _use_camera(name: String, car: Car) -> void:
	var cam: ChaseCamera = _game.cam
	if GAME_CAMERAS.has(name):
		if _rig:
			_rig.queue_free()
			_rig = null
		var g: Array = GAME_CAMERAS[name]
		if g.size() > 1:
			cam.fov_min = g[1]
			cam.fov_max = g[2]
			cam.look_height = g[3]
		cam.target = car
		cam.set_mode(g[0])
		cam.make_current()
		cam.snap_to_target()
		return
	assert(RIGS.has(name), "no camera " + name)
	if _rig == null:
		_rig = Camera3D.new()
		_rig.far = 4000.0
		_rig.near = 0.05
		_rig.keep_aspect = Camera3D.KEEP_WIDTH
		# Moved every frame by _process: the engine must not also glide it between physics steps, or it judders
		_rig.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_game.add_child(_rig)
	_rig_at = RIGS[name]
	_rig_car = car
	_rig_age = 0.0
	_rig.fov = _rig_at[2]
	_heading = _flat(car)
	_rig.make_current()
	_place_rig(0.0)


func _place_rig(delta: float) -> void:
	var tr: Transform3D = _rig_car.get_global_transform_interpolated()
	var k := maxf(1.0, _rig_car.wheelbase / 2.75)     # lorries and the bus: the camera moves out with their size
	var from: Vector3 = _rig_at[0] * k
	var look: Vector3 = _rig_at[1] * k
	var how: String = _rig_at[4]
	_rig_age += delta / maxf(Engine.time_scale, 0.01)
	if how != "body":
		# A heading of its own, turning after the car's: a camera car or a helicopter does not twitch with it
		_heading = _heading.slerp(_flat(_rig_car), 1.0 - exp(-3.0 * delta)).normalized() if delta > 0.0 else _flat(_rig_car)
		var basis := Basis.looking_at(_heading, Vector3.UP)
		if how == "orbit":
			basis = basis * Basis(Vector3.UP, deg_to_rad(ORBIT_TURN * _rig_age))
		tr = Transform3D(basis, tr.origin)
	_rig.global_position = tr * from
	_rig.look_at(tr * look, Vector3.UP if how != "body" else tr.basis.y)
	# A replay's cars go through each other and through cameras: say when one is in the way, to choose another
	if _frame % 10 == 0:
		for c: Car in _game.replay.cars:
			if c != _rig_car and is_instance_valid(c):
				var gap := c.global_position.distance_to(_rig.global_position)
				var between := c.global_position.distance_to(_rig.global_position.lerp(tr.origin, 0.5))
				if gap < 2.5 * k or between < 1.6 * k:
					print("IN THE WAY frame %d: a car %.1f m from the camera" % [_frame, gap])
					break
	if _rig_at[3] != 0.0:
		_rig.rotate_object_local(Vector3.BACK, deg_to_rad(_rig_at[3]))


func _flat(c: Car) -> Vector3:
	var f := -c.global_basis.z
	f.y = 0.0
	return f.normalized() if f.length() > 0.01 else _heading


## Two players, one half above the other, both driven by the computer from the grid.
func _split() -> void:
	var out_at := [-1]
	_game.race.lights_out.connect(func() -> void:
		out_at[0] = _frame
		_mark("out")
		_game.car.driver = RacingDriver.new(_game.car, _game.circuit)
		_game.two.car.driver = RacingDriver.new(_game.two.car, _game.circuit))
	GameSettings.players = 2              # here: the main menu sets it back to one when it opens
	_game.menu.start_game()
	await _until(_frame, 0.5)
	_colour(_game.car, "colour")
	_colour(_game.two.car, "colour2")
	# The halves are sized from the window, which is smaller than the picture recorded: they get the full width
	var views: Array = _game.split.views
	for v: SubViewport in views:
		v.size = Vector2i(1080, 954)
	var seconds := float(_args.get("seconds", 24))
	var started := _frame
	_mark("first")
	while out_at[0] < 0 or _frame < out_at[0] + seconds * 50.0:
		if _frame > started + 50 * 60:
			break
		await process_frame


## Close-ups in the studio, a car at a time.
func _garage() -> void:
	_game.menu.show_garage()
	await _until(_frame, 1.0)
	_game.menu.visible = false
	var cam: MenuCamera = _game.menu_cam
	cam.set_process(false)                    # it picks no shots by itself: this take does
	_game._show_car(int(_args.get("car", 21)))
	cam.idle = true
	var length := float(_args.get("each", 2.4))
	for s: String in String(_args.get("shots", "21/light")).split(","):
		var car := int(s.get_slice("/", 0))
		var close := s.get_slice("/", 1)
		if car != _game._car_shown:
			_game._show_car(car)
			await _until(_frame, 0.4)          # the new car settles
		cam.keep_aspect = Camera3D.KEEP_WIDTH if close in STUDIO_WIDE else Camera3D.KEEP_HEIGHT
		cam._measure()
		cam._shot = cam._make(close)
		if close in STUDIO_WIDE:
			cam._shot.fov *= STUDIO_ZOOM
		cam._age = 0.0
		cam.set_process(true)                  # its own slow drift and focus
		_mark("shot %s" % close)
		await _until(_frame, float(s.get_slice("/", 2)) if s.get_slice_count("/") > 2 else length)
		cam.set_process(false)
