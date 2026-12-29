class_name Rain
extends Node3D
## Falling rain or snow around the camera, the spray or powder behind the wheels, and the sound of the rain.
## Set `car` (game.gd does). `amount` comes from the look preset: 0 = dry.

@export var car: Car
var cam: Camera3D                ## the camera that looks at this rain; null = the one of the view it is in
var quiet := false               ## a second rain (split screen): only the spray of its car, no streaks or sound
@export var drops := 12000
@export var rain_color := Color(0.82, 0.86, 0.9, 0.2)

@export_group("Snow")
@export var flakes := 9000
@export var flake_color := Color(0.95, 0.97, 1.0, 0.75)
@export var powder_start_kmh := 15.0
@export var powder_color := Color(0.9, 0.92, 0.95)

@export_group("Wheel spray")
@export var spray_start_kmh := 40.0
@export var spray_full_kmh := 200.0
@export var spray_opacity := 1.0
@export var spray_clouds := Vector2i(12, 24)      ## for each front and each rear wheel. Big see-through clouds on top of each other are dear: 44 each took a third of the frame on a laptop
@export_range(0.0, 1.0) var spray_drag := 0.4      ## share of the car's speed the spray keeps at first
@export var spray_size := 2.8           ## metres across when a cloud has fully grown
@export var spray_color := Color(0.75, 0.78, 0.82)

@export_group("Sound")
@export_range(0.0, 1.0) var rain_volume := 0.22

var amount := 0.0
var snowing := false

var _mat := ShaderMaterial.new()
var _streaks := MultiMeshInstance3D.new()
var _spray: Array[CPUParticles3D] = []
var _sound := AudioStreamPlayer.new()
var _sound_in := AudioStreamPlayer.new()      # the same rain heard through the roof, in the cockpit
var _inside := 0.0
var _last_cam := Vector3.ZERO
var _cam_vel := Vector3.ZERO


func _ready() -> void:
	_sound.bus = &"World"
	_mat.shader = load("res://shaders/rain.gdshader")
	var quad := QuadMesh.new()
	quad.material = _mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = maxi(drops, flakes)
	_streaks.multimesh = mm
	# The shader places the drops, so the engine can't know where they are: never cull them
	_streaks.custom_aabb = AABB(Vector3.ONE * -5000.0, Vector3.ONE * 10000.0)
	_streaks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_streaks.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_streaks)
	_build_spray()
	_sound.volume_db = -80.0
	add_child(_sound)
	_sound_in.bus = &"World"
	_sound_in.volume_db = -80.0
	add_child(_sound_in)
	set_weather(0.0, 0.0)


## It rains or it snows, never both.
func set_weather(rain: float, snow: float) -> void:
	var a := maxf(rain, snow)
	amount = a
	snowing = snow > 0.0
	_mat.set_shader_parameter("color", flake_color if snowing else rain_color)
	_mat.set_shader_parameter("flake", 1.0 if snowing else 0.0)
	_mat.set_shader_parameter("fall", Vector3(1.3, -1.9, 0.8) if snowing else Vector3(1.2, -15.0, 0.7))
	visible = a > 0.0
	_streaks.multimesh.visible_instance_count = 0 if quiet else int((flakes if snowing else drops) * a)    # the streaks wrap around every camera already
	var loud := a > 0.0 and not snowing and not quiet          # snow makes no sound
	if loud and _sound.stream == null:
		_sound.stream = _loop("res://audio/fx/rain.ogg")
		_sound_in.stream = _loop("res://audio/fx/rain_inside.ogg")
	if loud and not _sound.playing:
		_sound.play()
		_sound_in.play(_sound.get_playback_position())
	elif not loud:
		_sound.stop()
		_sound_in.stop()
	_set_loudness()
	if a <= 0.0:
		for p in _spray:
			p.emitting = false


func _process(delta: float) -> void:
	if amount <= 0.0:
		return
	var view := cam if cam else get_viewport().get_camera_3d()
	var chase := view as ChaseCamera
	var inside := 1.0 if chase and chase.mode == ChaseCamera.Mode.COCKPIT else 0.0
	if inside != _inside:
		_inside = move_toward(_inside, inside, delta * 4.0)
		_set_loudness()
	if view:
		var pos := view.get_global_transform_interpolated().origin
		var v := (pos - _last_cam) / maxf(delta, 0.001)
		_last_cam = pos
		if v.length() < 150.0:      # faster means the camera jumped
			_cam_vel = _cam_vel.lerp(v, 1.0 - exp(-12.0 * delta))
		_mat.set_shader_parameter("camera_velocity", _cam_vel)


func _physics_process(_delta: float) -> void:
	if amount <= 0.0 or car == null:
		return
	var from := powder_start_kmh if snowing else spray_start_kmh
	var k := clampf((car.speed_kmh() - from) / (spray_full_kmh - from), 0.0, 1.0)
	var all := car.wheels()
	for i in 4:
		var w := all[i]
		var on := k > 0.0 and w.is_in_contact() and car.is_on_road(w)
		_spray[i].emitting = on
		if on:
			_spray[i].global_position = w.get_contact_point() + Vector3.UP * 0.15
			Puff.drag_along(_spray[i], car.linear_velocity, spray_drag, 1.0 + 1.5 * k)
			_spray[i].color = Color(powder_color if snowing else spray_color, k * amount * (0.45 if i < 2 else 1.0))      # the rear wheels throw most


func _build_spray() -> void:
	for i in 4:
		var p := Puff.emitter(spray_clouds.x if i < 2 else spray_clouds.y, 1.3, spray_opacity)
		p.spread = 10.0
		p.gravity = Vector3(0.0, -0.8, 0.0)
		p.damping_min = 8.0
		p.damping_max = 16.0
		p.scale_amount_min = spray_size * 0.5
		p.scale_amount_max = spray_size
		add_child(p)
		_spray.append(p)


func _set_loudness() -> void:
	var loud := rain_volume * amount
	_sound.volume_db = linear_to_db(maxf(loud * (1.0 - _inside), 0.0001))
	_sound_in.volume_db = linear_to_db(maxf(loud * 1.3 * _inside, 0.0001))


func _loop(path: String) -> AudioStreamOggVorbis:
	var s := load(path) as AudioStreamOggVorbis
	s.loop = true
	return s
