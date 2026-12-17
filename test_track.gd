extends Node3D
## Attach to a plain Node3D root and press F6. Builds a flat test area,
## spawns the car, adds a chase camera and the HUD.

@export var model_scene: PackedScene   ## optional; falls back to res://maserati_gt3.glb
@export var use_circuit := true         ## drive on res://silverstone.glb; off (or file missing) = flat test area

## Set when RESTART reloads the scene, so the main menu is not shown a second time.
static var skip_menu := false

var car: Car
var cam: ChaseCamera
var squeal: TireSqueal
var circuit: Circuit
var menu: MenuSystem
var top_bar: TopBar
var gauge: Speedometer
var atmosphere: Atmosphere
var rain: Rain
var smoke: TireSmoke
var floodlights: TrackLights


func _ready() -> void:
	GameSettings.load_all()
	GameSettings.setup_inputs()
	GameSettings.apply_audio()
	GameSettings.apply_video(get_tree())
	_build_world()
	var on_circuit := use_circuit and ResourceLoader.exists("res://silverstone.glb")
	if on_circuit:
		circuit = Circuit.new()
		add_child(circuit)
		await circuit.ground_ready()
	else:
		_build_flat_ground()

	if model_scene == null:
		model_scene = load("res://maserati_gt3.glb")

	car = Car.new()
	car.model_scene = model_scene
	car.position = Vector3(0.0, 1.0, 0.0)
	add_child(car)
	if on_circuit:
		circuit.spawn(car)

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

	var marks := SkidMarks.new()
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
	add_child(cam)
	cam.make_current()
	cam.snap_to_target()

	var layer := CanvasLayer.new()
	top_bar = TopBar.new()
	top_bar.car = car
	top_bar.squeal = squeal
	layer.add_child(top_bar)

	if circuit:
		var laps := LapPanel.new()
		laps.circuit = circuit
		layer.add_child(laps)
		var map := Minimap.new()
		map.circuit = circuit
		map.car = car
		layer.add_child(map)

	var aids := DriverAids.new()
	aids.car = car
	layer.add_child(aids)

	gauge = Speedometer.new()
	gauge.car = car
	layer.add_child(gauge)
	add_child(layer)

	_apply_look()

	# Saved settings, then the menu (it pauses the game until RACE is pressed)
	car.tc_on = GameSettings.tc
	car.abs_on = GameSettings.abs_aid
	car.esp_on = GameSettings.esp
	car.manual = GameSettings.manual
	gauge.use_mph = GameSettings.use_mph
	top_bar.use_mph = GameSettings.use_mph

	menu = MenuSystem.new()
	menu.car = car
	menu.subtitle = "SILVERSTONE" if on_circuit else "TEST TRACK"
	add_child(menu)
	menu.option_changed.connect(_on_option)
	menu.restart_requested.connect(_reload.bind(true))
	menu.main_menu_requested.connect(_reload.bind(false))
	if skip_menu:
		menu.start_game()
	else:
		menu.show_main()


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
			atmosphere.set_look(value)
			_apply_look()
		"blur": atmosphere.set_motion_blur(value)
		"quality": atmosphere.set_quality(value)


## The parts of a look that live outside the sky: rain, wet ground and lamps.
func _apply_look() -> void:
	var l := atmosphere.look
	rain.set_amount(l.rain)
	smoke.wet = l.wetness > 0.5
	car.set_headlights(l.headlights)
	if circuit:
		circuit.set_wetness(l.wetness)
		circuit.set_window_glow(l.window_glow)
		floodlights.set_energy(l.floodlights)


func _process(_delta: float) -> void:
	if car:
		atmosphere.follow_car(car)


func _reload(skip: bool) -> void:
	skip_menu = skip
	get_tree().paused = false
	get_tree().reload_current_scene()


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
