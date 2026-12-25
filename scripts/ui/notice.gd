class_name Notice
extends Label
## A line at the top centre of the screen that fades by itself: the name of the camera, a medal, a track limits
## warning. Spaced capitals with a soft shadow; warnings get a red dot in front.

var _tween: Tween
var _warn := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	offset_top = 22.0
	add_theme_font_override("font", UiStyle.font(500, false, 3))
	add_theme_font_size_override("font_size", 15)
	add_theme_color_override("font_color", UiStyle.WHITE)
	add_theme_color_override("font_shadow_color", UiStyle.SHADOW)
	add_theme_constant_override("shadow_offset_y", 1)
	add_theme_constant_override("shadow_offset_x", 0)
	var s := StyleBoxEmpty.new()
	s.content_margin_left = 18.0
	add_theme_stylebox_override("normal", s)
	modulate.a = 0.0


## "Track limits: warning 1 of 2" is shown as TRACK LIMITS  ·  WARNING 1 OF 2.
func say(words: String) -> void:
	_warn = words.to_lower().begins_with("track limits") or words.to_lower().ends_with("has left")
	text = words.to_upper().replace(": ", "   ·   ")
	queue_redraw()
	if _tween:
		_tween.kill()
	modulate.a = 1.0
	_tween = create_tween()
	_tween.tween_interval(1.6 if _warn else 1.1)
	_tween.tween_property(self, "modulate:a", 0.0, 0.4)


func _draw() -> void:
	if _warn:
		draw_circle(Vector2(5.0, size.y * 0.5), 3.5, UiStyle.RED_LIT, true, -1.0, true)
