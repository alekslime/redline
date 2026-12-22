class_name Minimap
extends Control
## Track outline with an arrow for the car, bottom left. Set `circuit` and `car` (test_track.gd does).
## North is up. Drawing numbers are pixels of the 1672x941 design.

@export var circuit: Circuit
@export var car: Car
@export var rivals: Rivals
@export var scale_factor := 648.0 / 941.0

const BOX := Vector2(220.0, 230.0)

var _pts := PackedVector2Array()
var _min := Vector2.ZERO
var _k := 1.0
var _off := Vector2.ZERO


func _ready() -> void:
	set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	var m := Vector2(40.0, 60.0) * scale_factor
	offset_left = m.x
	offset_right = m.x + BOX.x * scale_factor
	offset_bottom = -m.y
	offset_top = -m.y - BOX.y * scale_factor
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if circuit:
		_build()


func _build() -> void:
	var pts3 := circuit.line_points()
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	for p in pts3:
		lo = lo.min(Vector2(p.x, p.z))
		hi = hi.max(Vector2(p.x, p.z))
	var size := hi - lo
	_k = minf((BOX.x - 24.0) / size.x, (BOX.y - 24.0) / size.y)
	_off = (BOX - size * _k) * 0.5
	_min = lo
	for p in pts3:
		_pts.append(_map(Vector3(p.x, 0.0, p.z)))
	var road := Control.new()
	road.show_behind_parent = true
	road.mouse_filter = Control.MOUSE_FILTER_IGNORE
	road.draw.connect(_draw_road.bind(road))
	add_child(road)


func _map(p: Vector3) -> Vector2:
	return (Vector2(p.x, p.z) - _min) * _k + _off


## The road never changes, so it is drawn once, on a layer below the cars.
func _draw_road(on: Control) -> void:
	on.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * scale_factor)
	var loop := _pts.duplicate()
	loop.append(_pts[0])
	on.draw_polyline(loop, UiStyle.slab(0.6), 9.0, true)
	on.draw_polyline(loop, UiStyle.dim(0.95), 4.0, true)
	on.draw_circle(_pts[0], 5.0, Color.WHITE)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if car == null or _pts.size() < 2:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * scale_factor)
	if rivals:
		for r in rivals.field:
			if r.car != car:                  # in split screen the other player is a dot too
				draw_circle(_map(r.car.global_position), 7.0, UiStyle.BLACK, true, -1.0, true)
				draw_circle(_map(r.car.global_position), 5.0, Color.WHITE, true, -1.0, true)
	var f := -car.global_transform.basis.z
	var a := atan2(f.z, f.x)
	var c := _map(car.global_position)
	draw_set_transform(c * scale_factor, a, Vector2.ONE * scale_factor)
	var arrow := PackedVector2Array([Vector2(15, 0), Vector2(-10, -10), Vector2(-5, 0), Vector2(-10, 10)])
	draw_colored_polygon(arrow, UiStyle.RED_LIT)
	arrow.append(arrow[0])
	draw_polyline(arrow, Color.WHITE, 2.0, true)
