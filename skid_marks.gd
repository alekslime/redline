class_name SkidMarks
extends Node3D
## Dark tyre marks from the rear wheels while the car slides. Set `car` (test_track.gd does).

@export var car: Car
@export var slip_start := 0.2       ## sideways speed / forward speed where marks start
@export var min_speed_kmh := 30.0
@export var width := 0.3
@export var darkness := 0.6         ## 0 = invisible, 1 = solid black
@export var max_segments := 4000    ## oldest marks are reused after this many

var _mm := MultiMesh.new()
var _next := 0
var _last: Array = [null, null]     # previous point per rear wheel (null = not marking)


func _ready() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.02, 0.02, 0.02, darkness)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE
	quad.material = mat
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.mesh = quad
	_mm.instance_count = max_segments
	_mm.visible_instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = _mm
	mmi.custom_aabb = AABB(Vector3(-5000, -100, -5000), Vector3(10000, 200, 10000))
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF    # marks never move
	add_child(mmi)


## Wipes the road clean for a restart.
func clear() -> void:
	_mm.visible_instance_count = 0
	_next = 0
	_last = [null, null]


func _physics_process(_delta: float) -> void:
	if car == null:
		return
	var v := car.linear_velocity
	var side := absf(car.global_transform.basis.x.dot(v))
	var along := absf(car.global_transform.basis.z.dot(v))
	var sliding := car.speed_kmh() > min_speed_kmh and side / (along + 2.0) > slip_start

	var i := 0
	for child in car.get_children():
		var w := child as VehicleWheel3D
		if w == null or w.use_as_steering:
			continue
		if sliding and w.is_in_contact() and car.is_on_road(w):
			var p := w.get_contact_point() + w.get_contact_normal() * 0.01
			if _last[i] == null:
				_last[i] = p
			elif p.distance_to(_last[i]) > 0.25:
				_add_segment(_last[i], p, w.get_contact_normal())
				_last[i] = p
		else:
			_last[i] = null
		i += 1


func _add_segment(from: Vector3, to: Vector3, up: Vector3) -> void:
	var along := to - from
	var right := up.cross(along).normalized() * width
	_mm.set_instance_transform(_next, Transform3D(Basis(right, up, along), (from + to) * 0.5))
	_next = (_next + 1) % max_segments
	_mm.visible_instance_count = maxi(_mm.visible_instance_count, _next if _next > 0 else max_segments)
