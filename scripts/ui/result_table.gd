class_name ResultTable
extends Control
## The results screen. Alone: one line per lap, the fastest in yellow, the total below.
## Against opponents: the order of the race, your line lit with a yellow edge.

const ROW := 28.0
const W := 330.0
const W_CARS := 470.0            ## with a column for the cars, when they are not all the same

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
	size = Vector2(W, (_times.size() + (2 if penalty > 0.0 else 1)) * ROW + 14.0)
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
func show_rows(rows: Array, plate := false) -> void:
	_order = rows
	_plate = plate
	_mixed = plate or _order.any(func(row: Array) -> bool: return row[3] != _order[0][3])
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
	var name_font := UiStyle.font(500)
	var plain := UiStyle.font(400)
	draw_line(Vector2(0, 0), Vector2(size.x, 0), UiStyle.dim(0.13), 1.0)
	if not _order.is_empty():
		if _plate:
			draw_rect(Rect2(Vector2.ZERO, size), UiStyle.slab(0.3))
		for i in _order.size():
			var y := i * ROW
			var me: bool = _order[i][2]
			if me:
				for k in 10:              # a soft light from the left
					draw_rect(Rect2(size.x * k / 10.0, y, size.x / 10.0 + 1.0, ROW), UiStyle.dim(0.13 * (1.0 - k / 10.0)))
				draw_rect(Rect2(0, y, 2.5, ROW), UiStyle.YELLOW)
			draw_line(Vector2(0, y + ROW - 0.5), Vector2(size.x, y + ROW - 0.5), UiStyle.dim(0.12), 1.0)
			var a := 1.0 if me else 0.8
			UiStyle.text(self, name_font, Vector2(12, y + 19), str(i + 1), 14, UiStyle.dim(a if me else 0.6), HORIZONTAL_ALIGNMENT_RIGHT, 16)
			UiStyle.text(self, name_font, Vector2(42, y + 19), _order[i][0], 14, UiStyle.dim(a))
			if _mixed:
				UiStyle.text(self, plain, Vector2(160, y + 19), _order[i][3], 11, UiStyle.dim(0.8 if me else 0.55))
			UiStyle.text(self, name_font, Vector2(size.x - 170.0, y + 19), _order[i][1], 14, UiStyle.dim(a), HORIZONTAL_ALIGNMENT_RIGHT, 158.0)
		return
	var best: float = _times.min() if not _times.is_empty() else -1.0
	for i in _times.size():
		var fast := _times.size() > 1 and _times[i] == best
		_line(i * ROW, "LAP %d" % (i + 1), Circuit.format_time(_times[i]), UiStyle.YELLOW if fast else UiStyle.WHITE)
	var y := _times.size() * ROW
	if _penalty > 0.0:
		_line(y, "TRACK LIMITS", "+%d s" % roundi(_penalty), UiStyle.RED_LIT)
		y += ROW
	UiStyle.text(self, UiStyle.label_font(), Vector2(12, y + 24), "TOTAL", 8, UiStyle.dim(0.9))
	UiStyle.text(self, UiStyle.font(600), Vector2(120, y + 26), Circuit.format_time(_total), 19, UiStyle.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, W - 132.0)


func _line(y: float, label: String, value: String, colour: Color) -> void:
	draw_line(Vector2(0, y + ROW - 0.5), Vector2(W, y + ROW - 0.5), UiStyle.dim(0.12), 1.0)
	UiStyle.text(self, UiStyle.label_font(), Vector2(12, y + 18), label, 8, UiStyle.dim(0.7))
	UiStyle.text(self, UiStyle.font(500), Vector2(120, y + 19), value, 15, colour, HORIZONTAL_ALIGNMENT_RIGHT, W - 132.0)
