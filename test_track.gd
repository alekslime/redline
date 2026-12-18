extends Node3D
## Attach to a plain Node3D root and press F6. Builds a flat test area,
## spawns the car, adds a chase camera and the HUD.

@export var use_circuit := true         ## drive on the chosen circuit (GameSettings.track); off (or model missing) = flat test area

var car: Car
var cam: ChaseCamera
var squeal: TireSqueal
var circuit: Circuit
var clock: LapClock             ## your lap times; only on the circuit
var menu: MenuSystem
var top_bar: TopBar
var gauge: Speedometer
var atmosphere: Atmosphere
var rain: Rain
var smoke: TireSmoke
var dust: GroundDust
var floodlights: TrackLights
var marks: SkidMarks
var menu_cam: MenuCamera
var hud: CanvasLayer
var notice: Notice
var photo: PhotoMode
var ghost: GhostCar             ## only on the circuit
var race: Race                  ## only on the circuit
var start_lights: StartLights
var _lap_panel: LapPanel
var rivals: Rivals
var crashes: Crashes
var _map: Minimap
var _car_shown := 0         # index into GameSettings.CARS; the garage can show one that is not chosen yet


func _ready() -> void:
	GameSettings.load_all()
	GameSettings.setup_inputs()
	Input.joy_connection_changed.connect(func(_d: int, _c: bool) -> void: GameSettings.setup_inputs())     # who has which gamepad
	GameSettings.apply_audio()
	GameSettings.apply_video(get_tree())
	var m := MenuSystem.new()
	add_child(m)
	m.show_cover()
	await get_tree().process_frame     # so the cover is on screen during the slow part
	await get_tree().process_frame
	_build_world()
	var track: TrackSpec = load(GameSettings.TRACKS[GameSettings.track])
	var on_circuit := use_circuit and ResourceLoader.exists(track.model_path)
	if on_circuit:
		circuit = Circuit.new()
		circuit.spec = track
		add_child(circuit)
		await circuit.ground_ready()
	else:
		_build_flat_ground()

	car = Car.new()
	_car_shown = GameSettings.car
	car.spec = load(GameSettings.CARS[_car_shown])
	car.position = Vector3(0.0, 1.0, 0.0)
	var paint := GameSettings.paints[_car_shown]
	car.paint_color = GameSettings.colours(car.spec)[paint][1]
	car.design = GameSettings.design(car.spec, paint)
	add_child(car)
	if on_circuit:
		clock = circuit.add_clock(car)
		clock.spawn()

	var engine_sound := EngineSound.new()
	engine_sound.car = car
	add_child(engine_sound)

	var flames := ExhaustFlames.new()
	flames.car = car
	flames.engine = engine_sound
	add_child(flames)

	squeal = TireSqueal.new()
	squeal.car = car
	add_child(squeal)

	smoke = TireSmoke.new()
	smoke.car = car
	add_child(smoke)
	dust = GroundDust.new()
	dust.car = car
	add_child(dust)

	marks = SkidMarks.new()
	marks.car = car
	add_child(marks)

	rain = Rain.new()
	rain.car = car
	add_child(rain)

	if circuit:
		floodlights = TrackLights.new()
		floodlights.circuit = circuit
		add_child(floodlights)

	cam = ChaseCamera.new()
	cam.target = car
	cam.circuit = circuit
	add_child(cam)
	cam.set_mode(GameSettings.camera)
	cam.view_changed.connect(_on_camera)
	cam.make_current()
	cam.snap_to_target()

	photo = PhotoMode.new()
	add_child(photo)
	menu_cam = MenuCamera.new()
	menu_cam.target = car
	add_child(menu_cam)

	hud = CanvasLayer.new()
	hud.visible = false
	top_bar = TopBar.new()
	top_bar.car = car
	top_bar.squeal = squeal
	hud.add_child(top_bar)

	if circuit:
		var laps := LapPanel.new()
		laps.clock = clock
		hud.add_child(laps)
		_lap_panel = laps
		var map := Minimap.new()
		map.circuit = circuit
		map.car = car
		hud.add_child(map)
		_map = map

	var aids := DriverAids.new()
	aids.car = car
	hud.add_child(aids)

	gauge = Speedometer.new()
	gauge.car = car
	hud.add_child(gauge)
	notice = Notice.new()
	hud.add_child(notice)
	if circuit:
		ghost = GhostCar.new()
		ghost.car = car
		ghost.clock = clock
		add_child(ghost)
		_lap_panel.ghost = ghost
		race = Race.new()
		race.car = car
		race.clock = clock
		add_child(race)
		race.announced.connect(notice.say)
		crashes = Crashes.new()
		add_child(crashes)
		crashes.watch(car)
		rivals = Rivals.new()
		rivals.car = car
		rivals.circuit = circuit
		rivals.race = race
		add_child(rivals)
		rivals.joined.connect(crashes.watch)
		_map.rivals = rivals
		m.rivals = rivals
		var standings := StandingsPanel.new()
		standings.rivals = rivals
		hud.add_child(standings)
		start_lights = StartLights.new()
		start_lights.race = race
		hud.add_child(start_lights)
	add_child(hud)

	_apply_look()

	# Saved settings, then the menu (it pauses the game until a race starts)
	car.tc_on = GameSettings.tc
	car.abs_on = GameSettings.abs_aid
	car.esp_on = GameSettings.esp
	car.manual = GameSettings.manual
	gauge.use_mph = GameSettings.use_mph
	top_bar.use_mph = GameSettings.use_mph

	m.car = car
	m.subtitle = track.label.to_upper() if on_circuit else "TEST TRACK"
	await _settle()
	menu = m
	menu.view_changed.connect(_on_view)
	menu.look_previewed.connect(_show_look)
	menu.paint_previewed.connect(_show_paint)
	menu.car_previewed.connect(_show_car)
	menu.option_changed.connect(_on_option)
	menu.restart_requested.connect(_restart)
	menu.start_requested.connect(_on_start)
	if race:
		race.finished.connect(menu.show_results)
	menu.main_menu_requested.connect(_back_to_main)
	menu.track_chosen.connect(_change_track)
	if GameSettings.reopen == "conditions":
		menu.show_conditions()
	else:
		menu.show_main()
	GameSettings.reopen = ""
	menu.fade_cover()


