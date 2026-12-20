class_name MedalPanel
extends Control
## The three medal times and your best lap, on the time trial screen.

const H := 96.0
const COLUMN := 172.0

var _times: Array[float] = []
var _best := -1.0


func show_for(track: TrackSpec, car_path: String, road: String) -> void:
	_times = LapTargets.times(track, car_path, road)
	_best = LapRecords.read(LapRecords.key(track, car_path, road)).get("time", -1.0)
	custom_minimum_size = Vector2(COLUMN * 4.0, H)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(0, 0, COLUMN * 4.0, H), UiStyle.slab(0.72))
	var won := LapTargets.medal(_best, _times)
	for i in _times.size():
		var x := i * COLUMN
		_medal(Vector2(x + 30.0, H * 0.5), i, won >= 0 and i >= won)
		draw_string(UiStyle.font(600, true), Vector2(x + 56.0, 40.0), LapTargets.NAMES[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UiStyle.dim(0.7))
		draw_string(UiStyle.font(600, true), Vector2(x + 56.0, 64.0), Circuit.format_time(_times[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, 19)
	var at := COLUMN * 3.0
	draw_rect(Rect2(at, 0.0, 3.0, H), UiStyle.RED)
	draw_string(UiStyle.font(600, true), Vector2(at + 20.0, 40.0), "Your best", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UiStyle.dim(0.7))
	draw_string(UiStyle.font(700, true), Vector2(at + 20.0, 64.0), Circuit.format_time(_best), HORIZONTAL_ALIGNMENT_LEFT, -1, 19)


## Filled when it is won, only a ring when it is not.
func _medal(at: Vector2, i: int, won: bool) -> void:
	var metal: Color = LapTargets.METALS[i]
	if won:
		draw_circle(at, 13.0, metal, true, -1.0, true)
		draw_arc(at, 9.0, 0.0, TAU, 32, metal.darkened(0.35), 1.5, true)
	else:
		draw_arc(at, 12.0, 0.0, TAU, 32, Color(metal, 0.45), 2.0, true)
