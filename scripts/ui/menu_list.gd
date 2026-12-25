class_name MenuList
extends VBoxContainer
## A column of text buttons. The one with the focus is larger and white, with a thin yellow bar beside it and its
## description below; the others are smaller and dim. The mouse moves the focus too, so only one is ever lit.

@export var font_size := 18            ## the others; the chosen one is larger
@export var big_size := 24
@export var row_height := 30.0
@export var row_width := 290.0
@export var slide_speed := 22.0

var marked := -1            ## entry with a small yellow mark (the open settings page); -1 = none
var dark := false           ## dark letters, for the light grey of the car selection

var _bar_y := 0.0
var _shown := 0.0
var _notes := {}            # button -> description
var _plain := StyleBoxEmpty.new()
var _noted := StyleBoxEmpty.new()        # leaves room below the text for the description


func _ready() -> void:
	add_theme_constant_override("separation", 2)
	_plain.content_margin_left = 16
	_noted.content_margin_left = 16
	_noted.content_margin_bottom = 16


func _process(delta: float) -> void:
	var f := get_viewport().gui_get_focus_owner()
	var mine := f != null and f.get_parent() == self
	for b in get_children():
		var lit: bool = b == f
		var want := big_size if lit else font_size
		if (b as Button).get_theme_font_size("font_size") != want:
			var noted: bool = lit and _notes.get(b, "") != ""
			(b as Button).add_theme_font_size_override("font_size", want)
			(b as Button).custom_minimum_size.y = row_height + (big_size - font_size if lit else 0.0) + (16.0 if noted else 0.0)
			for state in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
				(b as Button).add_theme_stylebox_override(state, _noted if noted else _plain)
	if mine:
		var want_y := f.position.y + 6.0
		_bar_y = want_y if _shown < 0.05 else lerpf(_bar_y, want_y, 1.0 - exp(-slide_speed * delta))
	_shown = move_toward(_shown, 1.0 if mine else 0.0, delta * 8.0)
	queue_redraw()


func _draw() -> void:
	var f := get_viewport().gui_get_focus_owner()
	if marked >= 0 and marked < get_child_count() and not (get_child(marked) as Control).has_focus():
		var b := get_child(marked) as Control
		draw_rect(Rect2(0, b.position.y + 8.0, 2.5, b.size.y - 16.0), Color(UiStyle.YELLOW, 0.6))
	if _shown > 0.0:
		draw_rect(Rect2(0, _bar_y, 2.5, big_size * 0.85), Color(UiStyle.YELLOW, _shown))
	if f and f.get_parent() == self and _notes.get(f, "") != "":
		UiStyle.text(self, UiStyle.font(400), Vector2(16, f.position.y + f.size.y - 4.0), _notes[f], 10,
				UiStyle.INK if dark else UiStyle.dim(0.75))


func clear() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_notes.clear()
	marked = -1
	_shown = 0.0


## `note`: a short line under the entry while it is chosen.
func add(text: String, action: Callable, note := "") -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(row_width, row_height)
	b.add_theme_font_override("font", UiStyle.font(500, false, 1))
	b.add_theme_font_size_override("font_size", font_size)
	for state in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(state, _plain)
	var ink := UiStyle.INK if dark else UiStyle.WHITE
	b.add_theme_color_override("font_color", Color(ink, 0.55))
	for state in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(state, ink)
	if not dark:
		b.add_theme_color_override("font_shadow_color", UiStyle.SHADOW)
		b.add_theme_constant_override("shadow_offset_y", 1)
	b.mouse_entered.connect(b.grab_focus)
	b.pressed.connect(action)
	if note != "":
		_notes[b] = note
	add_child(b)
	return b


func focus_first() -> void:
	(get_child(0) as Control).grab_focus()
