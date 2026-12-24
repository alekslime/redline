class_name ResultTable
extends Control
## The results screen. Alone: one line per lap, the fastest in red, the total below.
## Against opponents: the order of the race, your line in red.

const ROW := 26.0
const W := 330.0
const W_CARS := 540.0            ## with a column for the cars, when they are not all the same

var _times: Array[float] = []
var _total := 0.0
var _penalty := 0.0              # seconds for track limits, already in _total
var _mixed := false
var _plate := false              # dark behind the rows, where the screen is not dark itself
var _order: Array = []           # [name, time or gap, is it you, car]


func show_times(lap_times: Array[float], total: float, penalty := 0.0) -> void:
	_order = []
	_times = lap_times
	_total = total
	_penalty = penalty
	size = Vector2(W, (_times.size() + (2 if penalty > 0.0 else 1)) * ROW + 10.0)
	queue_redraw()


func show_order(rivals: Rivals, limits: TrackLimits = null) -> void:
	_order = []
	_plate = false
	var first := rivals.order[0]
	for r in rivals.order:
		var t := Circuit.format_time(r.finish_time)
		if r != first:
			t = "+%.2f" % rivals.seconds_between(first, r)
		var name := r.name
		if limits and r.is_you() and limits.penalty_of(r.car) > 0.0:
			name += "  +%d s" % roundi(limits.penalty_of(r.car))       # already in the time
		_order.append([name, t, r.is_you(), r.car.spec.label])
	_mixed = _order.any(func(row: Array) -> bool: return row[3] != _order[0][3])
	size = Vector2(W_CARS if _mixed else W, _order.size() * ROW + 4.0)
	queue_redraw()


## Any order of drivers: rows of [name, time or gap, is it you, car]. The qualifying screen uses it.
func show_rows(rows: Array) -> void:
	_order = rows
	_plate = false
	_mixed = _order.any(func(row: Array) -> bool: return row[3] != _order[0][3])
	size = Vector2(W_CARS if _mixed else W, _order.size() * ROW + 4.0)
	queue_redraw()


## The table of the championship; see Championship.table().
func show_points(rows: Array) -> void:
	_order = rows.map(func(r: Array) -> Array: return [r[0], "%d" % r[1], r[3], "+%d" % r[2]])
	_mixed = true
	_plate = true
	size = Vector2(W_CARS, _order.size() * ROW + 4.0)
	queue_redraw()


func _draw() -> void:
	if not _order.is_empty():
		if _plate:
			draw_rect(Rect2(Vector2.ZERO, size), UiStyle.slab(0.6))
		for i in _order.size():
			var y := i * ROW
			draw_rect(Rect2(0, y, size.x, ROW - 1.0), UiStyle.RED if _order[i][2] else UiStyle.dim(0.05 if i % 2 == 0 else 0.0))
			draw_string(UiStyle.font(500, true), Vector2(8, y + 19), str(i + 1), HORIZONTAL_ALIGNMENT_RIGHT, 22, 17, UiStyle.dim(0.7))
			draw_string(UiStyle.font(600, true), Vector2(46, y + 19), _order[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 17)
			draw_string(UiStyle.font(500, true), Vector2(size.x - 170.0, y + 19), _order[i][1], HORIZONTAL_ALIGNMENT_RIGHT, 156.0, 17)
			if _mixed:
				draw_string(UiStyle.font(500, true), Vector2(180, y + 19), _order[i][3], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UiStyle.dim(0.75))
		return
	var best: float = _times.min() if not _times.is_empty() else -1.0
	for i in _times.size():
		var fast := _times.size() > 1 and _times[i] == best
		_line(i * ROW, "LAP %d" % (i + 1), _times[i], UiStyle.RED if fast else UiStyle.dim(0.05 if i % 2 == 0 else 0.0), UiStyle.font(500, true))
	var y := _times.size() * ROW + 6.0
	draw_line(Vector2(0, y - 3.0), Vector2(W, y - 3.0), UiStyle.dim(0.35), 1.0)
	if _penalty > 0.0:
		draw_rect(Rect2(0, y, W, ROW - 1.0), UiStyle.dim(0.0))
		draw_string(UiStyle.font(500, true), Vector2(12, y + 19), "TRACK LIMITS", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UiStyle.dim(0.8))
		draw_string(UiStyle.font(500, true), Vector2(120, y + 19), "+%d s" % roundi(_penalty), HORIZONTAL_ALIGNMENT_RIGHT, W - 134.0, 17)
		y += ROW
	_line(y, "TOTAL", _total, UiStyle.dim(0.0), UiStyle.font(700, true))


func _line(y: float, label: String, t: float, back: Color, font: Font) -> void:
	draw_rect(Rect2(0, y, W, ROW - 1.0), back)
	draw_string(font, Vector2(12, y + 19), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UiStyle.dim(0.8))
	draw_string(font, Vector2(120, y + 19), Circuit.format_time(t), HORIZONTAL_ALIGNMENT_RIGHT, W - 134.0, 17)
