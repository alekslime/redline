class_name MenuSystem
extends CanvasLayer
## Main menu, pause menu and settings, built in code like the rest of the HUD.
## test_track.gd creates it, calls show_main() (or start_game()) and listens to the signals.
## It pauses the game tree while a menu is open. Esc = pause / back.
## Sizes are for the 1152x648 base window; the project's canvas_items stretch scales them.

signal start_requested
signal resume_requested
signal restart_requested
signal main_menu_requested
signal option_changed(key: String, value)   ## "tc" "abs" "esp" "manual" "mph" "look" "quality" (the rest is applied here)

enum View { NONE, MAIN, PAUSE, SETTINGS }

@export var car: Car
@export var title := "REDLINE"
@export var subtitle := ""

const ACCENT := Color(1.0, 0.72, 0.1)
const INK := Color(0.1, 0.12, 0.16)
const FONT_REG := "res://fonts/Saira.ttf"
const FONT_ITALIC := "res://fonts/Saira-Italic.ttf"

var screen := View.NONE

var _return_to := View.MAIN
var _root: Control
var _dim: ColorRect
var _side: PanelContainer
var _side_title: Label
var _side_sub: Label
var _side_buttons: VBoxContainer
var _settings: PanelContainer
var _pages: Array[Control] = []
var _tabs: Array[Button] = []
var _toggles := {}        # option key -> Button
var _key_buttons := {}    # action -> Button
var _capturing := ""
var _med: Font
var _bold: Font


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS    # keep working while the game is paused
	layer = 10
	_med = _font(FONT_REG, 500)
	_bold = _font(FONT_ITALIC, 700)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = _make_theme()
	add_child(_root)
	_dim = ColorRect.new()
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP    # nothing behind the menu gets clicks
	_root.add_child(_dim)
	_build_side()
	_build_settings()
	_hide_all()


# ------------------------------------------------------------------ public

func show_main() -> void:
	screen = View.MAIN
	_return_to = View.MAIN
	_open_side(title, subtitle, [
		["RACE", start_game],
		["SETTINGS", _open_settings],
		["QUIT", _quit],
	], 0.35)


func show_pause() -> void:
	screen = View.PAUSE
	_return_to = View.PAUSE
	_open_side("PAUSED", subtitle, [
		["RESUME", _resume],
		["RESTART", _restart],
		["SETTINGS", _open_settings],
		["MAIN MENU", _to_main],
		["QUIT", _quit],
	], 0.5)


## Closes any menu and unpauses.
func start_game() -> void:
	var first := screen == View.MAIN
	_hide_all()
	if first:
		start_requested.emit()


# ------------------------------------------------------------------ input

func _input(event: InputEvent) -> void:
	if _capturing != "":
		var k := event as InputEventKey
		if k and k.pressed and not k.echo:
			get_viewport().set_input_as_handled()
			if k.physical_keycode != KEY_ESCAPE:
				GameSettings.bind(_capturing, int(k.physical_keycode))
				GameSettings.setup_inputs()
				GameSettings.save_all()
			_capturing = ""
			_refresh_keys()
		return
	if event.is_action_pressed("ui_cancel"):
		match screen:
			View.NONE:
				show_pause()
			View.PAUSE:
				_resume()
			View.SETTINGS:
				_close_settings()
			_:
				return
		get_viewport().set_input_as_handled()


# ------------------------------------------------------------------ actions

func _resume() -> void:
	_hide_all()
	resume_requested.emit()


func _restart() -> void:
	restart_requested.emit()


func _to_main() -> void:
	main_menu_requested.emit()


func _quit() -> void:
	get_tree().quit()


func _hide_all() -> void:
	screen = View.NONE
	_capturing = ""
	_root.visible = false
	_side.visible = false
	_settings.visible = false
	get_tree().paused = false


