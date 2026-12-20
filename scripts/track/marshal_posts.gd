class_name MarshalPosts
extends Node3D
## Marshals behind the barrier all the way round, each with a light panel facing the traffic.
## The panels work: they flash yellow when a car has stopped or crawls on the stretch ahead, then show green for a
## moment when the road is clear again. Set `circuit` (trackside.gd does).

@export var circuit: Circuit

@export_group("Where")
@export var spacing := 290.0             ## metres from post to post
@export var nearest := 1.2               ## metres from the white line to the barrier; closer, or further than the next, is no place for a post
@export var furthest := 40.0
@export var behind := 2.1                ## metres behind the barrier

@export var panel_size := Vector2(1.84, 1.38)

@export_group("Yellow flag")
@export var stopped := 8.0               ## m/s; slower than this is trouble
@export var patience := 1.2              ## seconds it must last
@export var clear_for := 5.0             ## seconds of green afterwards
@export var flashes := 2.2               ## per second
@export var yellow := Color(1.0, 0.4, 0.0)
@export var green := Color(0.0, 0.85, 0.2)

@export_group("Colours")
@export var overalls := Color(0.78, 0.25, 0.05)
@export var steel_color := Color(0.3, 0.31, 0.32)
@export var board_color := Color(0.72, 0.72, 0.7)

var _at := PackedInt32Array()            # where on the line each post is
var _panels: Array[MeshInstance3D] = []
var _clear: PackedFloat32Array = []      # seconds of green left
var _was: PackedByteArray = []           # 1 = yellow a moment ago
var _watched := {}                       # car -> {rolling, slow, pos}


func _ready() -> void:
	var posts: Array[Transform3D] = []
	var n := circuit.line_points().size()
	var step := maxi(8, roundi(spacing / Circuit.LINE_STEP))
	for start in range(step / 2, n - step / 3, step):
		for k in [0, 4, -4, 8, -8, 12, -12, 16, -16, 20, -20]:      # the nearest good spot
			var place := _spot(posmod(start + k, n))
			if not place.is_empty():
				posts.append(place.post)
				_add_panel(place.panel)
				_at.append(posmod(start + k, n))
				break
	_clear.resize(_panels.size())
	_was.resize(_panels.size())
	_scatter(_post_mesh(), posts)
	_scatter_people(posts)


## Behind the barrier on the side where it is closest. Empty = no barrier, or no level ground behind it.
func _spot(i: int) -> Dictionary:
	var p := circuit.line_points()[i]
	var ahead := circuit.direction(i)
	var best := INF
	var out := {}
	for side: float in [-1.0, 1.0]:
		var dir := ahead.cross(Vector3.UP).normalized() * side
		var edge := circuit.room(i).x if side < 0.0 else circuit.room(i).y
		var wall := circuit.wall_beside(p + dir * edge, dir, furthest)
		if wall == Vector3.INF:
			continue
		var room := Vector2(wall.x - p.x, wall.z - p.z).length() - edge
		if room < nearest or room > best:
			continue
		var at := wall + dir * behind
		at.y = circuit.ground_y(Vector3(at.x, p.y, at.z), -1e6)
		var foot := circuit.ground_y(Vector3(wall.x, p.y, wall.z) - dir * 0.6, p.y)
		if absf(at.y - foot) > 1.0 or _other_road(at, i):
			continue
		best = room
		var pole := wall + dir * 0.55
		pole.y = at.y
		out = {post = Transform3D(Basis.looking_at(-dir, Vector3.UP), at),
				panel = Transform3D(Basis.looking_at(ahead + dir * 0.12, Vector3.UP), pole)}
	return out


## Whether another part of the circuit passes here: then the far side of this barrier is a road.
func _other_road(at: Vector3, i: int) -> bool:
	var line := circuit.line_points()
	for k in line.size():
		if Vector2(line[k].x - at.x, line[k].z - at.z).length() < 11.0 and absi(wrapi(k - i, -line.size() / 2, line.size() / 2)) > 8:
			return true
	return false


# ------------------------------------------------------------------ what it looks like

