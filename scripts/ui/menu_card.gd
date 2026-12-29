class_name MenuCard
extends Button
## A picture with its name below (a car, a look, a round), a round colour (paint), a word (a choice in a row), or the
## start. A thin outline; the one with the focus is outlined in white and underlined in yellow.

var caption := ""
var picture: Texture2D
var swatch := Color.BLACK
var go := false              ## the one that starts the race: all red, with an arrow
var lit := false             ## shown bright without the focus
var marked := false          ## the current choice of a row that does not have the focus
var dark := false            ## dark letters and lines, for the light grey of the car selection
var locked := false          ## not yours yet: dark, with a padlock
var paint := false           ## a paint: a round swatch, no name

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
	var ink := UiStyle.INK if dark else UiStyle.WHITE
	var on := maxf(_glow, 1.0 if marked else 0.0)
	if paint:
		var c := Vector2(size.x * 0.5, size.y * 0.5)
		var r := minf(size.x, size.y) * 0.32
		if _glow > 0.05 or marked:
			UiStyle.ring(self, c, r + 4.5, 1.5, Color(ink, maxf(_glow, 0.55)))
		UiStyle.disc(self, c, r, swatch)
		UiStyle.ring(self, c, r, 1.0, Color(ink, 0.3))
		return
	var font := UiStyle.font(500 if _glow > 0.5 or marked else 400)
	if go:
		var words := caption if caption != "" else "START"
		var w := UiStyle.text_width(UiStyle.font(600, false, 2), words + "  →", 26)
		var at := Vector2(size.x - w, size.y * 0.5 + 9.0)
		UiStyle.text(self, UiStyle.font(600, false, 2), at, words + "  →", 26, Color(ink, 0.75 + 0.25 * _glow))
		draw_rect(Rect2(at.x, at.y + 7.0, w, 2.0), Color(UiStyle.YELLOW, 0.55 + 0.45 * _glow))
		return
	var foot := 22.0       # the name, below
	var top := Rect2(Vector2.ZERO, Vector2(size.x, size.y - foot))
	if size.y <= 46.0:     # a word only
		var w := UiStyle.text_width(font, caption, 14)
		UiStyle.text(self, font, Vector2((size.x - w) * 0.5, size.y * 0.5 + 4.0), caption, 14, Color(ink, 0.55 + 0.45 * on))
		draw_rect(Rect2(0, size.y - 3.0, size.x, 2.0), Color(UiStyle.YELLOW, on) if on > 0.05 else Color(ink, 0.12))
		return
	if picture:
		# Fill the space without stretching the picture
		var ps := picture.get_size()
		var k := minf(ps.x / top.size.x, ps.y / top.size.y)
		var cut := top.size * k
		draw_texture_rect_region(picture, top, Rect2((ps - cut) * 0.5, cut), Color(0.28, 0.28, 0.3) if locked else Color.WHITE.darkened(0.0 if lit else 0.3 * (1.0 - on)))
	else:
		draw_rect(top, swatch)
	draw_rect(top.grow(-0.5), Color(ink, 0.18 + 0.82 * _glow), false, 1.0 + _glow)
	if locked:
		CarWall.draw_lock(self, top.get_center(), 0.6 + 0.4 * on)
	draw_rect(Rect2(0, top.end.y + 3.0, size.x, 2.0), Color(UiStyle.YELLOW, on) if on > 0.05 else Color(ink, 0.12))
	# A long name gets smaller letters rather than being cut off
	var letters := 12
	while letters > 9 and font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x > size.x - 4.0:
		letters -= 1
	UiStyle.text(self, font, Vector2(0, top.end.y + 18.0), caption, letters, Color(ink, 0.6 + 0.4 * on), HORIZONTAL_ALIGNMENT_LEFT, size.x)
