class_name LapPanel
extends Control
## Lap, best and last time, top right. Set `circuit` (test_track.gd does).
## Drawing numbers are pixels of the 1672x941 design, scaled like the other HUD parts.

@export var circuit: Circuit
@export var scale_factor := 648.0 / 941.0

const FONT_PATH := "res://fonts/Saira-Italic.ttf"
const W := 245.0

var _med: Font
var _bold: Font


func _ready() -> void:
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -W * scale_factor
	offset_right = 0.0
	offset_top = 0.0
	offset_bottom = 200.0 * scale_factor
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_med = _weight(500)
	_bold = _weight(700)


func _weight(w: int) -> Font:
	var f := FontVariation.new()
	f.base_font = load(FONT_PATH)
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): w}
	return f


func _process(_delta: float) -> void:
	queue_redraw()


func _slab(y: float, h: float, slant: float, a: float) -> void:
	# Parallelogram fading out to the right edge of the screen.
	var pts := PackedVector2Array([Vector2(slant, y), Vector2(W, y), Vector2(W, y + h), Vector2(0, y + h)])
	var cols := PackedColorArray([Color(0.1, 0.12, 0.16, a), Color(0.1, 0.12, 0.16, a * 0.2), Color(0.1, 0.12, 0.16, a * 0.2), Color(0.1, 0.12, 0.16, a)])
	draw_polygon(pts, cols)


func _draw() -> void:
	if circuit == null:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * scale_factor)
	_slab(30, 80, 22, 0.7)
	draw_string(_med, Vector2(52, 58), "LAP", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1, 0.85))
	draw_string(_bold, Vector2(62, 102), str(circuit.lap), HORIZONTAL_ALIGNMENT_LEFT, -1, 58)
	var n := _bold.get_string_size(str(circuit.lap), HORIZONTAL_ALIGNMENT_LEFT, -1, 58).x
	draw_string(_med, Vector2(70 + n, 102), "/ –", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(1, 1, 1, 0.8))
	_row(125, "BEST", circuit.best_time, circuit.best_time >= 0.0 and circuit.best_time == circuit.last_time)
	_row(155, "LAST", circuit.last_time, false)
	if circuit.running:
		draw_string(_bold, Vector2(40, 218), Circuit.format_time(circuit.lap_time), HORIZONTAL_ALIGNMENT_LEFT, -1, 32)


func _row(y: float, label: String, t: float, highlight: bool) -> void:
	_slab(y, 27, 10, 0.5)
	draw_string(_med, Vector2(26, y + 21), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color(1, 1, 1, 0.9))
	var c := Color(0.55, 1.0, 0.6) if highlight else Color.WHITE
	draw_string(_med, Vector2(96, y + 21), Circuit.format_time(t), HORIZONTAL_ALIGNMENT_LEFT, -1, 21, c)
