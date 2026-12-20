class_name Notice
extends Label
## A word at the top of the screen that fades by itself (the name of the camera).

var _tween: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	offset_top = 30.0
	add_theme_font_override("font", UiStyle.font(600, true))
	add_theme_font_size_override("font_size", 20)
	add_theme_color_override("font_color", UiStyle.WHITE)
	var s := StyleBoxFlat.new()
	s.bg_color = UiStyle.slab(0.68)
	s.skew = Vector2(UiStyle.SLANT, 0.0)
	s.content_margin_left = 22.0
	s.content_margin_right = 22.0
	s.content_margin_top = 2.0
	s.content_margin_bottom = 2.0
	s.border_width_left = 4
	s.border_color = UiStyle.RED_LIT
	add_theme_stylebox_override("normal", s)
	modulate.a = 0.0


func say(words: String) -> void:
	text = words.to_upper()
	if _tween:
		_tween.kill()
	modulate.a = 1.0
	_tween = create_tween()
	_tween.tween_interval(1.1)
	_tween.tween_property(self, "modulate:a", 0.0, 0.4)
