class_name BrakingBoards
extends Node3D
## The boards that count down to a corner: 200, 100, 50. They stand before every corner that needs real braking,
## on the outside of the road. A car that hits one knocks it flat; once everybody has gone it is put up again.
## Set `circuit` (trackside.gd does).

@export var circuit: Circuit

@export_group("Which corners")
@export var metres: Array[int] = [50, 100, 200]     ## before the point where the road starts to turn, nearest first
@export var slower_by := 14.0                       ## m/s a corner must cost to get boards
@export var corner_push := 18.0                     ## m/s² in corners and under braking, to work that out
@export var braking := 9.0
@export var straight := 0.011                      ## a board needs road that bends less than this (1 / radius)

@export_group("The boards")
@export var size := Vector2(1.1, 0.8)
@export var beside := 3.6                           ## metres from the white line, if no barrier is in the way
@export var board_color := Color(0.8, 0.8, 0.78)
@export var band_color := Color(0.42, 0.03, 0.04)
@export var put_up_again := 20.0                    ## seconds

const FOOT := 0.75              ## metres of post below a board on the ground
const BEHIND := 1.5             ## and below one that looks over a barrier

var _boards: Array[Node3D] = []
var _down := {}                 # board -> seconds it has been down


func _ready() -> void:
	var board := _material(board_color)
	var band := _material(band_color)
	var steel := _material(Color(0.16, 0.17, 0.18))
	var ink := _material(Color(0.02, 0.02, 0.02))
	var corners := _corners()
	var n := circuit.line_points().size()
	for k in corners.size():
		# From the corner back, until the road bends or the corner before begins: a countdown has no gaps
		var room := wrapi(corners[k].x - corners[k - 1].y, -n / 2, n / 2) - 4
		var places := {}
		for m in metres:
			var i := _before(corners[k].x, m)
			if posmod(corners[k].x - i, n) > room or absf(circuit.bend(i)) > straight:
				break
			var place := _place(i, -signf(circuit.bend(corners[k].y)))
			if place.is_empty():
				break
			places[m] = place
		if places.size() >= 2:
			for m: int in places:
				_add(m, places[m], board, band, steel, ink)


## Corners that need braking: x = where the road starts to turn, y = the slowest point.
func _corners() -> Array[Vector2i]:
	var line := circuit.line_points()
	var n := line.size()
	var v := PackedFloat32Array()
	v.resize(n)
	for i in n:
		v[i] = minf(sqrt(corner_push / maxf(absf(circuit.bend(i)), 0.0005)), 80.0)
	var limit := v.duplicate()
	for k in 2 * n:
		var i := posmod(-k, n)
		v[i] = minf(v[i], sqrt(v[(i + 1) % n] ** 2 + 2.0 * braking * line[i].distance_to(line[(i + 1) % n])))
	var out: Array[Vector2i] = []
	for i in n:
		if v[i] < limit[i] or v[i] > v[(i + 1) % n] or v[i] >= v[posmod(i - 1, n)]:
			continue
		var from := i
		while v[posmod(from - 1, n)] > v[posmod(from, n)] and i - from < n / 4:
			from -= 1
		if v[posmod(from, n)] - v[i] < slower_by:
			continue
		var turn := i
		while circuit.bend(turn - 1) * signf(circuit.bend(i)) > absf(circuit.bend(i)) * 0.35 and i - turn < 40:
			turn -= 1
		out.append(Vector2i(posmod(turn, n), i))
	return out


func _before(i: int, m: float) -> int:
	var line := circuit.line_points()
	var n := line.size()
	while m > 0.0:
		m -= line[i].distance_to(line[posmod(i - 1, n)])
		i = posmod(i - 1, n)
	return i


