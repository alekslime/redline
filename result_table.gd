class_name ResultTable
extends Control
## The lap times on the results screen: one line per lap, the fastest in red, the total below.

const ROW := 26.0
const W := 330.0

var _times: Array[float] = []
var _total := 0.0


func show_times(lap_times: Array[float], total: float) -> void:
	_times = lap_times
	_total = total
	size = Vector2(W, (_times.size() + 1) * ROW + 10.0)
	queue_redraw()


func _draw() -> void:
	var best: float = _times.min() if not _times.is_empty() else -1.0
	for i in _times.size():
		var fast := _times.size() > 1 and _times[i] == best
		_line(i * ROW, "LAP %d" % (i + 1), _times[i], UiStyle.RED if fast else UiStyle.dim(0.05 if i % 2 == 0 else 0.0), UiStyle.font(500, true))
	var y := _times.size() * ROW + 6.0
	draw_line(Vector2(0, y - 3.0), Vector2(W, y - 3.0), UiStyle.dim(0.35), 1.0)
	_line(y, "TOTAL", _total, UiStyle.dim(0.0), UiStyle.font(700, true))


func _line(y: float, label: String, t: float, back: Color, font: Font) -> void:
	draw_rect(Rect2(0, y, W, ROW - 1.0), back)
	draw_string(font, Vector2(12, y + 19), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UiStyle.dim(0.8))
	draw_string(font, Vector2(120, y + 19), Circuit.format_time(t), HORIZONTAL_ALIGNMENT_RIGHT, W - 134.0, 17)
