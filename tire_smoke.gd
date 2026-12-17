class_name TireSmoke
extends Node3D
## Smoke from the rear tyres while the car slides sideways. The harder the slide, the thicker it gets.
## Set `car` (test_track.gd does).

@export var car: Car
@export var slip_start := 0.2       ## sideways speed / forward speed where smoke starts (raise = less smoke)
@export var slip_full := 0.6        ## the same, where it is at its thickest
@export var min_speed_kmh := 20.0
@export_range(0.0, 1.0) var opacity := 0.6
@export var smoke_color := Color(0.9, 0.9, 0.92)
@export_range(0.0, 1.0) var drag := 0.35      ## share of the car's speed the smoke keeps at first
@export var size := 2.6             ## metres across when a cloud has fully grown

var wet := false                    ## on a wet road tyres throw water (rain.gd), not smoke

var _puffs: Array[CPUParticles3D] = []


func _ready() -> void:
	for i in 2:
		var p := Puff.emitter(90, 1.9, opacity)
		p.spread = 16.0
		p.damping_min = 6.0
		p.damping_max = 12.0
		p.gravity = Vector3(0.35, 0.45, 0.2)      # warm air rises, and there is always a little wind
		p.scale_amount_min = size * 0.6
		p.scale_amount_max = size
		add_child(p)
		_puffs.append(p)


func _physics_process(_delta: float) -> void:
	if car == null:
		return
	var v := car.linear_velocity
	var side := absf(car.global_basis.x.dot(v))
	var along := absf(car.global_basis.z.dot(v))
	var slip := side / (along + 2.0)
	var sliding := not wet and car.speed_kmh() > min_speed_kmh and slip > slip_start
	var rear := car.wheels().slice(2)
	for i in 2:
		var w: VehicleWheel3D = rear[i]
		var on := sliding and w.is_in_contact() and car.is_on_road(w)
		_puffs[i].emitting = on
		if on:
			_puffs[i].global_position = w.get_contact_point() + Vector3.UP * 0.15
			Puff.drag_along(_puffs[i], v, drag, 1.2)
			_puffs[i].color = Color(smoke_color, clampf(remap(slip, slip_start, slip_full, 0.3, 1.0), 0.3, 1.0))