## A low platform with a railing and a roof, from the middle of its floor; the road is at -z.
func _post_mesh() -> ArrayMesh:
	var steel := [
		[Vector3(2.4, 0.08, 1.6), Vector3(0, 0.5, 0)], [Vector3(2.4, 0.05, 0.05), Vector3(0, 1.5, -0.78)],
		[Vector3(0.05, 0.05, 1.6), Vector3(-1.18, 1.5, 0)], [Vector3(0.05, 0.05, 1.6), Vector3(1.18, 1.5, 0)]]
	for x in [-1.18, 1.18]:
		for z in [-0.78, 0.78]:
			steel.append([Vector3(0.07, 2.75, 0.07), Vector3(x, 1.375, z)])
	var boards := [[Vector3(2.4, 0.5, 0.03), Vector3(0, 0.85, -0.8)], [Vector3(2.7, 0.07, 1.95), Vector3(0, 2.78, 0)]]
	var mesh := ArrayMesh.new()
	for group: Array in [[steel, steel_color], [boards, board_color]]:
		var st := SurfaceTool.new()
		for part: Array in group[0]:
			var box := BoxMesh.new()
			box.size = part[0]
			st.append_from(box, 0, Transform3D(Basis.IDENTITY, part[1]))
		mesh = st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _material(group[1]))
	return mesh


func _add_panel(at: Transform3D) -> void:
	var holder := Node3D.new()
	holder.transform = at
	add_child(holder)
	var case := BoxMesh.new()
	case.size = Vector3(panel_size.x + 0.14, panel_size.y + 0.14, 0.16)
	case.material = _material(Color(0.03, 0.03, 0.035))
	var pole := BoxMesh.new()
	pole.size = Vector3(0.11, 3.0, 0.11)
	pole.material = _material(steel_color)
	var face := QuadMesh.new()
	face.size = panel_size
	var lamps := ShaderMaterial.new()
	lamps.shader = load("res://shaders/light_panel.gdshader")
	face.material = lamps
	for part: Array in [[pole, Vector3(0, 1.5, -0.13)], [case, Vector3(0, 3.0, 0)], [face, Vector3(0, 3.0, 0.085)]]:
		var mi := MeshInstance3D.new()
		mi.mesh = part[0]
		mi.position = part[1]
		mi.visibility_range_end = 700.0
		holder.add_child(mi)
		if part[0] == face:
			_panels.append(mi)


func _scatter(mesh: Mesh, places: Array[Transform3D]) -> void:
	for at in places:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.transform = at
		mi.visibility_range_end = 400.0
		add_child(mi)


func _scatter_people(posts: Array[Transform3D]) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/figure.gdshader")
	mat.set_shader_parameter("lively", 0.35)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = Figure.standing()
	mm.instance_count = posts.size() * 2
	for i in mm.instance_count:
		var side := -0.6 if i % 2 == 0 else 0.55
		var at := posts[i / 2] * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.5, 0.5)), Vector3(side, 0.54, rng.randf_range(-0.35, 0.1)))
		mm.set_instance_transform(i, at)
		mm.set_instance_color(i, overalls)
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf() * rng.randf(), rng.randf(), rng.randf() * 0.8))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(mmi)


func _material(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.65
	return m


# ------------------------------------------------------------------ the flags

func _physics_process(delta: float) -> void:
	if _panels.is_empty():
		return
	var trouble := PackedInt32Array()
	for c: Car in get_tree().get_nodes_in_group(&"cars"):
		if _in_trouble(c, delta):
			trouble.append(circuit.nearest_index(c.global_position))
	var n := circuit.line_points().size()
	var lit := fmod(Time.get_ticks_msec() * 0.001 * flashes, 1.0) < 0.55
	for i in _panels.size():
		# A post answers for the road up to the next one, and a little beyond
		var stretch := posmod(_at[(i + 1) % _at.size()] - _at[i], n) + 12
		var warn := false
		for t in trouble:
			warn = warn or posmod(t - _at[i], n) < stretch
		if warn:
			_clear[i] = clear_for
		elif _clear[i] > 0.0:
			_clear[i] -= delta
		var c := Color.BLACK
		if warn:
			c = yellow if lit else Color.BLACK
		elif _clear[i] > 0.0:
			c = green
		if c != _panels[i].get_meta(&"lamp", Color.BLACK):
			_panels[i].set_meta(&"lamp", c)
			_panels[i].set_instance_shader_parameter(&"lamp", Vector3(c.r, c.g, c.b))


## Somebody who was racing and now stands or crawls. Waiting on the grid, or being put back on it, is no trouble.
func _in_trouble(c: Car, delta: float) -> bool:
	if not _watched.has(c):
		_watched[c] = {rolling = false, slow = 0.0, pos = c.global_position}
	var w: Dictionary = _watched[c]
	var speed := c.linear_velocity.length()
	if c.held or c.global_position.distance_to(w.pos) > 20.0:
		w.rolling = false
	w.pos = c.global_position
	if speed > 15.0:
		w.rolling = true
	w.slow = w.slow + delta if speed < stopped else 0.0
	return w.rolling and w.slow > patience