## Another circuit: the whole world is built again, behind the black screen, and the race screen comes back.
func _change_track() -> void:
	menu.show_cover("Loading %s" % (load(GameSettings.TRACKS[GameSettings.track]) as TrackSpec).label)
	await get_tree().process_frame
	await get_tree().process_frame
	GameSettings.reopen = "conditions"
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_option(key: String, value) -> void:
	match key:
		"tc": car.tc_on = value
		"abs": car.abs_on = value
		"esp": car.esp_on = value
		"manual": car.manual = value
		"mph":
			gauge.use_mph = value
			top_bar.use_mph = value
		"look":
			_show_look(value)
		"blur": atmosphere.set_motion_blur(value)
		"quality": atmosphere.set_quality(value)
		"resolution": atmosphere.set_resolution(GameSettings.resolution)


## A lap time only means something against the same car in the same weather.
func _use_record() -> void:
	if ghost:
		ghost.use_record(LapRecords.key(circuit.spec, GameSettings.CARS[_car_shown], atmosphere.look.wetness > 0.5))


func _show_look(index: int) -> void:
	atmosphere.set_look(index)
	_apply_look()


func _show_car(index: int) -> void:
	if index != _car_shown:
		_car_shown = index
		car.set_spec(load(GameSettings.CARS[index]))
		car.reset_physics_interpolation()
		cam.snap_to_target()
		_use_record()
	_show_paint(GameSettings.paints[index])


func _show_paint(index: int) -> void:
	car.set_paint(GameSettings.colours(car.spec)[index][1], GameSettings.design(car.spec, index))


func _on_camera(label: String) -> void:
	notice.say(label)
	GameSettings.camera = cam.mode
	GameSettings.save_all()


