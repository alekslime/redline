class_name SettingsPanel
extends PanelContainer
## The settings: pages for driving, controls, audio and video, and what each line does. menu_system.gd shows it and
## lists the page names beside it.

signal option_changed(key: String, value)   ## what the running game has to follow; the rest is applied here

const LEFT := 400.0

var car: Car                    ## the aids shown are those of the car, which the keys 1 to 3 can switch too

var _pages: Array[Control] = []
var _toggles := {}              # option key -> OptionRow
var _key_rows := {}             # action -> OptionRow
var _capturing := ""            # the action that waits for its new key


func _init() -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = UiStyle.slab(0.9)
	s.set_content_margin_all(22.0)
	add_theme_stylebox_override("panel", s)
	anchor_right = 1.0
	anchor_bottom = 1.0
	offset_left = LEFT
	offset_right = -MenuCard.MARGIN
	offset_top = 62.0
	offset_bottom = -62.0
	for build: Callable in [_build_driving, _build_controls, _build_audio, _build_video]:
		var page := VBoxContainer.new()
		page.add_theme_constant_override("separation", 6)
		add_child(page)
		_pages.append(page)
		build.call(page)


## Puts the first line of the page in focus with `enter`.
func show_page(i: int, enter: bool) -> void:
	for n in _pages.size():
		_pages[n].visible = n == i
	stop_capture()
	_refresh_keys()
	if enter:
		var first: Control = _key_rows[GameSettings.ACTIONS[0][0]] if i == 1 else _pages[i].get_child(0) as Control
		if first:
			first.grab_focus()


# ------------------------------------------------------------------ keys

func is_capturing() -> bool:
	return _capturing != ""


func stop_capture() -> void:
	_capturing = ""


## The next key pressed belongs to the chosen action; Esc leaves it as it was. True if the event was used up.
func capture(event: InputEvent) -> bool:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return false
	if k.physical_keycode != KEY_ESCAPE:
		GameSettings.bind(_capturing, int(k.physical_keycode))
		GameSettings.setup_inputs()
		GameSettings.save_all()
	stop_capture()
	_refresh_keys()
	return true


func _begin_capture(action: String) -> void:
	_capturing = action
	_refresh_keys()


func _reset_keys() -> void:
	GameSettings.reset_keys()
	GameSettings.setup_inputs()
	GameSettings.save_all()
	stop_capture()
	_refresh_keys()


func _refresh_keys() -> void:
	for action in _key_rows:
		(_key_rows[action] as OptionRow).show_value("press a key..." if action == _capturing else GameSettings.key_label(action))


# ------------------------------------------------------------------ pages

func _build_driving(page: Control) -> void:
	_add_toggle(page, "Traction control (TC)", "tc")
	_add_toggle(page, "Anti-lock brakes (ABS)", "abs")
	_add_toggle(page, "Stability control (ESP)", "esp")
	_toggles["manual"] = _add_choice(page, "Gearbox", ["Automatic", "Manual"], 0, _on_toggle.bind("manual"))
	_toggles["mph"] = _add_choice(page, "Speed", ["km/h", "mph"], 0, _on_toggle.bind("mph"))
	_add_toggle(page, "Ghost of your best lap", "ghost")
	_add_toggle(page, "Gamepad vibration", "vibration")
	_add_note(page, "Keys 1, 2 and 3 switch the driver aids during a race. What you set here is how every race starts.")


func _build_controls(page: Control) -> void:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	page.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	scroll.add_child(list)
	for a in GameSettings.ACTIONS:
		var row := OptionRow.new(a[1], ["-"])
		row.custom_minimum_size.y = 34.0
		row.pressed.connect(_begin_capture.bind(a[0]))
		list.add_child(row)
		_key_rows[a[0]] = row
	_add_note(list, "PLAYER TWO, IN SPLIT SCREEN")
	var labels := {}
	for a in GameSettings.ACTIONS:
		labels[a[0]] = a[1]
	for n in GameSettings.P2_ACTIONS:
		var row := OptionRow.new(labels[n], ["-"])
		row.custom_minimum_size.y = 34.0
		row.pressed.connect(_begin_capture.bind(GameSettings.action(n, 1)))
		list.add_child(row)
		_key_rows[GameSettings.action(n, 1)] = row
	var reset := OptionRow.new("Reset to defaults", [""])
	reset.pressed.connect(_reset_keys)
	list.add_child(reset)
	_add_note(page, "Select a line, then press the new key. Esc cancels. A key already in use is swapped. "
			+ "Gamepads work too: triggers to drive, A handbrake, bumpers to shift, Y camera, X flip, Start pause.")


