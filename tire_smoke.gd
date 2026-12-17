class_name TireSmoke
extends Node3D
## Smoke from the rear tyres while the car slides sideways. Set `car` (test_track.gd does).

@export var car: Car
@export var slip_start := 0.2       ## sideways speed / forward speed where smoke starts (raise = less smoke)
@export var min_speed_kmh := 20.0

var wet := false                    ## on a wet road tyres throw water (rain.gd), not smoke

var _puffs: Array[CPUParticles3D] = []


func _ready() -> void:
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.8))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	var dot := GradientTexture2D.new()    # soft round puff, no image file needed
	dot.gradient = fade
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(0.5, 0.0)

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = dot
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX    # follows the light, so it is dark at night
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.proximity_fade_enabled = true    # no hard edge where a puff meets the ground
	mat.proximity_fade_distance = 0.5

	var quad := QuadMesh.new()
	quad.material = mat

	var grow := Curve.new()
	grow.max_value = 1.0
	grow.add_point(Vector2(0.0, 0.3))
	grow.add_point(Vector2(1.0, 1.0))

	var life := Gradient.new()
	life.set_color(0, Color(0.85, 0.85, 0.85, 0.5))
	life.set_color(1, Color(0.85, 0.85, 0.85, 0.0))

	for i in 2:
		var p := CPUParticles3D.new()
		p.mesh = quad
		p.emitting = false
		p.local_coords = false      # puffs stay where they were made
		p.amount = 60
		p.lifetime = 1.2
		p.direction = Vector3.UP
		p.spread = 50.0
		p.initial_velocity_min = 0.3
		p.initial_velocity_max = 1.2
		p.gravity = Vector3(0.0, 0.4, 0.0)
		p.scale_amount_min = 1.2
		p.scale_amount_max = 2.0
		p.scale_amount_curve = grow
		p.color_ramp = life
		add_child(p)
		_puffs.append(p)


func _physics_process(_delta: float) -> void:
	if car == null:
		return
	var v := car.linear_velocity
	var side := absf(car.global_transform.basis.x.dot(v))
	var along := absf(car.global_transform.basis.z.dot(v))
	var sliding := not wet and car.speed_kmh() > min_speed_kmh and side / (along + 2.0) > slip_start

	var i := 0
	for child in car.get_children():
		var w := child as VehicleWheel3D
		if w == null or w.use_as_steering:
			continue
		var touching := w.is_in_contact()
		if touching:
			_puffs[i].global_position = w.get_contact_point() + Vector3.UP * 0.15
		_puffs[i].emitting = sliding and touching and car.is_on_road(w)
		i += 1