## Which camera films the car, and whether the HUD is there. The pause menu keeps the race in view.
func _on_view(view: MenuSystem.View) -> void:
	hud.visible = view == MenuSystem.View.NONE
	if photo.is_open() and view != MenuSystem.View.PHOTO:
		photo.close()
	match view:
		MenuSystem.View.PHOTO:
			photo.car = car
			photo.circuit = circuit
			photo.open()
		MenuSystem.View.NONE, MenuSystem.View.PAUSE:
			cam.make_current()
		MenuSystem.View.MAIN:
			menu_cam.show_shot("main", not menu_cam.current)
		MenuSystem.View.CONDITIONS:
			menu_cam.show_shot("conditions")
		MenuSystem.View.RESULTS:
			menu_cam.show_shot("results", true)
		MenuSystem.View.GARAGE:
			menu_cam.show_shot("garage")
			car.set_cabin_detail(true)


## The parts of a look that live outside the sky: rain, wet ground and lamps.
func _apply_look() -> void:
	var l := atmosphere.look
	rain.set_amount(l.rain)
	smoke.wet = l.wetness > 0.5
	dust.wet = l.wetness > 0.5
	car.wetness = l.wetness
	_use_record()
	if ghost:
		ghost.set_brightness(l.ghost_light)
	car.set_headlights(l.headlights)
	if rivals:
		rivals.set_weather(l.wetness, l.headlights)
	if circuit:
		circuit.set_wetness(l.wetness)
		circuit.set_window_glow(l.window_glow)
		floodlights.set_energy(l.floodlights)


func _process(_delta: float) -> void:
	if car:
		atmosphere.follow_car(car, rivals.nearest() if rivals and rivals.active() else ghost)


## Puts the car back on the grid and the clock at zero, without loading everything again.
func _to_grid() -> void:
	marks.clear()
	if circuit:
		clock.restart()
	else:
		car.reset_state()
		car.linear_velocity = Vector3.ZERO
		car.angular_velocity = Vector3.ZERO
		car.global_transform = Transform3D(Basis.IDENTITY, Vector3.UP)
		car.reset_physics_interpolation()
	cam.snap_to_target()


## The car stands on the grid and the menu is gone.
func _begin() -> void:
	if race:
		race.start(GameSettings.LAP_CHOICES[GameSettings.race_length])
		start_lights.reset()


## With opponents the grid has to be filled first, behind the black screen.
func _on_start() -> void:
	if rivals and GameSettings.rival_count() > 0:
		_restart()
	else:
		_begin()


func _restart() -> void:
	menu.start_game()     # closes the screen and lets time run, so the car can land on its springs
	menu.show_cover("Getting the cars ready" if GameSettings.rival_count() > 0 and GameSettings.opponents > 0 else "")
	if race:
		race.stop()
	car.held = true
	if rivals:
		rivals.leave()
		ghost.silent = GameSettings.rival_count() > 0
		if ghost.silent:
			await rivals.line_up(GameSettings.rival_count(), GameSettings.level)
	_to_grid()
	await _settle()
	if rivals and rivals.active():
		rivals.ready_to_start()
	car.held = false
	_begin()
	menu.fade_cover()


func _back_to_main() -> void:
	menu.start_game()     # closes the pause screen and lets time run
	menu.show_cover()
	if race:
		race.stop()
	if rivals:
		rivals.leave()
		ghost.silent = false
	_to_grid()
	await _settle()
	menu.show_main()
	menu.fade_cover()


## The car starts a little above the road. Lets it land on its springs before the menu stops time.
func _settle() -> void:
	for i in 50:
		await get_tree().physics_frame
	cam.snap_to_target()


func _build_world() -> void:
	atmosphere = Atmosphere.new()
	add_child(atmosphere)


func _build_flat_ground() -> void:
	# Big flat ground
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2000.0, 1.0, 2000.0)
	shape.shape = box
	shape.position = Vector3(0.0, -0.5, 0.0)
	ground.add_child(shape)
	var plane := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2000.0, 2000.0)
	plane.mesh = pm
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.22, 0.22, 0.24)
	plane.material_override = gmat
	ground.add_child(plane)
	add_child(ground)

	# Pylons along a straight so you can feel speed
	var pylon_mat := StandardMaterial3D.new()
	pylon_mat.albedo_color = Color(0.95, 0.4, 0.1)
	for i in 80:
		for side in [-8.0, 8.0]:
			var p := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.5, 1.2, 0.5)
			p.mesh = bm
			p.material_override = pylon_mat
			p.position = Vector3(side, 0.6, -i * 30.0)
			add_child(p)