func _open_side(head: String, sub: String, entries: Array, dim: float) -> void:
	get_tree().paused = true
	_root.visible = true
	_dim.color = Color(0, 0, 0, dim)
	_settings.visible = false
	_side.visible = true
	_side_title.text = head
	_side_title.add_theme_font_size_override("font_size", 64 if head == title else 44)
	_side_sub.text = sub
	_side_sub.visible = sub != ""
	for c in _side_buttons.get_children():
		_side_buttons.remove_child(c)
		c.queue_free()
	for e in entries:
		var b := _button(e[0])
		b.pressed.connect(e[1])
		_side_buttons.add_child(b)
	_refresh_hint()
	(_side_buttons.get_child(0) as Control).grab_focus()


func _open_settings() -> void:
	_return_to = View.MAIN if screen == View.MAIN else View.PAUSE
	screen = View.SETTINGS
	_side.visible = false
	_settings.visible = true
	_sync_toggles()
	_refresh_keys()
	_show_page(0)
	_tabs[0].grab_focus()


func _close_settings() -> void:
	_capturing = ""
	if _return_to == View.MAIN:
		show_main()
	else:
		show_pause()


# ------------------------------------------------------------------ building

func _build_side() -> void:
	_side = PanelContainer.new()
	_side.add_theme_stylebox_override("panel", _slab(0.88, Vector4(56, 48, 40, 40)))
	_side.anchor_left = 0.0
	_side.anchor_right = 0.0
	_side.anchor_top = 0.0
	_side.anchor_bottom = 1.0
	_side.offset_left = 0.0
	_side.offset_right = 420.0
	_side.offset_top = 0.0
	_side.offset_bottom = 0.0
	_root.add_child(_side)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	_side.add_child(col)

	_side_title = Label.new()
	_side_title.add_theme_font_override("font", _bold)
	_side_title.add_theme_font_size_override("font_size", 64)
	col.add_child(_side_title)

	_side_sub = Label.new()
	_side_sub.add_theme_font_size_override("font_size", 20)
	_side_sub.add_theme_color_override("font_color", ACCENT)
	col.add_child(_side_sub)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 28)
	col.add_child(gap)

	_side_buttons = VBoxContainer.new()
	_side_buttons.add_theme_constant_override("separation", 10)
	col.add_child(_side_buttons)

	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(fill)

	var hint := Label.new()
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.5))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(320, 0)
	hint.name = "Hint"
	col.add_child(hint)


func _refresh_hint() -> void:
	var hint := _side.find_child("Hint", true, false) as Label
	if hint:
		hint.text = "Esc pause   %s camera   %s back to track   %s flip car" % [
			GameSettings.key_label("change_camera"),
			GameSettings.key_label("reset_track"),
			GameSettings.key_label("reset_car"),
		]


func _build_settings() -> void:
	_settings = PanelContainer.new()
	_settings.add_theme_stylebox_override("panel", _slab(0.95, Vector4(32, 22, 32, 22)))
	_settings.anchor_left = 0.5
	_settings.anchor_right = 0.5
	_settings.anchor_top = 0.5
	_settings.anchor_bottom = 0.5
	_settings.offset_left = -400.0
	_settings.offset_right = 400.0
	_settings.offset_top = -250.0
	_settings.offset_bottom = 250.0
	_root.add_child(_settings)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	_settings.add_child(col)

	var head := Label.new()
	head.text = "SETTINGS"
	head.add_theme_font_override("font", _bold)
	head.add_theme_font_size_override("font_size", 38)
	col.add_child(head)

	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	col.add_child(tab_row)

	var holder := Control.new()
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(holder)

	var names := ["DRIVING", "CONTROLS", "AUDIO", "VIDEO"]
	var group := ButtonGroup.new()
	for i in names.size():
		var tb := Button.new()
		tb.text = names[i]
		tb.toggle_mode = true
		tb.button_group = group
		tb.custom_minimum_size = Vector2(130, 36)
		tb.pressed.connect(_show_page.bind(i))
		tab_row.add_child(tb)
		_tabs.append(tb)
		var page := VBoxContainer.new()
		page.add_theme_constant_override("separation", 8)
		page.set_anchors_preset(Control.PRESET_FULL_RECT)
		holder.add_child(page)
		_pages.append(page)

	_build_driving(_pages[0])
	_build_controls(_pages[1])
	_build_audio(_pages[2])
	_build_video(_pages[3])

	var back := _button("BACK")
	back.pressed.connect(_close_settings)
	col.add_child(back)


