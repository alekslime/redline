class_name MenuCard
extends Button
## A picture card (conditions) or a colour card (paint). White text on black, red edge when focused.

var caption := ""
var picture: Texture2D
var swatch := Color.BLACK
var go := false              ## the one that starts the race: all red, with an arrow
var lit := false             ## shown bright without the focus
var marked := false          ## the current choice of a row that does not have the focus

var _glow := 0.0


func _init(text_caption: String, box: Vector2) -> void:
	caption = text_caption
	custom_minimum_size = box
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for state in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	mouse_entered.connect(grab_focus)


func _process(delta: float) -> void:
	_glow = lerpf(_glow, 1.0 if has_focus() else 0.0, 1.0 - exp(-14.0 * delta))
	queue_redraw()


func _draw() -> void:
	# The chosen card rises a little
	var r := Rect2(Vector2(0, 8.0 - 8.0 * _glow), size - Vector2(0, 8))
	var foot := 36.0       # a card no taller than this is only the name
	var top := Rect2(r.position, Vector2(r.size.x, r.size.y - foot))
	if top.size.y < 1.0:
		pass
	elif picture:
		# Fill the space without stretching the picture
		var ps := picture.get_size()
		var k := minf(ps.x / top.size.x, ps.y / top.size.y)
		var cut := top.size * k
		draw_texture_rect_region(picture, top, Rect2((ps - cut) * 0.5, cut), Color.WHITE.darkened(0.0 if lit else 0.45 * (1.0 - _glow)))
	elif go:
		draw_rect(top, UiStyle.RED.darkened(0.35 * (1.0 - _glow)))
		var mid := top.get_center()
		draw_colored_polygon(PackedVector2Array([mid + Vector2(-16, -24), mid + Vector2(24, 0), mid + Vector2(-16, 24)]), UiStyle.WHITE)
	else:
		draw_rect(top, swatch)
		draw_rect(top, UiStyle.dim(0.12 + 0.2 * _glow), false, 1.0)
	var bottom := Rect2(r.position + Vector2(0, r.size.y - foot), Vector2(r.size.x, foot))
	draw_rect(bottom, UiStyle.slab(0.82).lerp(UiStyle.RED, _glow))
	if marked:
		draw_rect(Rect2(bottom.position, Vector2(3, foot)), UiStyle.RED)
	# A long name gets smaller letters rather than being cut off
	var font := UiStyle.font(600, true)
	var letters := 17
	while letters > 11 and font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x > r.size.x - 18.0:
		letters -= 1
	draw_string(font, bottom.position + Vector2(12, 24), caption, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 14.0, letters, UiStyle.dim(1.0 if marked else 0.7 + 0.3 * _glow))