## Beside the road, or looking over the barrier if that stands close. Empty = no good spot.
func _place(i: int, side: float) -> Dictionary:
	var p := circuit.line_points()[i]
	var out := circuit.direction(i).cross(Vector3.UP).normalized() * side
	var edge := circuit.room(i).x if side < 0.0 else circuit.room(i).y
	var wall := circuit.wall_beside(p + out * maxf(edge - 0.5, 0.0), out, beside + 2.0)
	var far := edge + beside
	var post := FOOT
	if wall != Vector3.INF:
		var room := Vector2(wall.x - p.x, wall.z - p.z).length()
		if room - edge > 2.2:
			far = room - 1.0
		else:
			far = room + 0.5
			post = BEHIND
	var at := p + out * far
	at.y = circuit.ground_y(at, p.y)
	if post == BEHIND and absf(at.y - p.y) > 0.5:
		at.y = p.y                             # the ray met the barrier itself, or a bank behind it
	if absf(at.y - p.y) > 1.5:
		return {}
	return {at = at, post = post, facing = Basis.looking_at(circuit.direction(i), Vector3.UP)}


func _add(m: int, place: Dictionary, board: Material, band: Material, steel: Material, ink: Material) -> void:
	var b := Node3D.new()
	b.transform = Transform3D(place.facing, place.at)
	b.set_meta(&"hit", place.post == FOOT)
	var post: float = place.post
	_box(b, Vector3(size.x, size.y, 0.04), Vector3(0.0, post + size.y * 0.5, 0.0), board)
	_box(b, Vector3(size.x, 0.09, 0.05), Vector3(0.0, post + 0.045, 0.0), band)
	for x in [-0.38, 0.38]:
		_box(b, Vector3(0.05, post + size.y * 0.8, 0.05), Vector3(x * size.x, (post + size.y * 0.8) * 0.5, -0.05), steel)
	var digits := TextMesh.new()
	digits.text = str(m)
	digits.font = UiStyle.font(800)
	digits.font_size = 48
	digits.pixel_size = 0.0118
	digits.depth = 0.0
	digits.material = ink
	var text := MeshInstance3D.new()
	text.mesh = digits
	text.position = Vector3(0.0, post + size.y * 0.55, 0.03)
	text.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add_child(text)
	for c: GeometryInstance3D in b.get_children():
		c.visibility_range_end = 450.0
	add_child(b)
	_boards.append(b)


func _box(to: Node3D, box_size: Vector3, at: Vector3, mat: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = box_size
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = at
	to.add_child(mi)


func _material(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.7
	return m


func _physics_process(delta: float) -> void:
	var cars := get_tree().get_nodes_in_group(&"cars")
	for b in _boards:
		if _down.has(b):
			_down[b] += delta
			if _down[b] > put_up_again and cars.all(func(c: Car) -> bool: return c.global_position.distance_squared_to(b.position) > 150.0 ** 2):
				_down.erase(b)
				b.basis = Basis.looking_at(-b.get_meta(&"front"), Vector3.UP)
			continue
		if not b.get_meta(&"hit"):
			continue
		for c: Car in cars:
			if c.global_position.distance_squared_to(b.position) < 16.0 and _touches(c, b.position):
				_knock(b, c.linear_velocity)
				break


func _touches(c: Car, at: Vector3) -> bool:
	var p := c.global_transform.affine_inverse() * at
	return absf(p.x) < c.track * 0.5 + 0.55 and absf(p.z) < c.wheelbase * 0.5 + 1.1


## Over it goes, the way the car was driving, and a little further.
func _knock(b: Node3D, speed: Vector3) -> void:
	_down[b] = 0.0
	b.set_meta(&"front", b.basis.z)
	var way := Vector3(speed.x, 0.0, speed.z)
	if way.length() < 0.5:
		way = -b.basis.z
	var axis := Vector3.UP.cross(way.normalized())
	var from := b.basis
	var t := create_tween()
	t.tween_method(func(a: float) -> void: b.basis = Basis(axis, a) * from, 0.0, PI * 0.49, 0.28).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
