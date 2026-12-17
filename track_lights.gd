class_name TrackLights
extends Node3D
## Floodlight masts along the circuit for the night look. Set `circuit` (test_track.gd does).
## The masts stand behind the barriers, found by looking sideways from the racing line, so nobody can hit one.

@export var circuit: Circuit
@export var spacing := 65.0                    ## metres between masts
@export var mast_height := 15.0
@export var light_color := Color(1.0, 0.93, 0.82)
@export var light_range := 75.0
@export var fade_distance := 260.0             ## lamps further away than this stop lighting the road
@export var lamp_glow := 7.0

var _lights: Array[SpotLight3D] = []
var _built := false


## energy 0 = off. The masts are only built the first time they are needed.
func set_energy(energy: float) -> void:
	visible = energy > 0.0
	if energy > 0.0 and not _built:
		_build()
	for l in _lights:
		l.light_energy = energy


func _build() -> void:
	_built = true
	var line := circuit.line_points()
	var n := line.size()
	var step := maxi(1, roundi(spacing / 5.0))
	var poles: Array[Transform3D] = []
	var heads: Array[Transform3D] = []
	for i in range(0, n - step / 2, step):
		var ahead := line[(i + 1) % n] - line[(i - 1 + n) % n]
		ahead.y = 0.0
		var side := ahead.normalized().cross(Vector3.UP)
		var best := 1e9
		var spot := Vector3.ZERO
		for s in [-1.0, 1.0]:
			var hit := _wall(line[i], side * s)
			if hit != Vector3.INF and hit.distance_to(line[i]) < best:
				best = hit.distance_to(line[i])
				spot = hit + side * s * 2.5
		if best > 110.0:
			continue
		var foot := Vector3(spot.x, circuit.ground_y(Vector3(spot.x, line[i].y, spot.z), line[i].y), spot.z)
		if absf(foot.y - line[i].y) > 5.0:      # landed on a roof or a bridge
			foot.y = line[i].y
		var top := foot + Vector3.UP * mast_height
		poles.append(Transform3D(Basis.from_scale(Vector3(1.0, mast_height, 1.0)), foot + Vector3.UP * mast_height * 0.5))
		var aim := line[i] + Vector3.UP * 0.2
		var look := Transform3D(Basis.IDENTITY, top).looking_at(aim, Vector3.UP)
		heads.append(look)
		var l := SpotLight3D.new()
		l.transform = look
		l.light_color = light_color
		l.spot_range = light_range
		l.spot_angle = 62.0
		l.spot_attenuation = 0.7
		l.spot_angle_attenuation = 0.8
		l.light_specular = 0.6
		l.distance_fade_enabled = true
		l.distance_fade_begin = fade_distance
		l.distance_fade_length = 60.0
		add_child(l)
		_lights.append(l)

	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.2, 0.21, 0.22)
	steel.metallic = 0.6
	steel.roughness = 0.5
	var pole := CylinderMesh.new()
	pole.top_radius = 0.1
	pole.bottom_radius = 0.16
	pole.height = 1.0
	pole.radial_segments = 8
	pole.material = steel
	_scatter(pole, poles)
	var lamp := StandardMaterial3D.new()
	lamp.albedo_color = Color.BLACK
	lamp.emission_enabled = true
	lamp.emission = light_color
	lamp.emission_energy_multiplier = lamp_glow
	var head := BoxMesh.new()
	head.size = Vector3(1.8, 0.5, 0.2)
	head.material = lamp
	_scatter(head, heads)


## Where a barrier is first met, looking sideways just above the ground. INF = none.
func _wall(from: Vector3, dir: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var y := circuit.ground_y(from, from.y) + 0.7
	var q := PhysicsRayQueryParameters3D.create(Vector3(from.x, y, from.z), Vector3(from.x, y, from.z) + dir * 110.0)
	var hit := space.intersect_ray(q)
	if hit.is_empty() or absf((hit.normal as Vector3).y) > 0.6:      # ran into rising ground, not a wall
		return Vector3.INF
	return hit.position


func _scatter(mesh: Mesh, places: Array[Transform3D]) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = places.size()
	for i in places.size():
		mm.set_instance_transform(i, places[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(mmi)