func _build_audio(page: Control) -> void:
	var steps := []
	for i in 21:
		steps.append("%d%%" % (i * 5))
	var row := OptionRow.new("Master volume", steps, roundi(GameSettings.master_volume * 20.0), true)
	row.changed.connect(_on_volume)
	page.add_child(row)
	for bus: String in GameSettings.SOUND_BUSES:
		var label: String = {"Engine": "Engines", "Effects": "Tyres, road and crashes", "World": "Crowd, weather and nature",
				"Interface": "Menus and signals"}[bus]
		var r := OptionRow.new(label, steps, roundi(GameSettings.bus_volumes[bus] * 20.0), true)
		r.changed.connect(_on_bus_volume.bind(bus))
		page.add_child(r)


func _build_video(page: Control) -> void:
	_toggles["time"] = _add_choice(page, "Time of day", GameSettings.TIME_NAMES, 0, _on_choice.bind("time"))
	_toggles["weather"] = _add_choice(page, "Weather", GameSettings.WEATHER_NAMES, 0, _on_choice.bind("weather"))
	_add_choice(page, "Graphics quality", GameSettings.QUALITY_NAMES, GameSettings.quality, _on_choice.bind("quality"))
	_add_choice(page, "Resolution", GameSettings.RESOLUTIONS.map(func(p: int) -> String: return "%d %%" % p),
			GameSettings.RESOLUTIONS.find(GameSettings.resolution), _on_choice.bind("resolution"))
	_add_choice(page, "Anti-aliasing", GameSettings.MSAA_NAMES, GameSettings.msaa, _on_msaa)
	_add_choice(page, "Motion blur", GameSettings.BLUR_NAMES, GameSettings.motion_blur, _on_choice.bind("blur"))
	_add_toggle(page, "Fullscreen", "fullscreen")
	_add_toggle(page, "VSync", "vsync")
	_add_note(page, "If the game does not feel smooth, try Resolution 80 % first, then quality Medium.")


func _add_toggle(page: Control, text: String, key: String) -> void:
	_toggles[key] = _add_choice(page, text, ["Off", "On"], 0, _on_toggle.bind(key))


func _add_choice(page: Control, text: String, names: Array, current: int, action: Callable) -> OptionRow:
	var row := OptionRow.new(text, names, current)
	row.changed.connect(action)
	page.add_child(row)
	return row


func _add_note(page: Control, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_constant_override("line_spacing", -4)
	l.add_theme_color_override("font_color", UiStyle.dim(0.5))
	page.add_child(l)


# ------------------------------------------------------------------ what the lines do

func _value_of(key: String) -> bool:
	match key:
		"tc": return car.tc_on if car else GameSettings.tc
		"abs": return car.abs_on if car else GameSettings.abs_aid
		"esp": return car.esp_on if car else GameSettings.esp
		"manual": return car.manual if car else GameSettings.manual
		"mph": return GameSettings.use_mph
		"ghost": return GameSettings.ghost
		"vibration": return GameSettings.vibration
		"fullscreen": return GameSettings.fullscreen
		"vsync": return GameSettings.vsync
	return false


func sync() -> void:
	var sky := GameSettings.time_and_weather(GameSettings.look)
	for key in _toggles:
		(_toggles[key] as OptionRow).index = sky[0] if key == "time" else sky[1] if key == "weather" else int(_value_of(key))


func _on_toggle(i: int, key: String) -> void:
	var v := i == 1
	match key:
		"tc": GameSettings.tc = v
		"abs": GameSettings.abs_aid = v
		"esp": GameSettings.esp = v
		"manual": GameSettings.manual = v
		"mph": GameSettings.use_mph = v
		"ghost": GameSettings.ghost = v
		"vibration": GameSettings.vibration = v
		"fullscreen": GameSettings.fullscreen = v
		"vsync": GameSettings.vsync = v
	GameSettings.save_all()
	GameSettings.apply_video(get_tree())
	option_changed.emit(key, v)


func _on_bus_volume(i: int, bus: String) -> void:
	GameSettings.bus_volumes[bus] = i * 0.05
	GameSettings.apply_audio()
	GameSettings.save_all()


func _on_volume(i: int) -> void:
	GameSettings.master_volume = i * 0.05
	GameSettings.apply_audio()
	GameSettings.save_all()


func _on_choice(i: int, key: String) -> void:
	match key:
		"time", "weather":
			var sky := GameSettings.time_and_weather(GameSettings.look)
			GameSettings.look = GameSettings.LOOK_OF[i if key == "time" else sky[0]][i if key == "weather" else sky[1]]
			i = GameSettings.look
			key = "look"
		"quality": GameSettings.quality = i
		"blur": GameSettings.motion_blur = i
		"resolution": GameSettings.resolution = GameSettings.RESOLUTIONS[i]
	GameSettings.save_all()
	option_changed.emit(key, i)


func _on_msaa(i: int) -> void:
	GameSettings.msaa = i
	GameSettings.apply_video(get_tree())
	GameSettings.save_all()
