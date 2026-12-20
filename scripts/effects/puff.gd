class_name Puff
extends RefCounted
## What smoke, dust and spray share: one soft cloud picture, and an emitter made from it.

static var _cloud: ImageTexture


## A ragged, see-through cloud, generated so no image file is needed.
static func cloud() -> ImageTexture:
	if _cloud == null:
		var noise := FastNoiseLite.new()
		noise.seed = 21
		noise.frequency = 0.022
		noise.fractal_octaves = 4
		var n := 128
		var img := Image.create(n, n, true, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var d := Vector2(x + 0.5, y + 0.5).distance_to(Vector2(n, n) * 0.5) / (n * 0.5)
				var ragged := d + noise.get_noise_2d(x, y) * 0.55
				var a := smoothstep(1.0, 0.1, ragged) * smoothstep(1.0, 0.75, d)
				var light := 0.86 + noise.get_noise_2d(x + 300, y) * 0.3
				img.set_pixel(x, y, Color(light, light, light, a))
		img.generate_mipmaps()
		_cloud = ImageTexture.create_from_image(img)
	return _cloud


## Sends the clouds after the car: the air behind it drags them along. `lift` is how much they also go up.
static func drag_along(p: CPUParticles3D, velocity: Vector3, share: float, lift: float) -> void:
	var v := velocity * share
	p.direction = (v + Vector3.UP * lift).normalized() if v.length() > 0.1 else Vector3.UP
	var speed := (v + Vector3.UP * lift).length()
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed * 1.3


## An emitter of clouds that stay where they were made, grow and fade. Switched off until `emitting` is set.
static func emitter(amount: int, lifetime: float, opacity: float) -> CPUParticles3D:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/puff.gdshader")
	mat.set_shader_parameter("cloud_tex", cloud())
	mat.set_shader_parameter("opacity", opacity)
	var quad := QuadMesh.new()
	quad.material = mat

	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.3))
	grow.add_point(Vector2(0.15, 0.65))     # fast at first: the chase camera only sees the first moments
	grow.add_point(Vector2(1.0, 1.0))
	var life := Gradient.new()
	life.set_color(0, Color(1, 1, 1, 0.0))
	life.add_point(0.03, Color(1, 1, 1, 1.0))
	life.add_point(0.4, Color(1, 1, 1, 0.6))
	life.set_color(life.get_point_count() - 1, Color(1, 1, 1, 0.0))

	var p := CPUParticles3D.new()
	p.mesh = quad
	p.emitting = false
	p.local_coords = false
	p.amount = amount
	p.lifetime = lifetime
	p.lifetime_randomness = 0.3
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.angular_velocity_min = -35.0
	p.angular_velocity_max = 35.0
	p.scale_amount_curve = grow
	p.color_ramp = life
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p
