class_name ExhaustFlames
extends Node3D
## Flames from the two exhaust tips, fired by the same pops you hear.
## Set `car` and `engine` (game.gd does).

@export var car: Car
@export var engine: EngineSound
@export var min_strength := 0.3     ## pops quieter than this make no flame (raise = fewer flames)
@export var size := 1.0
@export var brightness := 0.6      ## higher turns the flame into a white blob

var _flames: Array[CPUParticles3D] = []
var _light: OmniLight3D


func _ready() -> void:
	engine.popped.connect(_on_pop)
	car.rebuilt.connect(_build)
	_build()


func _build() -> void:
	_flames.clear()               # the old ones went away with the old car
	_light = null
	var tips: Array[Vector3] = []
	tips.assign(car.spec.exhaust_tips)
	if tips.is_empty():
		if car.spec.exhaust_material == "":
			return
		tips = _find_tips()
	if tips.is_empty():
		push_warning("ExhaustFlames: exhaust mesh not found")
		return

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
	mat.disable_fog = true
	mat.albedo_color = Color(brightness, brightness, brightness)       # the layers add up, so each has to be faint
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	var quad := QuadMesh.new()
	quad.size = Vector2(0.1, 0.1) * size
	quad.material = mat

	# blue-white at the pipe, then orange, then gone
	var colors := Gradient.new()
	colors.set_color(0, Color(0.5, 0.6, 1.0, 0.7))
	colors.set_color(1, Color(0.8, 0.1, 0.0, 0.0))
	colors.add_point(0.25, Color(1.0, 0.45, 0.05, 0.6))
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 0.7))
	shrink.add_point(Vector2(0.3, 1.0))
	shrink.add_point(Vector2(1.0, 0.2))

	for tip in tips:
		var p := CPUParticles3D.new()
		p.mesh = quad
		p.position = tip
		p.emitting = false
		p.one_shot = true
		p.explosiveness = 0.75
		p.local_coords = true        # flame stays on the pipe at any speed
		p.amount = 18
		p.lifetime = 0.11
		p.direction = Vector3.BACK   # +Z is the back of the car
		p.spread = 4.0
		p.gravity = Vector3.ZERO
		p.initial_velocity_min = 1.0 * size
		p.initial_velocity_max = 8.0 * size
		p.scale_amount_curve = shrink
		p.color_ramp = colors
		car.add_child(p)
		_flames.append(p)

	_light = OmniLight3D.new()
	var middle := Vector3.ZERO
	for tip in tips:
		middle += tip / tips.size()
	_light.position = middle + Vector3(0, 0, 0.3)
	_light.light_color = Color(1.0, 0.5, 0.15)
	_light.omni_range = 3.0
	_light.light_energy = 0.0
	car.add_child(_light)


func _process(delta: float) -> void:
	if _light:
		_light.light_energy = move_toward(_light.light_energy, 0.0, delta * 30.0)


func _on_pop(strength: float, big: bool) -> void:
	if strength < min_strength or _flames.is_empty():
		return
	var first := randi() % _flames.size()
	for i in _flames.size():
		# usually every pipe, sometimes only one
		if i != first and not big and randf() < 0.35:
			continue
		var p := _flames[i]
		p.scale_amount_min = (0.5 + strength * 0.6) * (1.5 if big else 1.0)
		p.scale_amount_max = p.scale_amount_min * randf_range(1.1, 1.6)
		p.restart()
	_light.light_energy = 0.5 + 1.0 * strength


## The two tips are the rearmost points of the exhaust mesh, left and right.
func _find_tips() -> Array[Vector3]:
	for node in car.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var mat := mi.get_active_material(0)
		if mat == null or not (car.spec.exhaust_material in mat.resource_name or mi.name.begins_with(car.spec.exhaust_material)):
			continue
		var xf := mi.transform
		var parent := mi.get_parent() as Node3D
		while parent != car:
			xf = parent.transform * xf
			parent = parent.get_parent() as Node3D
		var points: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var back := -INF
		for v in points:
			back = maxf(back, (xf * v).z)
		var boxes: Array = [null, null]
		for v in points:
			var c := xf * v
			if c.z > back - 0.03:
				var s := 1 if c.x > 0.0 else 0
				boxes[s] = AABB(c, Vector3.ZERO) if boxes[s] == null else boxes[s].expand(c)
		if boxes[0] != null and boxes[1] != null:
			return [boxes[0].get_center(), boxes[1].get_center()]
	return []
