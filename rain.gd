class_name Rain
extends Node3D
## Falling rain around the camera, spray behind the rear wheels, and the sound of it.
## Set `car` (test_track.gd does). `amount` comes from the look preset: 0 = dry.

@export var car: Car
@export var drops := 12000
@export var rain_color := Color(0.82, 0.86, 0.9, 0.2)

@export_group("Wheel spray")
@export var spray_start_kmh := 40.0
@export var spray_full_kmh := 200.0
@export var spray_opacity := 0.16

@export_group("Sound")
@export_range(0.0, 1.0) var rain_volume := 0.22

var amount := 0.0

var _mat := ShaderMaterial.new()
var _streaks := MultiMeshInstance3D.new()
var _spray: Array[CPUParticles3D] = []
var _wheels: Array[VehicleWheel3D] = []
var _sound := AudioStreamPlayer.new()
var _last_cam := Vector3.ZERO
var _cam_vel := Vector3.ZERO


func _ready() -> void:
	_mat.shader = load("res://rain.gdshader")
	_mat.set_shader_parameter("color", rain_color)
	var quad := QuadMesh.new()
	quad.material = _mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = drops
	_streaks.multimesh = mm
	# The shader places the drops, so the engine can't know where they are: never cull them
	_streaks.custom_aabb = AABB(Vector3.ONE * -5000.0, Vector3.ONE * 10000.0)
	_streaks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_streaks.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_streaks)
	_build_spray()
	_sound.volume_db = -80.0
	add_child(_sound)
	set_amount(amount)


func set_amount(a: float) -> void:
	amount = a
	visible = a > 0.0
	_streaks.multimesh.visible_instance_count = int(drops * a)
	if a > 0.0 and _sound.stream == null:
		_sound.stream = _make_rain_sound()
	if a > 0.0:
		_sound.volume_db = linear_to_db(maxf(rain_volume * a, 0.0001))
		_sound.play()
	else:
		_sound.stop()
		for p in _spray:
			p.emitting = false


func _process(delta: float) -> void:
	if amount <= 0.0:
		return
	var cam := get_viewport().get_camera_3d()
	if cam:
		var pos := cam.get_global_transform_interpolated().origin
		var v := (pos - _last_cam) / maxf(delta, 0.001)
		_last_cam = pos
		if v.length() < 150.0:      # faster means the camera jumped
			_cam_vel = _cam_vel.lerp(v, 1.0 - exp(-12.0 * delta))
		_mat.set_shader_parameter("camera_velocity", _cam_vel)


func _physics_process(_delta: float) -> void:
	if amount <= 0.0 or car == null:
		return
	var k := clampf((car.speed_kmh() - spray_start_kmh) / (spray_full_kmh - spray_start_kmh), 0.0, 1.0)
	for i in _spray.size():
		var w := _wheels[i]
		var on := k > 0.0 and w.is_in_contact()
		_spray[i].emitting = on
		if on:
			_spray[i].global_position = w.get_contact_point() + Vector3.UP * 0.15
			_spray[i].direction = (car.linear_velocity.normalized() * 0.5 + Vector3.UP * 0.35).normalized()
			_spray[i].initial_velocity_min = 2.0 + 6.0 * k
			_spray[i].initial_velocity_max = 4.0 + 10.0 * k
			_spray[i].color = Color(1, 1, 1, k * amount)


func _build_spray() -> void:
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	var dot := GradientTexture2D.new()
	dot.gradient = fade
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(0.5, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = dot
	mat.albedo_color = Color(0.75, 0.78, 0.82, spray_opacity)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX    # many big layers close to the camera
	mat.roughness = 1.0             # shaded, so the mist is dark at night and lit by lamps
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.proximity_fade_enabled = true
	mat.proximity_fade_distance = 0.6
	var quad := QuadMesh.new()
	quad.material = mat
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.2))
	grow.add_point(Vector2(1.0, 1.0))
	var life := Gradient.new()
	life.set_color(0, Color(1, 1, 1, 1))
	life.set_color(1, Color(1, 1, 1, 0))
	for child in car.get_children():
		var w := child as VehicleWheel3D
		if w == null or w.use_as_steering:
			continue
		var p := CPUParticles3D.new()
		p.mesh = quad
		p.emitting = false
		p.local_coords = false
		p.amount = 36
		p.lifetime = 0.8
		p.spread = 18.0
		p.gravity = Vector3(0.0, -1.5, 0.0)
		p.damping_min = 2.0
		p.damping_max = 5.0
		p.scale_amount_min = 1.0
		p.scale_amount_max = 1.7
		p.scale_amount_curve = grow
		p.color_ramp = life
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		_spray.append(p)
		_wheels.append(w)


## A soft, steady hiss, generated here so no sound file is needed.
func _make_rain_sound() -> AudioStreamWAV:
	var rate := 22050
	var n := rate * 3
	var overlap := rate / 4
	var raw := PackedFloat32Array()
	raw.resize(n + overlap)
	var low := 0.0
	var mid := 0.0
	for i in raw.size():
		var white := randf_range(-1.0, 1.0)
		low += (white - low) * 0.08
		mid += (white - mid) * 0.45
		raw[i] = low * 0.9 + mid * 0.35
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var v := raw[i]
		if i < overlap:              # blend the tail into the start, so the loop has no click
			var t := float(i) / overlap
			v = raw[i] * sqrt(t) + raw[n + i] * sqrt(1.0 - t)
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 26000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = rate
	s.data = data
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = n
	return s
