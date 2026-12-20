class_name GroundDust
extends Node3D
## What the wheels throw up beside the road: a cloud of dust, and bits of turf or gravel.
## In the rain there is no dust, only heavier, darker bits. Set `car` (test_track.gd does).

@export var car: Car
@export var start_kmh := 12.0
@export var full_kmh := 110.0       ## at this speed and above it is at its thickest

@export_group("Dust")
@export_range(0.0, 1.0) var opacity := 0.5
@export_range(0.0, 1.0) var drag := 0.35      ## share of the car's speed the dust keeps at first
@export var size := 3.0             ## metres across when a cloud has fully grown
@export var grass_dust := Color(0.56, 0.5, 0.36, 0.8)       ## alpha = how much of it there is
@export var sand_dust := Color(0.86, 0.73, 0.52, 1.0)

@export var snow_dust := Color(0.92, 0.94, 0.97, 1.0)

@export_group("Bits")
@export var grass_bits := Color(0.16, 0.17, 0.06)
@export var sand_bits := Color(0.6, 0.48, 0.3)
@export var snow_bits := Color(0.85, 0.88, 0.92)
@export var bit_size := 0.026

var wet := false

var _dust: Array[CPUParticles3D] = []
var _bits: Array[CPUParticles3D] = []


func _ready() -> void:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	var bit := BoxMesh.new()
	bit.size = Vector3(1.0, 0.5, 1.4) * bit_size
	bit.material = mat
	for i in 4:
		var d := Puff.emitter(50, 1.6, opacity)
		d.spread = 16.0
		d.damping_min = 6.0
		d.damping_max = 12.0
		d.gravity = Vector3(0.35, 0.2, 0.2)
		d.scale_amount_min = size * 0.5
		d.scale_amount_max = size
		add_child(d)
		_dust.append(d)

		var b := CPUParticles3D.new()
		b.mesh = bit
		b.emitting = false
		b.local_coords = false
		b.amount = 60
		b.lifetime = 0.8
		b.lifetime_randomness = 0.4
		b.spread = 24.0
		b.gravity = Vector3(0.0, -9.8, 0.0)
		b.particle_flag_rotate_y = true
		b.angle_min = -180.0
		b.angle_max = 180.0
		b.scale_amount_min = 0.4
		b.scale_amount_max = 1.3
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(b)
		_bits.append(b)


func _physics_process(_delta: float) -> void:
	if car == null:
		return
	var k := clampf((car.speed_kmh() - start_kmh) / (full_kmh - start_kmh), 0.0, 1.0)
	var all := car.wheels()
	var way := car.linear_velocity.normalized()
	for i in 4:
		var w := all[i]
		var on := car.speed_kmh() > start_kmh and w.is_in_contact() and not car.is_on_road(w)
		_dust[i].emitting = on and not wet
		_bits[i].emitting = on
		if not on:
			continue
		var sand := car.ground_under(w) == "sand"
		var at := w.get_contact_point() + Vector3.UP * 0.1
		_dust[i].global_position = at
		Puff.drag_along(_dust[i], car.linear_velocity, drag, 1.5)
		var snow := car.snow > 0.5
		var dust := snow_dust if snow else sand_dust if sand else grass_dust
		_dust[i].color = Color(dust, dust.a * (0.25 + 0.75 * k))
		_bits[i].global_position = at
		_bits[i].direction = (way * 0.7 + Vector3.UP * 0.8).normalized()
		_bits[i].initial_velocity_min = 1.0 + 2.5 * k
		_bits[i].initial_velocity_max = 2.5 + 7.0 * k
		var bits := snow_bits if snow else sand_bits if sand else grass_bits
		_bits[i].color = bits.darkened(0.4) if wet else bits