func _build_driving(page: Control) -> void:
	_add_note(page, "Driver aids are saved as your starting setting. In a race, keys 1 / 2 / 3 switch them too.")
	_add_toggle(page, "Traction control (TC)", "tc")
	_add_toggle(page, "ABS", "abs")
	_add_toggle(page, "Stability control (ESP)", "esp")
	_add_toggle(page, "Manual gearbox", "manual")
	_add_toggle(page, "Speed in mph", "mph")


func _build_controls(page: Control) -> void:
	_add_note(page, "Click a key, then press the new one. Esc cancels. A key already in use is swapped.")
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	for a in GameSettings.ACTIONS:
		var row := _row(list, a[1])
		var b := Button.new()
		b.custom_minimum_size = Vector2(220, 32)
		b.pressed.connect(_begin_capture.bind(a[0]))
		row.add_child(b)
		_key_buttons[a[0]] = b
	var reset := Button.new()
	reset.text = "RESET TO DEFAULTS"
	reset.custom_minimum_size = Vector2(0, 34)
	reset.pressed.connect(_reset_keys)
	page.add_child(reset)


func _build_audio(page: Control) -> void:
	var row := _row(page, "Master volume")
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = GameSettings.master_volume
	slider.custom_minimum_size = Vector2(300, 28)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pct := Label.new()
	pct.custom_minimum_size = Vector2(60, 0)
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pct.text = "%d%%" % roundi(slider.value * 100.0)
	slider.value_changed.connect(_on_volume.bind(pct))
	row.add_child(slider)
	row.add_child(pct)


func _build_video(page: Control) -> void:
	_add_choice(page, "Time of day", "look", GameSettings.LOOK_NAMES, GameSettings.look)
	_add_choice(page, "Graphics quality", "quality", GameSettings.QUALITY_NAMES, GameSettings.quality)
	_add_toggle(page, "Fullscreen", "fullscreen")
	_add_toggle(page, "VSync", "vsync")
	_add_toggle(page, "Motion blur", "blur")
	var row := _row(page, "Anti-aliasing (MSAA)")
	var b := Button.new()
	b.custom_minimum_size = Vector2(120, 34)
	b.text = GameSettings.MSAA_NAMES[GameSettings.msaa]
	b.pressed.connect(_cycle_msaa.bind(b))
	row.add_child(b)


# ------------------------------------------------------------------ settings logic

func _value_of(key: String) -> bool:
	match key:
		"tc": return car.tc_on if car else GameSettings.tc
		"abs": return car.abs_on if car else GameSettings.abs_aid
		"esp": return car.esp_on if car else GameSettings.esp
		"manual": return car.manual if car else GameSettings.manual
		"mph": return GameSettings.use_mph
		"fullscreen": return GameSettings.fullscreen
		"vsync": return GameSettings.vsync
		"blur": return GameSettings.motion_blur
	return false


func _sync_toggles() -> void:
	for key in _toggles:
		var b: Button = _toggles[key]
		var v := _value_of(key)
		b.set_pressed_no_signal(v)
		b.text = "ON" if v else "OFF"


func _set_option(key: String, v: bool) -> void:
	match key:
		"tc": GameSettings.tc = v
		"abs": GameSettings.abs_aid = v
		"esp": GameSettings.esp = v
		"manual": GameSettings.manual = v
		"mph": GameSettings.use_mph = v
		"fullscreen": GameSettings.fullscreen = v
		"vsync": GameSettings.vsync = v
		"blur": GameSettings.motion_blur = v
	GameSettings.save_all()
	GameSettings.apply_video(get_tree())
	option_changed.emit(key, v)


func _on_toggle(on: bool, key: String, b: Button) -> void:
	b.text = "ON" if on else "OFF"
	_set_option(key, on)


func _on_volume(v: float, pct: Label) -> void:
	GameSettings.master_volume = v
	pct.text = "%d%%" % roundi(v * 100.0)
	GameSettings.apply_audio()
	GameSettings.save_all()


