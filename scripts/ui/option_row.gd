class_name OptionRow
extends Button
## One line of options: a small spaced label on the left, the value on the right, a hairline below. The one with the
## focus gets a soft light from the left, a yellow edge and arrows beside its value.
## With several values: left / right steps through them, and so does a click on either arrow.
## With `bar` the value is drawn as a filled line (volume). With one value it is a plain button (keys).

signal changed(index: int)

var label := ""
var values: Array = []
var index := 0
var bar := false
var slab := false            ## a faint dark plate behind it, where the picture behind is bright
var dark := false            ## dark letters, for the light grey of the car selection
var skip: Array[int] = []    ## values stepped over (cars not installed)

const VALUE_W := 190.0

var _glow := 0.0
var _click_back := false     # the mouse went down on the left half of the value


func _init(text_label: String, options: Array, current := 0, as_bar := false) -> void:
	label = text_label
	values = options
	index = current
	bar = as_bar
	custom_minimum_size = Vector2(0, 35)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for state in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	mouse_entered.connect(grab_focus)
	pressed.connect(_on_pressed)


func show_value(text_value: String) -> void:
	values = [text_value]
	index = 0


func _gui_input(event: InputEvent) -> void:
	if values.size() < 2:
		return
	var click := event as InputEventMouseButton
	if click and click.pressed:
		_click_back = click.position.x > size.x - VALUE_W and click.position.x < size.x - VALUE_W * 0.5
	var dir := 0
	if event.is_action_pressed("ui_left", true):
		dir = -1
	elif event.is_action_pressed("ui_right", true):
		dir = 1
	if dir != 0:
		accept_event()
		_step(dir)


func _on_pressed() -> void:
	if values.size() < 2:
		return
	_step(-1 if _click_back else 1)
	_click_back = false


func _step(dir: int) -> void:
	var next := clampi(index + dir, 0, values.size() - 1) if bar else posmod(index + dir, values.size())
	for _tries in values.size():
		if not next in skip:
			break
		next = posmod(next + dir, values.size())
	if next != index:
		index = next
		UiSounds.play("ui_tick")
		changed.emit(index)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_glow = move_toward(_glow, 1.0 if has_focus() else 0.0, delta * 9.0)
	queue_redraw()


func _draw() -> void:
	var ink := UiStyle.INK if dark else UiStyle.WHITE
	var y := size.y * 0.5 + 5.0
	if slab:
		draw_rect(Rect2(Vector2.ZERO, size), UiStyle.slab(0.35))
	if _glow > 0.0:
		for i in 12:            # a soft fade from the left, in steps
			var a := 0.13 * _glow * (1.0 - i / 12.0)
			draw_rect(Rect2(size.x * i / 12.0, 0, size.x / 12.0 + 1.0, size.y), Color(ink, a))
		draw_rect(Rect2(0, 0, 2.5, size.y), Color(UiStyle.YELLOW, _glow))
	draw_line(Vector2(0, size.y - 0.5), Vector2(size.x, size.y - 0.5), Color(ink, 0.13), 1.0)
	UiStyle.text(self, UiStyle.label_font(), Vector2(14, y - 1.0), label.to_upper(), 9, Color(ink, 0.62 + 0.33 * _glow),
			HORIZONTAL_ALIGNMENT_LEFT, size.x - VALUE_W - 20.0)
	var font := UiStyle.font(500 if _glow > 0.5 else 400)
	var right := size.x - 12.0
	if bar:
		var part := float(index) / (values.size() - 1)
		var line := Rect2(size.x - VALUE_W, size.y * 0.5 - 1.0, VALUE_W - 70.0, 2.0)
		draw_rect(line, Color(ink, 0.18))
		draw_rect(Rect2(line.position, Vector2(line.size.x * part, 2.0)), ink)
		draw_rect(Rect2(line.position.x + line.size.x * part - 1.5, line.position.y - 5.0, 3.0, 12.0), UiStyle.YELLOW)
		UiStyle.text(self, font, Vector2(right - 50.0, y), values[index], 15, ink, HORIZONTAL_ALIGNMENT_RIGHT, 50.0)
		return
	var value: String = values[index]
	var arrows := values.size() > 1 and _glow > 0.05
	var w := UiStyle.text_width(font, value, 15)
	var at := right - (14.0 if arrows else 0.0) - w
	UiStyle.text(self, font, Vector2(at, y), value, 15, Color(ink, 0.85 + 0.15 * _glow))
	if value == "On":
		draw_circle(Vector2(at - 8.0, size.y * 0.5), 2.6, UiStyle.YELLOW, true, -1.0, true)
	if arrows:
		var a := Color(ink, 0.8 * _glow)
		UiStyle.text(self, font, Vector2(right - 7.0, y), "›", 15, a)
		UiStyle.text(self, font, Vector2(at - (20.0 if value == "On" else 14.0), y), "‹", 15, a)
