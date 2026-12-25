class_name Crowd
extends Node3D
## People in the grandstands. Nobody is placed by hand: the circuit file says which parts of the model are seats
## (track_spec.gd), and everyone sits on one of them. Set `circuit` (trackside.gd does).

@export var circuit: Circuit

@export_group("How many")
@export_range(0.0, 1.0) var full := 0.42           ## share of the seats that are taken
@export_range(0.0, 1.0) var bunched := 0.75        ## 0 = spread evenly, 1 = full blocks beside empty ones
@export var at_most := 26000
@export var for_quality: Array[float] = [0.35, 0.7, 1.0, 1.0]    ## share of them drawn at low, medium, high, ultra
@export_range(0.0, 1.0) var in_the_rain := 0.6     ## share that stays when it rains

@export_group("How they look")
@export var near := 70.0                           ## metres; further away people are flat
@export var far := 900.0
## Clothes: mostly dark and plain, as in a real stand, with a few bright ones between them
@export var clothes: Array[Color] = [Color(0.12, 0.12, 0.13), Color(0.2, 0.21, 0.23), Color(0.16, 0.2, 0.3),
		Color(0.45, 0.46, 0.47), Color(0.82, 0.82, 0.8), Color(0.3, 0.36, 0.46), Color(0.42, 0.37, 0.3), Color(0.24, 0.28, 0.22)]
@export var bright_clothes: Array[Color] = [Color(0.5, 0.1, 0.1), Color(0.6, 0.38, 0.18), Color(0.16, 0.28, 0.5), Color(0.6, 0.55, 0.3)]
@export_range(0.0, 1.0) var bright := 0.14

const BLOCK := 50.0             ## metres; people this close together are drawn as one
const SEATS_PER_STRIP := 25     ## in Silverstone's picture of seats
const ROW := 0.85               ## metres from row to row where the model only has a slope
const SEAT := 0.52

var places: Array[Vector4] = []      ## each block of people: where its middle is (xyz) and how many sit there (w)
var _seats := {}                # place rounded to half a seat -> Transform3D, so double-sided rows count once
var _roads := {}
var _groups: Array[MultiMesh] = []
var _material: ShaderMaterial


func _ready() -> void:
	for mname in circuit.spec.seat_rows:
		for mi in circuit.parts(mname):
			_read_rows(mi)
	for mname in circuit.spec.seat_slopes:
		for mi in circuit.parts(mname):
			_read_slope(mi)
	for mname in circuit.spec.seat_benches:
		for mi in circuit.parts(mname):
			_read_benches(mi)
	_fill()
	_seats.clear()


## How many are drawn, for the graphics quality (0 to 3) and the rain (0 to 1).
func thin_out(quality: int, rain: float) -> void:
	var share := for_quality[quality] * lerpf(1.0, in_the_rain, rain)
	for mm in _groups:
		mm.visible_instance_count = roundi(mm.instance_count * share)     # they are in no order, so any part will do


## Rows of seats drawn on upright strips: the picture says where each seat is.
func _read_rows(mi: MeshInstance3D) -> void:
	var xf := mi.global_transform
	var a := mi.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for t in range(0, ix.size(), 3):
		var a0 := uv[ix[t]]
		var a1 := uv[ix[t + 1]]
		var a2 := uv[ix[t + 2]]
		var low := minf(a0.y, minf(a1.y, a2.y))
		var high := maxf(a0.y, maxf(a1.y, a2.y))
		var turn := floorf((low + high) * 0.5)
		if high - low > 0.06:
			continue
		var height := INF
		for h in circuit.spec.seat_heights:
			if h + turn > low and h + turn < high:
				height = h + turn
		if height == INF:
			continue
		var e1 := a1 - a0
		var e2 := a2 - a0
		var area := e1.cross(e2)
		if absf(area) < 1e-9:
			continue
		var p0 := xf * v[ix[t]]
		var p1 := xf * v[ix[t + 1]]
		var p2 := xf * v[ix[t + 2]]
		var out := (p1 - p0).cross(p2 - p0)
		out.y = 0.0
		if out.length() < 0.0001:
			continue
		out = out.normalized()
		var road := _road_near(p0) - p0
		if out.dot(road) < 0.0:
			out = -out                     # they watch the road
		var facing := Basis.looking_at(out, Vector3.UP)
		var from := ceili(minf(a0.x, minf(a1.x, a2.x)) * SEATS_PER_STRIP - 0.5)
		var to := floori(maxf(a0.x, maxf(a1.x, a2.x)) * SEATS_PER_STRIP - 0.5)
		for k in range(from, to + 1):
			var d := Vector2((k + 0.5) / SEATS_PER_STRIP, height) - a0
			var s := d.cross(e2) / area
			var r := e1.cross(d) / area
			if s >= 0.0 and r >= 0.0 and s + r <= 1.0:
				_take(Transform3D(facing, p0 + (p1 - p0) * s + (p2 - p0) * r + out * 0.14 + Vector3.DOWN * 0.2))


