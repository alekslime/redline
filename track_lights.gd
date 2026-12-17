class_name TrackLights
extends Node3D
## Floodlight masts along the circuit for the night look. Set `circuit` (test_track.gd does).
## The masts stand behind the barriers, found by looking sideways from the racing line, so nobody can hit one.

@export var circuit: Circuit
@export var spacing := 45.0                    ## metres between masts
@export var mast_height := 15.0
@export var extra_height := 0.16                ## metres a mast grows for every metre it stands from the road
@export var furthest := 120.0                  ## a barrier further away than this is not used
@export var no_barrier := 35.0                 ## metres from the road where there is no barrier to stand behind
@export var road_light := 0.05                 ## light every lamp aims for on the road, overlap included
@export var strongest := 5.0                   ## limit for a far lamp
@export var light_color := Color(1.0, 0.93, 0.82)
@export var reach := 34.0                      ## metres of road each lamp lights to either side
@export var fade_distance := 260.0             ## lamps further away than this stop lighting the road
@export var lamp_glow := 7.0

var _lights: Array[SpotLight3D] = []
var _strength: PackedFloat32Array = []         ## per lamp, so the road is as bright under a far mast as a near one
var _built := false


## energy 0 = off. The masts are only built the first time they are needed.
func set_energy(energy: float) -> void:
	visible = energy > 0.0
	if energy > 0.0 and not _built:
		_build()
	for i in _lights.size():
		_lights[i].light_energy = energy * _strength[i]


func _build() -> void:
	_built = true
	var line := circuit.line_points()
	var n := line.size()
	var step := maxi(1, roundi(spacing / 5.0))
	var poles: Array[Transform3D] = []
	var heads: Array[Transform3D] = []
	var aims := PackedVector3Array()
	for i in range(0, n - step / 2, step):
		var ahead := line[(i + 1) % n] - line[(i - 1 + n) % n]
		ahead.y = 0.0
		var side := ahead.normalized().cross(Vector3.UP)
		var best := furthest
		var spot := Vector3.INF
		for s in [-1.0, 1.0]:
			var hit := _wall(line[i], side * s)
			if hit != Vector3.INF and hit.distance_to(line[i]) < best:
				best = hit.distance_to(line[i])
				spot = hit + side * s * 2.5
		if spot == Vector3.INF:
			spot = line[i] + side * no_barrier * _freer_side(line, i, side)
		var foot := Vector3(spot.x, circuit.ground_y(Vector3(spot.x, line[i].y, spot.z), line[i].y), spot.z)
		if absf(foot.y - line[i].y) > 5.0:      # landed on a roof or a bridge
			foot.y = line[i].y
		var away := Vector2(foot.x - line[i].x, foot.z - line[i].z).length()
		var height := mast_height + away * extra_height
		var top := foot + Vector3.UP * height
		poles.append(Transform3D(Basis.from_scale(Vector3(1.0, height, 1.0)), foot + Vector3.UP * height * 0.5))
		var aim := line[i] + Vector3.UP * 0.2
		var look := Transform3D(Basis.IDENTITY, top).looking_at(aim, Vector3.UP)
		heads.append(look)
		var l := SpotLight3D.new()
		l.transform = look
		l.light_color = light_color
		var far := top.distance_to(aim)
		l.spot_range = far * 1.2 + reach * 0.6     # every extra metre is paid for by the graphics card
		l.spot_angle = clampf(rad_to_deg(atan(reach * 1.25 / far)), 20.0, 65.0)
		l.spot_attenuation = 0.7
		l.spot_angle_attenuation = 0.8
		l.light_specular = 0.6
		l.distance_fade_enabled = true
		l.distance_fade_begin = fade_distance
		l.distance_fade_length = 60.0
		add_child(l)
		_lights.append(l)
		_strength.append(1.0)
		aims.append(aim)
	_balance(aims)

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


## Turns lamps up or down until the road under each is equally bright. Far masts need more, and in a
## corner several lamps reach the same road, so each needs less.
func _balance(aims: PackedVector3Array) -> void:
	for attempt in 6:
		var now := _strength.duplicate()
		for i in aims.size():
			var sum := 0.0
			for k in _lights.size():
				sum += _light_on(_lights[k], aims[i]) * now[k]
			_strength[i] = clampf(now[i] * sqrt(road_light / maxf(sum, 0.0001)), 0.1, strongest)


## How much of a lamp arrives on flat ground at `p`: the same sums the renderer does.
func _light_on(l: SpotLight3D, p: Vector3) -> float:
	var way := p - l.position
	var d := way.length()
	var edge := cos(deg_to_rad(l.spot_angle))
	var facing := (-l.basis.z).dot(way / d)
	if d >= l.spot_range or facing <= edge:
		return 0.0
	var fade := pow(1.0 - pow(d / l.spot_range, 4.0), 2.0) * pow(d, -l.spot_attenuation)
	var rim := pow(maxf((1.0 - facing) / (1.0 - edge), 0.0001), l.spot_angle_attenuation)
	return fade * (1.0 - rim) * maxf(-way.y / d, 0.0)


## Where a barrier is first met, looking sideways just above the ground. INF = none.
func _wall(from: Vector3, dir: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var at := from
	for attempt in 4:
		var y := circuit.ground_y(at, at.y) + 0.7
		var start := Vector3(at.x, y, at.z)
		var left := furthest - Vector2(at.x - from.x, at.z - from.z).length()
		if left <= 1.0:
			break
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(start, start + dir * left))
		if hit.is_empty():
			break
		if absf((hit.normal as Vector3).y) <= 0.6:
			return hit.position
		at = hit.position + dir      # ran into rising ground, not a wall: go on from there
	return Vector3.INF


## The side (-1 or 1) where a mast is furthest from any other part of the road.
func _freer_side(line: PackedVector3Array, i: int, side: Vector3) -> float:
	var room := [1e9, 1e9]
	for k in 2:
		var p := line[i] + side * no_barrier * (k * 2.0 - 1.0)
		for q in line:
			room[k] = minf(room[k], Vector2(p.x - q.x, p.z - q.z).length())
	return 1.0 if room[1] > room[0] else -1.0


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
