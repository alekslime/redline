class_name SettingsPanel
extends Control
## The settings: pages for driving, controls, audio and video, and what each line does. menu_system.gd shows it and
## the page names as tabs above it. On the right, what the chosen line is for.

signal option_changed(key: String, value)   ## what the running game has to follow; the rest is applied here

const LEFT := MenuCard.MARGIN
const TOP := 150.0
const PAGE := Vector2(460.0, 430.0)

## What a line does, by its label; shown beside the page while the line is chosen.
const HELP := {
	"Traction control (TC)": "Cuts the power for a moment when the driven wheels spin, so the car does not step out when you accelerate hard out of a corner. Key 1 switches it during a race.",
	"Anti-lock brakes (ABS)": "Keeps the wheels turning under hard braking, so you can still steer. Key 2 switches it during a race.",
	"Stability control (ESP)": "Brakes single wheels when the car starts to slide, to keep it pointing where you steer. Key 3 switches it during a race.",
	"Gearbox": "Automatic shifts for you. Manual: you shift up and down yourself, and can hold a gear through a corner.",
	"Speed": "The unit of the speed on the screen while you drive.",
	"Ghost of your best lap": "A see-through car drives your best lap beside you, in practice and time trials.",
	"Racing line": "A line on the road that shows the way and the speed. Green: full speed. Yellow: let go. Red: brake. Corners only leaves it out on the straights.",
	"Gamepad vibration": "How hard the gamepad shakes: the engine and gear changes, the road, kerbs and gravel, sliding and locking tyres, landings and crashes.",
	"Split screen": "How two players share the screen: one above the other, or side by side.",
	"Player two: traction control": "Player two's own aids, gearbox and vibration in split screen. Numpad 1, 2 and 3 switch the aids during a race.",
	"Player two: ABS": "Player two's own aids, gearbox and vibration in split screen. Numpad 1, 2 and 3 switch the aids during a race.",
	"Player two: ESP": "Player two's own aids, gearbox and vibration in split screen. Numpad 1, 2 and 3 switch the aids during a race.",
	"Player two: gearbox": "Player two's own aids, gearbox and vibration in split screen.",
	"Player two: vibration": "How hard player two's gamepad shakes.",
	"Damage": "Crashes dent and crumple the cars. Full: a damaged car also loses power, pulls to one side and smokes, until the race restarts.",
	"All championships open": "Every championship of the career at once. Off: a place in the top three opens the next one.",
	"Time of day": "The look of the menus and of the next race.",
	"Weather": "The look of the menus and of the next race.",
	"Graphics quality": "Shadows, reflections and how far you can see. Lower it if the game does not run smoothly.",
	"Resolution": "The game draws fewer pixels and scales them up. 80 % is the first thing to try when it stutters.",
	"Anti-aliasing": "Smooths the jagged edges of cars, fences and lines.",
	"Motion blur": "Blurs the world at speed, like a film camera.",
	"Fullscreen": "The whole screen, or a window.",
	"VSync": "Waits for the screen, so the picture never tears. Can add a little delay to the controls.",
	"Master volume": "Everything you hear.",
	"Music": "The songs in the menus and races. The key for the next song is on the Controls page.",
	"Reset to defaults": "Every key back to how the game came.",
}

var car: Car                    ## the aids shown are those of the car, which the keys 1 to 3 can switch too

var _pages: Array[Control] = []
var _line: OptionRow
var _toggles := {}              # option key -> OptionRow
var _key_rows := {}             # action -> OptionRow
var _capturing := ""            # the action that waits for its new key
var _help_title := Label.new()
var _help := Label.new()


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for build: Callable in [_build_driving, _build_controls, _build_audio, _build_video]:
		var page := VBoxContainer.new()
		page.add_theme_constant_override("separation", 0)
		page.position = Vector2(LEFT, TOP)
		page.size = PAGE
		add_child(page)
		_pages.append(page)
		build.call(page)
	_help_title.position = Vector2(LEFT + PAGE.x + 70.0, TOP)
	_help_title.add_theme_font_override("font", UiStyle.font(600, false, 1))
	_help_title.add_theme_font_size_override("font_size", 22)
	_help_title.add_theme_color_override("font_shadow_color", UiStyle.SHADOW)
	_help_title.add_theme_constant_override("shadow_offset_y", 1)
	add_child(_help_title)
	_help.position = Vector2(LEFT + PAGE.x + 70.0, TOP + 34.0)
	_help.size = Vector2(320.0, 120.0)
	_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_help.add_theme_font_override("font", UiStyle.font(400))
	_help.add_theme_font_size_override("font_size", 12)
	_help.add_theme_color_override("font_color", UiStyle.dim(0.85))
	_help.add_theme_color_override("font_shadow_color", UiStyle.SHADOW)
	_help.add_theme_constant_override("shadow_offset_y", 1)
	add_child(_help)


func _ready() -> void:
	get_viewport().gui_focus_changed.connect(_explain)


## The chosen line, in words, beside the page.
func _explain(c: Control) -> void:
	var row := c as OptionRow
	var known := row != null and is_ancestor_of(row)
	_help_title.visible = known
	_help.visible = known
	if known:
		_help_title.text = row.label.to_upper()
		_help.text = HELP.get(row.label, "Select it, then press the new key. Esc keeps the old one." if _key_rows.values().has(row) else "")