## A stand that is one slope in the model: rows are laid across it, everyone looks downhill.
func _read_slope(mi: MeshInstance3D) -> void:
	var xf := mi.global_transform
	var a := mi.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for t in range(0, ix.size(), 3):
		var p0 := xf * v[ix[t]]
		var p1 := xf * v[ix[t + 1]]
		var p2 := xf * v[ix[t + 2]]
		var up := (p1 - p0).cross(p2 - p0).normalized()
		if up.y < 0.0:
			up = -up
		if up.y > 0.97 or up.y < 0.75:     # a walkway or a wall
			continue
		var down := Vector3(up.x, 0.0, up.z).normalized()
		var along := down.cross(Vector3.UP)
		var facing := Basis.looking_at(down, Vector3.UP)
		var q0 := Vector2(p0.dot(along), p0.dot(down))
		var q1 := Vector2(p1.dot(along), p1.dot(down))
		var q2 := Vector2(p2.dot(along), p2.dot(down))
		var e1 := q1 - q0
		var e2 := q2 - q0
		var area := e1.cross(e2)
		if absf(area) < 0.01:
			continue
		for row in range(ceili(minf(q0.y, minf(q1.y, q2.y)) / ROW), floori(maxf(q0.y, maxf(q1.y, q2.y)) / ROW) + 1):
			# Only where this row crosses the triangle
			var x0 := INF
			var x1 := -INF
			for side: Array in [[q0, q1], [q1, q2], [q2, q0]]:
				var s: Vector2 = side[0]
				var e: Vector2 = side[1]
				if (s.y - row * ROW) * (e.y - row * ROW) <= 0.0 and s.y != e.y:
					var x := lerpf(s.x, e.x, (row * ROW - s.y) / (e.y - s.y))
					x0 = minf(x0, x)
					x1 = maxf(x1, x)
			if x0 > x1:
				continue
			for k in range(ceili(x0 / SEAT), floori(x1 / SEAT) + 1):
				var d := Vector2(k * SEAT, row * ROW) - q0
				_take(Transform3D(facing, p0 + (p1 - p0) * (d.cross(e2) / area) + (p2 - p0) * (e1.cross(d) / area) + Vector3.UP * 0.4))


## A stand with its seats modelled (Spa's main stand): the flat tops of the benches and seats, people facing the road.
func _read_benches(mi: MeshInstance3D) -> void:
	var xf := mi.global_transform
	var a := mi.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for t in range(0, ix.size(), 3):
		var p: Array[Vector3] = [xf * v[ix[t]], xf * v[ix[t + 1]], xf * v[ix[t + 2]]]
		var up := (p[1] - p[0]).cross(p[2] - p[0])
		if up.length() < 0.0001 or absf(up.normalized().y) < 0.97:
			continue
		# The edges from long to short. A bench is a long thin strip cut in two along its diagonal: its second
		# edge is a long side. A seat is small, and both its halves share the diagonal, so its middle counts once.
		var edges := [[p[0], p[1]], [p[1], p[2]], [p[2], p[0]]]
		edges.sort_custom(func(m: Array, n: Array) -> bool: return (m[0] as Vector3).distance_to(m[1]) > (n[0] as Vector3).distance_to(n[1]))
		var y := (p[0].y + p[1].y + p[2].y) / 3.0
		var road := _road_near(p[0])
		if (edges[1][0] as Vector3).distance_to(edges[1][1]) < 1.5:
			if up.length() * 0.5 > 0.03 and up.length() * 0.5 < 0.15:
				var mid: Vector3 = ((edges[0][0] as Vector3) + (edges[0][1] as Vector3)) * 0.5
				_take(Transform3D(Basis.looking_at(_towards(road - mid), Vector3.UP), mid + Vector3.UP * 0.03))
			continue
		var along: Vector3 = (edges[1][1] as Vector3) - (edges[1][0] as Vector3)
		along.y = 0.0
		along = along.normalized()
		var across := along.cross(Vector3.UP)
		var lo := INF
		var hi := -INF
		for q: Vector3 in p:
			lo = minf(lo, q.dot(across))
			hi = maxf(hi, q.dot(across))
		var middle := (lo + hi) * 0.5
		# Where the middle of the bench crosses this half of it
		var x0 := INF
		var x1 := -INF
		for e: Array in edges:
			var s: Vector3 = e[0]
			var f: Vector3 = e[1]
			var ds := s.dot(across) - middle
			var df := f.dot(across) - middle
			if ds * df <= 0.0 and ds != df:
				var x := lerpf(s.dot(along), f.dot(along), ds / (ds - df))
				x0 = minf(x0, x)
				x1 = maxf(x1, x)
		var facing := Basis.looking_at(across if (road - p[0]).dot(across) > 0.0 else -across, Vector3.UP)
		for k in range(ceili(x0 / SEAT), floori(x1 / SEAT) + 1):
			_take(Transform3D(facing, along * (k * SEAT) + across * middle + Vector3.UP * (y + 0.03)))


