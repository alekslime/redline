class_name OptionRow
extends Button
## One line in the settings: a label on the left, the value on the right.
## With several values: left / right steps through them, and so does a click on either arrow.
## With `bar` the value is drawn as a filled line (volume). With one value it is a plain button (keys).

signal changed(index: int)

var label := ""
var values: Array = []
var index := 0
var bar := false
var slab := false            ## on a dark plate of its own, where no panel is behind it
var skip: Array[int] = []    ## values stepped over (cars not installed)

const VALUE_W := 210.0

var _glow := 0.0
var _click_back := false     # the mouse went down on the left half of the value


func _init(text_label: String, options: Array, current := 0, as_bar := false) -> void:
	label = text_label
	values = options
	index = current
	bar = as_bar
	custom_minimum_size = Vector2(0, 40)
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
	var font := UiStyle.font(500)
	var y := size.y * 0.5 + 7.0
	if slab:
		draw_rect(Rect2(Vector2.ZERO, size), UiStyle.slab(0.8))
	draw_rect(Rect2(Vector2.ZERO, size), UiStyle.dim(0.035 + 0.075 * _glow))
	if _glow > 0.0:
		draw_rect(Rect2(0, 0, 4, size.y), Color(UiStyle.RED_LIT, _glow))
	draw_string(font, Vector2(18, y), label, HORIZONTAL_ALIGNMENT_LEFT, size.x - VALUE_W - 24.0, 19, UiStyle.dim(0.72 + 0.28 * _glow))
	var left := size.x - VALUE_W
	var mid := left + VALUE_W * 0.5
	if bar:
		var part := float(index) / (values.size() - 1)
		var line := Rect2(left + 12.0, size.y * 0.5 - 2.0, VALUE_W - 82.0, 4.0)
		draw_rect(line, UiStyle.dim(0.18))
		draw_rect(Rect2(line.position, Vector2(line.size.x * part, 4.0)), UiStyle.RED_LIT)
		draw_rect(Rect2(line.position.x + line.size.x * part - 2.0, line.position.y - 6.0, 4.0, 16.0), UiStyle.WHITE)
		draw_string(font, Vector2(size.x - 66.0, y), values[index], HORIZONTAL_ALIGNMENT_RIGHT, 50.0, 18, UiStyle.WHITE)
		return
	draw_string(font, Vector2(left, y), values[index], HORIZONTAL_ALIGNMENT_CENTER, VALUE_W, 19, UiStyle.WHITE)
	if values.size() > 1:
		for side in [-1.0, 1.0]:
			var tip := Vector2(mid + side * (VALUE_W * 0.5 - 14.0), size.y * 0.5)
			var arrow := PackedVector2Array([tip + Vector2(-side * 5.0, -6.0), tip, tip + Vector2(-side * 5.0, 6.0)])
			draw_polyline(arrow, UiStyle.dim(0.35 + 0.65 * _glow), 2.0, true)