func _on_choice(key: String, names: Array, b: Button) -> void:
	var i := (names.find(b.text) + 1) % names.size()
	b.text = names[i]
	match key:
		"look": GameSettings.look = i
		"quality": GameSettings.quality = i
	GameSettings.save_all()
	option_changed.emit(key, i)


func _cycle_msaa(b: Button) -> void:
	GameSettings.msaa = (GameSettings.msaa + 1) % GameSettings.MSAA_MODES.size()
	b.text = GameSettings.MSAA_NAMES[GameSettings.msaa]
	GameSettings.apply_video(get_tree())
	GameSettings.save_all()


func _begin_capture(action: String) -> void:
	_capturing = action
	_refresh_keys()


func _reset_keys() -> void:
	GameSettings.reset_keys()
	GameSettings.setup_inputs()
	GameSettings.save_all()
	_capturing = ""
	_refresh_keys()


func _refresh_keys() -> void:
	for action in _key_buttons:
		var b: Button = _key_buttons[action]
		b.text = "press a key..." if action == _capturing else GameSettings.key_label(action)
	_refresh_hint()


func _show_page(i: int) -> void:
	for n in _pages.size():
		_pages[n].visible = n == i
		_tabs[n].set_pressed_no_signal(n == i)
	_capturing = ""
	_refresh_keys()


# ------------------------------------------------------------------ small builders

func _row(parent: Control, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	var l := Label.new()
	l.text = text
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	return row


func _add_toggle(page: Control, text: String, key: String) -> void:
	var row := _row(page, text)
	var b := Button.new()
	b.toggle_mode = true
	b.custom_minimum_size = Vector2(120, 34)
	b.toggled.connect(_on_toggle.bind(key, b))
	row.add_child(b)
	_toggles[key] = b


## A button that steps through `names`. The choice is saved and sent out through option_changed.
func _add_choice(page: Control, text: String, key: String, names: Array, current: int) -> void:
	var row := _row(page, text)
	var b := Button.new()
	b.custom_minimum_size = Vector2(160, 34)
	b.text = names[current]
	b.pressed.connect(_on_choice.bind(key, names, b))
	row.add_child(b)


func _add_note(page: Control, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	page.add_child(l)


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(300, 46)
	b.add_theme_font_size_override("font_size", 24)
	return b


func _slab(alpha: float, margins: Vector4) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(INK.r, INK.g, INK.b, alpha)
	s.content_margin_left = margins.x
	s.content_margin_top = margins.y
	s.content_margin_right = margins.z
	s.content_margin_bottom = margins.w
	return s


func _font(path: String, weight: int) -> Font:
	var f := FontVariation.new()
	f.base_font = load(path)
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	return f


func _box(fill: Color, left_bar: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_width_left = 4
	s.border_color = left_bar
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s


func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = _med
	t.default_font_size = 20

	t.set_color("font_color", "Label", Color(1, 1, 1, 0.92))

	var normal := _box(Color(1, 1, 1, 0.06), Color(1, 1, 1, 0.0))
	var hover := _box(Color(1, 1, 1, 0.14), ACCENT)
	var pressed := _box(ACCENT, ACCENT)
	for state in ["normal", "disabled"]:
		t.set_stylebox(state, "Button", normal)
	t.set_stylebox("hover", "Button", hover)
	t.set_stylebox("focus", "Button", hover)
	t.set_stylebox("pressed", "Button", pressed)
	t.set_stylebox("hover_pressed", "Button", pressed)
	t.set_color("font_color", "Button", Color(1, 1, 1, 0.9))
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_focus_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color(0.05, 0.05, 0.05))
	t.set_color("font_hover_pressed_color", "Button", Color(0.05, 0.05, 0.05))

	var bar := StyleBoxFlat.new()
	bar.bg_color = Color(1, 1, 1, 0.18)
	bar.content_margin_top = 3
	bar.content_margin_bottom = 3
	var fill := StyleBoxFlat.new()
	fill.bg_color = ACCENT
	fill.content_margin_top = 3
	fill.content_margin_bottom = 3
	t.set_stylebox("slider", "HSlider", bar)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	return t
