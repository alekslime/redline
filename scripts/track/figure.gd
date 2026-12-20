class_name Figure
extends RefCounted
## Small people for beside the track, built from a few boxes: only ever seen from a moving car.
## They look along -z. The texture coordinate of a corner says what it is, figure.gdshader gives it the colour.

const CLOTHES := 0.0
const SKIN := 1.0
const HAIR := 2.0
const TROUSERS := 3.0


## Sitting, with the hips at the origin.
static func seated() -> ArrayMesh:
	var st := _begin()
	_box(st, Vector3(0.0, 0.0, 0.0), Vector2(0.34, 0.2), Vector3(0.0, 0.42, 0.04), Vector2(0.42, 0.21), CLOTHES)
	_box(st, Vector3(0.0, 0.42, 0.04), Vector2(0.42, 0.21), Vector3(0.0, 0.54, 0.04), Vector2(0.2, 0.15), CLOTHES)     # shoulders
	_box(st, Vector3(0.0, 0.54, 0.02), Vector2(0.14, 0.17), Vector3(0.0, 0.68, 0.02), Vector2(0.17, 0.19), SKIN)
	_box(st, Vector3(0.0, 0.68, 0.03), Vector2(0.19, 0.21), Vector3(0.0, 0.79, 0.04), Vector2(0.14, 0.15), HAIR)
	_box(st, Vector3(0.0, -0.06, -0.24), Vector2(0.36, 0.46), Vector3(0.0, 0.1, -0.22), Vector2(0.32, 0.42), TROUSERS)
	return st.commit()


## The same from far away: a body and a head, both flat.
static func seated_far() -> ArrayMesh:
	var st := _begin()
	_card(st, Vector2(0.4, 0.0), 0.58, CLOTHES)
	_card(st, Vector2(0.19, 0.56), 0.8, SKIN)
	return st.commit()


## Standing, with the feet at the origin: a marshal.
static func standing() -> ArrayMesh:
	var st := _begin()
	for x in [-0.1, 0.1]:
		_box(st, Vector3(x, 0.0, 0.0), Vector2(0.14, 0.2), Vector3(x * 0.9, 0.86, 0.0), Vector2(0.18, 0.2), CLOTHES)
	_box(st, Vector3(0.0, 0.84, 0.0), Vector2(0.36, 0.22), Vector3(0.0, 1.45, 0.0), Vector2(0.44, 0.24), CLOTHES)
	for x in [-0.27, 0.27]:
		_box(st, Vector3(x * 1.1, 0.78, -0.04), Vector2(0.1, 0.12), Vector3(x, 1.42, 0.0), Vector2(0.13, 0.15), CLOTHES)
	_box(st, Vector3(0.0, 1.46, 0.0), Vector2(0.14, 0.17), Vector3(0.0, 1.64, 0.0), Vector2(0.17, 0.19), SKIN)
	_box(st, Vector3(0.0, 1.62, 0.0), Vector2(0.2, 0.23), Vector3(0.0, 1.76, 0.0), Vector2(0.15, 0.17), HAIR)
	return st.commit()


static func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


## A box whose bottom and top can differ in place and size (x and z). The bottom is left open.
static func _box(st: SurfaceTool, low: Vector3, low_size: Vector2, high: Vector3, high_size: Vector2, part: float) -> void:
	var b: Array[Vector3] = []
	var t: Array[Vector3] = []
	for k: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
		b.append(low + Vector3(k.x * low_size.x, 0.0, k.y * low_size.y))
		t.append(high + Vector3(k.x * high_size.x, 0.0, k.y * high_size.y))
	for i in 4:
		_quad(st, b[i], b[(i + 1) % 4], t[(i + 1) % 4], t[i], part)
	_quad(st, t[0], t[1], t[2], t[3], part)


static func _card(st: SurfaceTool, from: Vector2, top: float, part: float) -> void:
	var x := from.x * 0.5
	_quad(st, Vector3(-x, from.y, 0), Vector3(x, from.y, 0), Vector3(x, top, 0), Vector3(-x, top, 0), part)


static func _quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, part: float) -> void:
	var normal := (p2 - p0).cross(p1 - p0).normalized()
	for p: Vector3 in [p0, p1, p2, p0, p2, p3]:
		st.set_uv(Vector2(part, 0.0))
		st.set_normal(normal)
		st.add_vertex(p)
