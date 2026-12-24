class_name ReplayBar
extends Control
## Along the bottom while a replay plays: how far in it is, how fast, and the keys. Set `replay` (game.gd does).
## Drawing numbers are pixels of the 1672x941 design, scaled like the other HUD parts.

var replay: Replay
@export var scale_factor := 648.0 / 941.0

const H := 64.0
const KEYS := "SPACE pause     ←  →  5 s     ↑  ↓  speed     C camera     B another shot     ESC stop"

var _med: Font
var _bold: Font


func _ready() -> void:
	set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	offset_top = -(H + 30.0) * scale_factor
	offset_bottom = -30.0 * scale_factor
	offset_left = 40.0 * scale_factor
	offset_right = -40.0 * scale_factor
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_med = UiStyle.font(500, true)
	_bold = UiStyle.font(700, true)


func _process(_delta: float) -> void:
	visible = replay != null and replay.playing
	if visible:
		queue_redraw()


func _draw() -> void:
	var w := size.x / scale_factor
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * scale_factor)
	draw_colored_polygon(UiStyle.slanted(Rect2(0, 0, w, H)), UiStyle.slab(0.68))
	draw_colored_polygon(UiStyle.slanted(Rect2(0, 0, 22, H)), UiStyle.RED)
	var length := maxf(replay.end_time() - replay.start_time(), 0.01)
	var now := replay.clock - replay.start_time()
	draw_string(_bold, Vector2(40, 28), "REPLAY", HORIZONTAL_ALIGNMENT_LEFT, -1, 20)
	var state := "PAUSED" if replay.paused else ("%sx" % ("%.2f" % replay.speed).trim_suffix("0").trim_suffix("0").trim_suffix("."))
	draw_string(_med, Vector2(140, 28), "%s / %s     %s" % [Circuit.format_time(now), Circuit.format_time(length), state],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 19, UiStyle.dim(0.85))
	draw_string(_med, Vector2(0, 28), KEYS, HORIZONTAL_ALIGNMENT_RIGHT, w - 30.0, 16, UiStyle.dim(0.6))
	# How far in, as a thin line along the bottom
	var x0 := 40.0
	var full := w - x0 - 30.0
	draw_rect(Rect2(x0, 44, full, 4), UiStyle.dim(0.2))
	draw_rect(Rect2(x0, 44, full * clampf(now / length, 0.0, 1.0), 4), UiStyle.RED_LIT)