static func _towards(d: Vector3) -> Vector3:
	d.y = 0.0
	return d.normalized() if d.length() > 0.01 else Vector3.FORWARD


## The road beside a stand. One answer serves all seats within 20 m, as looking through the whole lap takes time.
func _road_near(pos: Vector3) -> Vector3:
	var key := Vector2i(floori(pos.x / 20.0), floori(pos.z / 20.0))
	if not _roads.has(key):
		_roads[key] = circuit.line_points()[circuit.nearest_index(pos)]
	return _roads[key]


func _take(seat: Transform3D) -> void:
	_seats[Vector3i((seat.origin / 0.3).round())] = seat


## Chooses who comes, and draws them in blocks.
func _fill() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var groups := FastNoiseLite.new()
	groups.seed = 5
	groups.frequency = 0.06
	var here: Array[Transform3D] = []
	for seat: Transform3D in _seats.values():
		var n := clampf(groups.get_noise_3dv(seat.origin) * 1.6 + 0.5, 0.0, 1.0)
		if rng.randf() < lerpf(full, full * 2.0 * n, bunched):
			here.append(seat)
	var keep := minf(1.0, float(at_most) / maxf(here.size(), 1.0))
	var blocks := {}
	for seat in here:
		if rng.randf() > keep:
			continue
		var key := Vector2i(floori(seat.origin.x / BLOCK), floori(seat.origin.z / BLOCK))
		if not blocks.has(key):
			blocks[key] = []
		blocks[key].append(seat)
	_material = ShaderMaterial.new()
	_material.shader = load("res://shaders/figure.gdshader")
	var close := Figure.seated()
	var flat := Figure.seated_far()
	for key: Vector2i in blocks:
		var people: Array = blocks[key]
		for i in range(people.size() - 1, 0, -1):      # no order, see thin_out
			var k := rng.randi_range(0, i)
			var other: Transform3D = people[k]
			people[k] = people[i]
			people[i] = other
		# Everything is told from the middle of the block, as that is what the distance is measured to
		var middle := Vector3.ZERO
		for p: Transform3D in people:
			middle += p.origin / people.size()
		var data := PackedFloat32Array()
		data.resize(people.size() * 20)
		for i in people.size():
			var p: Transform3D = people[i]
			var b := p.basis.rotated(Vector3.UP, rng.randf_range(-0.35, 0.35)).scaled(Vector3.ONE * rng.randf_range(0.9, 1.08))
			var o := p.origin - middle
			var wear: Color = (bright_clothes if rng.randf() < bright else clothes).pick_random()
			var light := rng.randf_range(0.8, 1.15)
			var row := [b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z,
					wear.r * light, wear.g * light, wear.b * light, 1.0, rng.randf(), rng.randf() * rng.randf(), rng.randf(), rng.randf()]
			for k in 20:
				data[i * 20 + k] = row[k]
		places.append(Vector4(middle.x, middle.y, middle.z, people.size()))
		_draw(close, people.size(), data, middle, 0.0, near)
		_draw(flat, people.size(), data, middle, near, far)


func _draw(mesh: Mesh, count: int, data: PackedFloat32Array, at: Vector3, from: float, to: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	mm.buffer = data
	_groups.append(mm)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _material
	mmi.position = at
	mmi.visibility_range_begin = from
	mmi.visibility_range_end = to
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(mmi)
