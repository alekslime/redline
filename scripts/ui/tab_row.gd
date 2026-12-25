class_name TabRow
extends HBoxContainer
## Page names side by side (the settings): small spaced capitals, the open page white and underlined in yellow.
## Moving along them opens each page; down or Enter goes into it.

signal page_shown(index: int)
signal entered(index: int)

var marked := 0


func _init() -> void:
	add_theme_constant_override("separation", 26)


func set_pages(names: Array) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	for i in names.size():
		var b := Button.new()
		b.text = names[i]
		b.add_theme_font_override("font", UiStyle.font(500, false, 2))
		b.add_theme_font_size_override("font_size", 14)
		for state in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
			var e := StyleBoxEmpty.new()
			e.content_margin_bottom = 8.0
			b.add_theme_stylebox_override(state, e)
		b.add_theme_color_override("font_color", UiStyle.dim(0.5))
		for state in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(state, UiStyle.WHITE)
		b.add_theme_color_override("font_shadow_color", UiStyle.SHADOW)
		b.add_theme_constant_override("shadow_offset_y", 1)
		b.mouse_entered.connect(b.grab_focus)
		b.focus_entered.connect(func() -> void:
			mark(i)
			page_shown.emit(i))
		b.pressed.connect(func() -> void: entered.emit(i))
		add_child(b)


## Underlines the open page and keeps it white while the focus is on its lines.
func mark(i: int) -> void:
	marked = i
	for n in get_child_count():
		(get_child(n) as Button).add_theme_color_override("font_color", UiStyle.WHITE if n == i else UiStyle.dim(0.5))
	queue_redraw()


func focus_page(i: int) -> void:
	(get_child(i) as Control).grab_focus()


func _draw() -> void:
	if marked < get_child_count():
		var b := get_child(marked) as Control
		draw_rect(Rect2(b.position.x, b.position.y + b.size.y - 3.0, b.size.x, 2.0), UiStyle.YELLOW)
