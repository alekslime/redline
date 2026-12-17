class_name MenuList
extends VBoxContainer
## A column of large text buttons. A red slab slides to the one that has the focus.
## The mouse moves the focus too, so there is only ever one highlighted entry.

@export var font_size := 30
@export var row_height := 50.0
@export var row_width := 290.0
@export var slide_speed := 22.0

var marked := -1            ## entry with a small red mark (the open settings page); -1 = none

var _from := Rect2()
var _shown := 0.0


func _ready() -> void:
	add_theme_constant_override("separation", 4)


func _process(delta: float) -> void:
	var f := get_viewport().gui_get_focus_owner()
	var mine := f != null and f.get_parent() == self
	if mine:
		var want := Rect2(f.position, f.size)
		_from = want if _shown < 0.05 else Rect2(_from.position.lerp(want.position, 1.0 - exp(-slide_speed * delta)), want.size)
	_shown = move_toward(_shown, 1.0 if mine else 0.0, delta * 8.0)
	queue_redraw()


func _draw() -> void:
	if marked >= 0 and marked < get_child_count() and not (get_child(marked) as Control).has_focus():
		var b := get_child(marked) as Control
		draw_colored_polygon(UiStyle.slanted(Rect2(b.position + Vector2(0, 12), Vector2(10, b.size.y - 24))), UiStyle.RED_LIT)
	if _shown > 0.0:
		draw_colored_polygon(UiStyle.slanted(_from), Color(UiStyle.RED, _shown))


func clear() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	marked = -1
	_shown = 0.0


func add(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(row_width, row_height)
	b.add_theme_font_override("font", UiStyle.font(600, true))
	b.add_theme_font_size_override("font_size", font_size)
	var empty := StyleBoxEmpty.new()
	empty.content_margin_left = 26
	for state in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(state, empty)
	b.add_theme_color_override("font_color", UiStyle.dim(0.62))
	for state in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(state, UiStyle.WHITE)
	b.mouse_entered.connect(b.grab_focus)
	b.pressed.connect(action)
	add_child(b)
	return b


func focus_first() -> void:
	(get_child(0) as Control).grab_focus()
