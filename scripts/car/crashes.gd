class_name Crashes
extends Node3D
## What a crash looks and sounds like: sparks, a puff of dust and a crunch. After a hard hit between two cars
## both are out of control for a moment. Call watch() for every car.

@export var loose_from := 2.6            ## how hard a hit with another car must be to lose control: m/s lost, counted up to twice at high speed
@export var knock := 0.16                ## how much such a hit turns the car sideways
@export var loose_most := 1.6            ## seconds, after the hardest hits
@export_range(0.0, 1.0) var volume := 0.8
@export var spark_color := Color(1.0, 0.62, 0.25)

const VOICES := 5

var cars: Array[Car] = []

var _sparks: Array[CPUParticles3D] = []
var _dust: Array[CPUParticles3D] = []
var _sounds: Array[AudioStreamPlayer3D] = []
var _crunches := {"hard": [], "mid": [], "bump": []}     # recordings (tools/make_sounds.py), by how hard the hit was
var _next := 0
var _last := {}                          # car -> when it was last heard, so scraping along a wall is not a drum roll


func _ready() -> void:
	for i in 4:
		_crunches.hard.append(load("res://audio/fx/crash_hard_%d.ogg" % i))
	for i in 3:
		_crunches.mid.append(load("res://audio/fx/crash_mid_%d.ogg" % i))
	_crunches.bump.append(load("res://audio/fx/bump_0.ogg"))
	_crunches.bump.append(load("res://audio/fx/crash_mid_2.ogg"))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = spark_color * 2.5
	var bit := BoxMesh.new()
	bit.size = Vector3(0.009, 0.05, 0.009)     # motion blur smears them, so anything bigger turns into a slab
	bit.material = mat
	for i in VOICES:
		var s := CPUParticles3D.new()
		s.mesh = bit
		s.emitting = false
		s.one_shot = true
		s.explosiveness = 0.9
		s.local_coords = false
		s.amount = 60
		s.lifetime = 0.55
		s.lifetime_randomness = 0.6
		s.spread = 65.0
		s.particle_flag_align_y = true
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(s)
		_sparks.append(s)
		var d := Puff.emitter(12, 1.4, 0.4)
		d.one_shot = true
		d.explosiveness = 0.9
		d.spread = 80.0
		d.initial_velocity_min = 0.5
		d.initial_velocity_max = 3.0
		d.damping_min = 1.0
		d.damping_max = 3.0
		d.scale_amount_min = 1.2
		d.scale_amount_max = 2.6
		d.color = Color(0.6, 0.58, 0.55)
		add_child(d)
		_dust.append(d)
		var p := AudioStreamPlayer3D.new()
		p.bus = &"Effects"
		p.unit_size = 12.0
		p.max_distance = 220.0
		add_child(p)
		_sounds.append(p)


func watch(car: Car) -> void:
	cars = cars.filter(func(c: Variant) -> bool: return is_instance_valid(c))
	cars.append(car)
	car.hit.connect(_on_hit.bind(car))
	car.tree_exiting.connect(func() -> void: _last.erase(car))


func _on_hit(strength: float, towards: Vector3, car: Car) -> void:
	var with_car := false
	for other in cars:
		if is_instance_valid(other) and other != car and other.is_inside_tree() and other.global_position.distance_to(car.global_position) < 6.0:
			with_car = true
	# The same touch that is harmless in a hairpin sends a car spinning at 200 km/h
	var force := strength * clampf(0.5 + car.linear_velocity.length() / 38.0, 0.5, 2.0)
	if with_car and force > loose_from and car.shaken <= 0.0:
		car.shaken = clampf((force - loose_from) * 0.3 + 0.6, 0.0, loose_most)
		# Hit on the left of the nose it turns right, and so on
		var side := signf(towards.cross(-car.global_basis.z).y)
		car.angular_velocity.y += side * minf(force * knock, 1.6)
	var now := Time.get_ticks_msec()
	if now - _last.get(car, -1000) < 180:
		return
	_last[car] = now
	var at := car.global_position + Vector3.UP * 0.45 + towards * 1.5
	var hard := clampf(strength / 12.0, 0.15, 1.0)
	var s := _sparks[_next]
	s.global_position = at
	s.direction = (car.linear_velocity * 0.06 + Vector3.UP * 0.6 - towards * 0.5).normalized()
	s.initial_velocity_min = 2.0 + car.linear_velocity.length() * 0.3
	s.initial_velocity_max = 6.0 + car.linear_velocity.length() * 0.7
	s.restart()
	if hard > 0.3:
		_dust[_next].global_position = at
		_dust[_next].restart()
	var p := _sounds[_next]
	p.global_position = at
	p.stream = (_crunches.hard if hard > 0.55 else _crunches.mid if hard > 0.28 else _crunches.bump).pick_random()
	p.pitch_scale = randf_range(0.92, 1.08)
	p.volume_db = linear_to_db(volume * lerpf(0.35, 1.0, hard))
	p.play()
	_next = (_next + 1) % VOICES
