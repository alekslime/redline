extends Node3D
## Attach to a plain Node3D root and press F6. Builds a flat test area,
## spawns the car, adds a chase camera and a speed readout.

@export var model_scene: PackedScene   ## optional; falls back to res://maserati_gt3.glb

var car: Car
var cam: ChaseCamera
var squeal: TireSqueal
var speed_label: Label


func _ready() -> void:
	_build_world()

	if model_scene == null:
		model_scene = load("res://maserati_gt3.glb")

	car = Car.new()
	car.model_scene = model_scene
	car.position = Vector3(0.0, 1.0, 0.0)
	add_child(car)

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

	var smoke := TireSmoke.new()
	smoke.car = car
	add_child(smoke)

	var marks := SkidMarks.new()
	marks.car = car
	add_child(marks)

	cam = ChaseCamera.new()
	cam.target = car
	add_child(cam)
	cam.make_current()

	var layer := CanvasLayer.new()
	speed_label = Label.new()
	speed_label.position = Vector2(24, 20)
	speed_label.add_theme_font_size_override("font_size", 32)
	layer.add_child(speed_label)

	var gauge := Speedometer.new()
	gauge.car = car
	layer.add_child(gauge)
	add_child(layer)


func _process(_delta: float) -> void:
	if car == null:
		return
	speed_label.text = car.debug_text() + ("   %.2f g side" % squeal.cornering_g if squeal else "")


func _build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.glow_enabled = true              # bright lights bloom (brake lights, flames)
	e.glow_hdr_threshold = 1.0
	e.glow_intensity = 1.0
	e.glow_bloom = 0.0
	env.environment = e
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, -30.0, 0.0)
	sun.shadow_enabled = true
	add_child(sun)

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
