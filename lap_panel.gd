class_name LapPanel
extends Control
## Lap number, running time, best and last time, top right. Set `circuit` (test_track.gd does).
## Drawing numbers are pixels of the 1672x941 design, scaled like the other HUD parts.

@export var circuit: Circuit
@export var ghost: GhostCar
@export var scale_factor := 648.0 / 941.0

const W := 270.0

var _shown_gap := 0.0
var _med: Font
var _bold: Font


func _ready() -> void:
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	offset_left = (-W - 40.0) * scale_factor
	offset_right = -40.0 * scale_factor
	offset_top = 36.0 * scale_factor
	offset_bottom = 240.0 * scale_factor
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_med = UiStyle.font(500, true)
	_bold = UiStyle.font(700, true)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if circuit == null:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * scale_factor)
	draw_colored_polygon(UiStyle.slanted(Rect2(0, 0, W, 72)), UiStyle.slab(0.68))
	draw_colored_polygon(UiStyle.slanted(Rect2(0, 0, 22, 72)), UiStyle.RED)
	draw_string(_med, Vector2(40, 30), ("LAP %d / %d" % [mini(circuit.lap, circuit.laps), circuit.laps]) if circuit.laps > 0 else "LAP %d" % circuit.lap, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, UiStyle.dim(0.75))
	var now := Circuit.format_time(circuit.lap_time if circuit.running else -1.0)
	draw_string(_bold, Vector2(36, 61), now, HORIZONTAL_ALIGNMENT_LEFT, -1, 34)
	var fresh := circuit.best_time >= 0.0 and circuit.best_time == circuit.last_time
	_row(78, "BEST", circuit.best_time, fresh)
	_row(112, "LAST", circuit.last_time, false)
	if ghost and ghost.gap_known:
		_gap_row(146)


## Time behind (+, with a red mark) or ahead (-) of the best lap, at this place on the track.
func _gap_row(y: float) -> void:
	_shown_gap = lerpf(_shown_gap, ghost.gap, 0.2)      # or the last digits are only a flicker
	draw_colored_polygon(UiStyle.slanted(Rect2(0, y, W, 30)), UiStyle.slab(0.55))
	if _shown_gap > 0.005:
		draw_colored_polygon(UiStyle.slanted(Rect2(0, y, 13, 30)), UiStyle.RED_LIT)
	draw_string(_med, Vector2(22, y + 22), "GAP", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, UiStyle.dim(0.75))
	draw_string(_med, Vector2(100, y + 22), "%+.2f" % _shown_gap, HORIZONTAL_ALIGNMENT_RIGHT, W - 122.0, 20)


## `highlight` = this time was just set
func _row(y: float, label: String, t: float, highlight: bool) -> void:
	draw_colored_polygon(UiStyle.slanted(Rect2(0, y, W, 30)), UiStyle.RED if highlight else UiStyle.slab(0.55))
	draw_string(_med, Vector2(22, y + 22), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, UiStyle.dim(0.75))
	draw_string(_med, Vector2(100, y + 22), Circuit.format_time(t), HORIZONTAL_ALIGNMENT_RIGHT, W - 122.0, 20)