## Puts the first line of the page in focus with `enter`.
func show_page(i: int, enter: bool) -> void:
	for n in _pages.size():
		_pages[n].visible = n == i
	stop_capture()
	_refresh_keys()
	if enter:
		var first: Control = _key_rows[GameSettings.ACTIONS[0][0]] if i == 1 else _toggles["tc"] if i == 0 else _pages[i].get_child(0) as Control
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
	# More lines than fit: they scroll, the note under them stays
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	page.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	_add_toggle(list, "Traction control (TC)", "tc")
	_add_toggle(list, "Anti-lock brakes (ABS)", "abs")
	_add_toggle(list, "Stability control (ESP)", "esp")
	_toggles["manual"] = _add_choice(list, "Gearbox", ["Automatic", "Manual"], 0, _on_toggle.bind("manual"))
	_toggles["mph"] = _add_choice(list, "Speed", ["km/h", "mph"], 0, _on_toggle.bind("mph"))
	_add_toggle(list, "Ghost of your best lap", "ghost")
	_line = _add_choice(list, "Racing line", GameSettings.LINE_NAMES, GameSettings.racing_line, _on_choice.bind("line"))
	_add_choice(list, "Gamepad vibration", GameSettings.VIBRATION_NAMES, GameSettings.vibration, _on_choice.bind("vibration"))
	_add_choice(list, "Damage", GameSettings.DAMAGE_NAMES, GameSettings.damage, _on_choice.bind("damage"))
	_add_toggle(list, "All championships open", "all_open")
	_add_note(list, "PLAYER TWO, IN SPLIT SCREEN")
	_add_choice(list, "Split screen", GameSettings.SPLIT_NAMES, GameSettings.split_layout, _on_choice.bind("layout"))
	_add_toggle(list, "Player two: traction control", "tc2")
	_add_toggle(list, "Player two: ABS", "abs2")
	_add_toggle(list, "Player two: ESP", "esp2")
	_toggles["manual2"] = _add_choice(list, "Player two: gearbox", ["Automatic", "Manual"], 0, _on_toggle.bind("manual2"))
	_add_choice(list, "Player two: vibration", GameSettings.VIBRATION_NAMES, GameSettings.vibration2, _on_choice.bind("vibration2"))
	_add_note(page, "Keys 1, 2 and 3 switch the driver aids during a race (numpad 1, 2 and 3 for player two; on a gamepad d-pad up for TC and down for ABS). What you set here is how every race starts.")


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
		row.pressed.connect(_begin_capture.bind(a[0]))
		list.add_child(row)
		_key_rows[a[0]] = row
	_add_note(list, "PLAYER TWO, IN SPLIT SCREEN")
	var labels := {}
	for a in GameSettings.ACTIONS:
		labels[a[0]] = a[1]
	for n in GameSettings.P2_ACTIONS:
		var row := OptionRow.new(labels[n], ["-"])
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
		var label: String = {"Music": "Music", "Engine": "Engines", "Effects": "Tyres, road and crashes", "World": "Crowd, weather and nature",
				"Interface": "Menus and signals"}[bus]
		var r := OptionRow.new(label, steps, roundi(GameSettings.bus_volumes[bus] * 20.0), true)
		r.changed.connect(_on_bus_volume.bind(bus))
		page.add_child(r)


func _build_video(page: Control) -> void:
	_toggles["time"] = _add_choice(page, "Time of day", GameSettings.TIME_NAMES, 0, _on_choice.bind("time"))
	_toggles["weather"] = _add_choice(page, "Weather", GameSettings.WEATHER_NAMES, 0, _on_choice.bind("weather"))
	_add_choice(page, "Graphics quality", GameSettings.QUALITY_NAMES, GameSettings.quality, _on_choice.bind("quality"))
	_add_choice(page, "Resolution", GameSettings.RESOLUTIONS.map(func(p: int) -> String: return "Auto" if p == 0 else "%d %%" % p),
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
	l.add_theme_font_override("font", UiStyle.font(400))
	l.add_theme_font_size_override("font_size", 10)
	l.add_theme_color_override("font_color", UiStyle.dim(0.62))
	l.add_theme_color_override("font_shadow_color", UiStyle.SHADOW)
	l.add_theme_constant_override("shadow_offset_y", 1)
	var e := StyleBoxEmpty.new()
	e.content_margin_top = 10.0
	l.add_theme_stylebox_override("normal", e)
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
		"all_open": return GameSettings.all_open
		"tc2": return GameSettings.tc2
		"abs2": return GameSettings.abs2
		"esp2": return GameSettings.esp2
		"manual2": return GameSettings.manual2
		"fullscreen": return GameSettings.fullscreen
		"vsync": return GameSettings.vsync
	return false


func sync() -> void:
	_line.index = GameSettings.racing_line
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
		"all_open": GameSettings.all_open = v
		"tc2": GameSettings.tc2 = v
		"abs2": GameSettings.abs2 = v
		"esp2": GameSettings.esp2 = v
		"manual2": GameSettings.manual2 = v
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
		"line": GameSettings.racing_line = i
		"damage": GameSettings.damage = i as GameSettings.Damage
		"vibration": GameSettings.vibration = i
		"vibration2": GameSettings.vibration2 = i
		"layout": GameSettings.split_layout = i
		"resolution": GameSettings.resolution = GameSettings.RESOLUTIONS[i]
	GameSettings.save_all()
	option_changed.emit(key, i)


func _on_msaa(i: int) -> void:
	GameSettings.msaa = i
	GameSettings.apply_video(get_tree())
	GameSettings.save_all()
