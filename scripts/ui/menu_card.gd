class_name MenuCard
extends Button
## A picture card (conditions) or a colour card (paint). White text on black, red edge when focused.

var caption := ""
var picture: Texture2D
var swatch := Color.BLACK
var go := false              ## the one that starts the race: all red, with an arrow
var lit := false             ## shown bright without the focus
var marked := false          ## the current choice of a row that does not have the focus

const MARGIN := 64.0          ## of every menu, to the edges of the screen

var _glow := 0.0


func _init(text_caption: String, box: Vector2) -> void:
	caption = text_caption
	custom_minimum_size = box
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for state in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	mouse_entered.connect(grab_focus)


## A row of cards along the bottom of `parent`, `up` pixels above the lowest place.
static func row(parent: Control, height: float, up := 0.0) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	box.anchor_right = 1.0
	box.offset_left = MARGIN
	box.offset_right = -MARGIN
	box.offset_top = -72.0 - height - up
	box.offset_bottom = -72.0 - up
	parent.add_child(box)
	return box


## One that keeps its own width instead of sharing the row.
static func small(text: String, width: float) -> MenuCard:
	var c := MenuCard.new(text, Vector2(width, 44))
	c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return c


func _process(delta: float) -> void:
	if not is_visible_in_tree():          # most cards are on screens that are closed, all through the race
		return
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
