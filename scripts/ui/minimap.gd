class_name Minimap
extends Control
## The circuit as a thin white line, bottom left, with no panel behind it: a yellow dot for you, white dots for the
## others, and the name of the circuit written along its longest straight. Turned a quarter when that fits the box
## better. Set `circuit` and `car` (game.gd does). Drawing numbers are pixels of the 1672x941 design.

@export var circuit: Circuit
@export var car: Car
@export var rivals: Rivals
@export var scale_factor := 648.0 / 941.0

@export var box := Vector2(250.0, 160.0)
@export var anchored := true           ## bottom left of the screen; off where the owner places it (the race screen)
@export var name_size := 13
@export var line_width := 3.0
const STRAIGHT := 4.0            ## how far (map pixels) a straight may bend and still carry the name

var _pts := PackedVector2Array()
var _min := Vector2.ZERO
var _k := 1.0
var _off := Vector2.ZERO
var _turned := false             # a quarter turn: the circuit is taller than wide
var _name := ""
var _name_at := Transform2D()


func _ready() -> void:
	if anchored:
		set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		var m := Vector2(46.0, 50.0) * scale_factor
		offset_left = m.x
		offset_right = m.x + box.x * scale_factor
		offset_bottom = -m.y
		offset_top = -m.y - box.y * scale_factor
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if circuit:
		_build()


func _flat(p: Vector3) -> Vector2:
	return Vector2(-p.z, p.x) if _turned else Vector2(p.x, p.z)


func _build() -> void:
	var pts3 := circuit.line_points()
	var fits := []
	for turned in [false, true]:
		_turned = turned
		var lo := Vector2(1e9, 1e9)
		var hi := -lo
		for p in pts3:
			lo = lo.min(_flat(p))
			hi = hi.max(_flat(p))
		var size := hi - lo
		fits.append([minf((box.x - 30.0) / size.x, (box.y - 30.0) / size.y), turned, lo, size])
	var best: Array = fits[0] if fits[0][0] >= fits[1][0] else fits[1]
	_k = best[0]
	_turned = best[1]
	_min = best[2]
	_off = (box - (best[3] as Vector2) * _k) * 0.5
	for p in pts3:
		_pts.append(_map(p))
	_name = circuit.spec.label.to_upper() if circuit.get("spec") else ""
	_place_name()
	var road := Control.new()
	road.show_behind_parent = true
	road.mouse_filter = Control.MOUSE_FILTER_IGNORE
	road.draw.connect(_draw_road.bind(road))
	add_child(road)


func _map(p: Vector3) -> Vector2:
	return (_flat(p) - _min) * _k + _off


## Finds the longest stretch that stays straight, and puts the name beside it, on the outside of the circuit.
func _place_name() -> void:
	if _name == "" or _pts.size() < 8:
		return
	var step := maxi(1, _pts.size() / 240)
	var p := PackedVector2Array()
	for i in range(0, _pts.size(), step):
		p.append(_pts[i])
	var n := p.size()
	var best := [0.0, 0, 0]
	for i in n:
		var j := i + 2
		while j < i + n:
			var a := p[i]
			var b := p[j % n]
			var ok := true
			for k in range(i + 1, j):
				var d := absf((b - a).normalized().cross(p[k % n] - a)) if a != b else 0.0
				if d > STRAIGHT:
					ok = false
					break
			if not ok:
				break
			if a.distance_to(b) > best[0]:
				best = [a.distance_to(b), i, j % n]
			j += 1
	var a := p[best[1]]
	var b := p[best[2]]
	if a.x > b.x:                        # read from left to right
		var t := a
		a = b
		b = t
	var mid := (a + b) * 0.5
	var along := (b - a).normalized()
	var out := Vector2(-along.y, along.x)
	var centre := Vector2.ZERO
	for q in _pts:
		centre += q
	centre /= _pts.size()
	if out.dot(mid - centre) < 0.0:
		out = -out
	# Letters stand on the side away from the middle; below the line they hang from it
	var shift := name_size * 0.55 if out.y < 0.0 else name_size * 1.3
	_name_at = Transform2D(along.angle(), mid + out * shift)


## The road never changes, so it is drawn once, on a layer below the cars.
func _draw_road(on: Control) -> void:
	on.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * scale_factor)
	var loop := _pts.duplicate()
	loop.append(_pts[0])
	var shade := loop.duplicate()
	for i in shade.size():
		shade[i] += Vector2(0, 1.5)
	on.draw_polyline(shade, Color(UiStyle.SHADOW, 0.45), line_width + 2.0, true)
	on.draw_polyline(loop, UiStyle.dim(0.95), line_width, true)
	# The start line, across the road
	var dir := (_pts[1] - _pts[0]).normalized()
	var across := Vector2(-dir.y, dir.x) * 6.0
	on.draw_line(_pts[0] - across, _pts[0] + across, UiStyle.YELLOW, 3.0, true)
	if _name != "":
		var f := UiStyle.label_font()
		var w := UiStyle.text_width(f, _name, name_size)
		on.draw_set_transform_matrix(Transform2D().scaled(Vector2.ONE * scale_factor) * _name_at)
		UiStyle.text(on, f, Vector2(-w * 0.5, 0.0), _name, name_size, UiStyle.dim(0.9))


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if car == null or _pts.size() < 2:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * scale_factor)
	if rivals:
		for r in rivals.field:
			if r.car != car:                  # in split screen the other player is a dot too
				var at := _map(r.car.global_position)
				draw_circle(at + Vector2(0, 1), 4.5, UiStyle.SHADOW, true, -1.0, true)
				draw_circle(at, 3.5, UiStyle.WHITE, true, -1.0, true)
	var c := _map(car.global_position)
	draw_circle(c + Vector2(0, 1), 8.0, UiStyle.SHADOW, true, -1.0, true)
	draw_circle(c, 7.0, UiStyle.YELLOW, false, 2.0, true)
	draw_circle(c, 3.5, UiStyle.YELLOW, true, -1.0, true)
