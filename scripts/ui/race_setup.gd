class_name RaceSetup
extends Control
## The screen before a race. On the left the choices as a list (circuit, opponents, difficulty, laps, which cars,
## qualifying, changing weather), below them the car and the conditions with a picture each; on the right the
## circuit large, with its length and the best laps; START RACE at the bottom right. In a time trial the medals take
## the place of the race choices; in split screen player two chooses a car here; online the host chooses for all.

signal car_wanted                 ## the car was pressed
signal car_two_wanted             ## player two's car was pressed (split screen)
signal weather_wanted
signal start_wanted
signal track_chosen               ## GameSettings.track changed: the world has to be built again

enum Focus { CAR, WEATHER, START, CAR_TWO }

const LEFT_W := 330.0
const MAP_BOX := Vector2(430.0, 270.0)

var _left := VBoxContainer.new()
var _rows := VBoxContainer.new()
var _track: OptionRow
var _rivals: OptionRow
var _level: OptionRow
var _laps: OptionRow
var _field: OptionRow
var _quali: OptionRow
var _weather_row: OptionRow
var _car: Summary
var _car2: Summary                   # player two's, in split screen
var _sky: Summary
var _start: MenuCard
var _medals := MedalPanel.new()
var _map: Minimap
var _facts := Control.new()          # length and best laps under the map
var _facts_text: Array = []


## The car or the conditions: a small picture, what it is, and CHANGE.
class Summary extends Button:
	var label := ""
	var value := ""
	var picture: Texture2D
	var _glow := 0.0

	func _init(what: String) -> void:
		label = what
		custom_minimum_size = Vector2(158, 40)
		for state in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		mouse_entered.connect(grab_focus)

	func _process(delta: float) -> void:
		if is_visible_in_tree():
			_glow = move_toward(_glow, 1.0 if has_focus() else 0.0, delta * 9.0)
			queue_redraw()

	func _draw() -> void:
		var pic := Rect2(0, 4, 54, 31)
		if picture:
			var ps := picture.get_size()
			var k := minf(ps.x / pic.size.x, ps.y / pic.size.y)
			draw_texture_rect_region(picture, pic, Rect2((ps - pic.size * k) * 0.5, pic.size * k))
		draw_rect(pic.grow(-0.5), UiStyle.dim(0.2 + 0.8 * _glow), false, 1.0 + _glow)
		if _glow > 0.05:
			draw_rect(Rect2(0, pic.end.y + 2.0, pic.size.x, 2.0), Color(UiStyle.YELLOW, _glow))
		UiStyle.text(self, UiStyle.label_font(), Vector2(62, 12), label, 7, UiStyle.dim(0.65))
		UiStyle.text(self, UiStyle.font(500), Vector2(62, 25), value, 12, UiStyle.WHITE, HORIZONTAL_ALIGNMENT_LEFT, size.x - 62.0)
		UiStyle.text(self, UiStyle.label_font(), Vector2(62, 37), "CHANGE  ›", 7, Color(UiStyle.YELLOW if _glow > 0.5 else UiStyle.WHITE, 0.55 + 0.45 * _glow))


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_left.position = Vector2(MenuCard.MARGIN, 126.0)
	_left.custom_minimum_size.x = LEFT_W
	_left.add_theme_constant_override("separation", 0)
	add_child(_left)
	_rows.add_theme_constant_override("separation", 0)
	_left.add_child(_rows)

	var tracks := GameSettings.TRACKS.map(func(p: String) -> String: return (load(p) as TrackSpec).label)
	_track = _row("Circuit", tracks, GameSettings.track, _choose_track)
	_rivals = _row("Opponents", GameSettings.RIVAL_NAMES, GameSettings.rivals, func(i: int) -> void: GameSettings.rivals = i)
	_level = _row("Difficulty", GameSettings.LEVEL_NAMES, GameSettings.level, func(i: int) -> void: GameSettings.level = i)
	_laps = _row("Race length", GameSettings.LAP_NAMES, GameSettings.race_length, func(i: int) -> void: GameSettings.race_length = i)
	_field = _row("Field", GameSettings.FIELD_NAMES, GameSettings.opponents, func(i: int) -> void: GameSettings.opponents = i)
	_quali = _row("Qualifying", ["Off", "On"], int(GameSettings.qualifying), func(i: int) -> void: GameSettings.qualifying = i == 1)
	_weather_row = _row("Weather changes", ["Off", "On"], int(GameSettings.changing_weather),
			func(i: int) -> void: GameSettings.changing_weather = i == 1)

	var gap := Control.new()
	gap.custom_minimum_size.y = 18.0
	_left.add_child(gap)
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", 14)
	_left.add_child(pair)
	_car = Summary.new("CAR")
	_car.pressed.connect(car_wanted.emit)
	pair.add_child(_car)
	_sky = Summary.new("CONDITIONS")
	_sky.pressed.connect(weather_wanted.emit)
	pair.add_child(_sky)
	var gap_two := Control.new()
	gap_two.custom_minimum_size.y = 10.0
	_left.add_child(gap_two)
	_car2 = Summary.new("PLAYER TWO")
	_car2.pressed.connect(car_two_wanted.emit)
	_car2.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_left.add_child(_car2)
	_car2.set_meta("gap", gap_two)
	var gap2 := Control.new()
	gap2.custom_minimum_size.y = 14.0
	_left.add_child(gap2)
	_left.add_child(_medals)

	_start = MenuCard.new("START RACE", Vector2(230, 40))
	_start.go = true
	_start.anchor_left = 1.0
	_start.anchor_right = 1.0
	_start.anchor_top = 1.0
	_start.anchor_bottom = 1.0
	_start.offset_left = -MenuCard.MARGIN - 230.0
	_start.offset_right = -MenuCard.MARGIN
	_start.offset_top = -66.0 - 40.0
	_start.offset_bottom = -66.0
	_start.pressed.connect(start_wanted.emit)
	add_child(_start)

	_facts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_facts.draw.connect(_draw_facts)
	add_child(_facts)


func _row(text: String, names: Array, current: int, apply: Callable) -> OptionRow:
	var r := OptionRow.new(text, names, current)
	r.changed.connect(func(i: int) -> void:
		apply.call(i)
		GameSettings.save_all()
		_mark())
	_rows.add_child(r)
	return r


## Call it once this is on screen. Online there are no computer opponents, but the weather can change.
func open(focus: Focus, online: bool, circuit: Circuit = null) -> void:
	var trial := _is_trial()
	var split := GameSettings.players == 2
	_car2.visible = split
	(_car2.get_meta("gap") as Control).visible = split
	_car.label = "PLAYER ONE" if split else "CAR"
	for r: OptionRow in [_rivals, _level, _field, _quali]:
		r.visible = not trial and not online
	_laps.visible = not trial
	_weather_row.visible = not trial
	_medals.visible = trial
	_track.index = GameSettings.track
	_mark()
	if trial:
		var look: LookPreset = load(Atmosphere.LOOKS[GameSettings.look])
		_medals.show_for(load(GameSettings.TRACKS[GameSettings.track]), GameSettings.CARS[GameSettings.car], look.road())
	_car.value = (load(GameSettings.CARS[GameSettings.car]) as CarSpec).label
	_car.picture = GaragePanel.picture_of(GameSettings.car)
	_car2.value = (load(GameSettings.CARS[GameSettings.car2]) as CarSpec).label
	_car2.picture = GaragePanel.picture_of(GameSettings.car2, GameSettings.paint_of_two())
	_sky.value = GameSettings.LOOK_NAMES[GameSettings.look]
	_sky.picture = WeatherPicker.picture(GameSettings.look)
	if circuit and _map == null:
		_build_map(circuit)
	_note_facts()
	var rows := _rows.get_children().filter(func(c: Control) -> bool: return c.visible)
	(rows.back() as Control).focus_neighbor_bottom = rows.back().get_path_to(_car)
	var below: Control = _car2 if split else _start
	for s: Control in [_car, _sky]:
		s.focus_neighbor_top = s.get_path_to(rows.back())
		s.focus_neighbor_bottom = s.get_path_to(below)
	_car2.focus_neighbor_top = _car2.get_path_to(_car)
	_car2.focus_neighbor_bottom = _car2.get_path_to(_start)
	_car2.focus_neighbor_right = _car2.get_path_to(_start)
	_start.focus_neighbor_top = _start.get_path_to(_sky)
	_start.focus_neighbor_left = _start.get_path_to(_car2 if split else _sky)
	_sky.focus_neighbor_right = _sky.get_path_to(_start)
	([_car, _sky, _start, _car2 if split else _car][focus] as Control).grab_focus()


## The circuit large, in the middle of the right half.
func _build_map(circuit: Circuit) -> void:
	_map = Minimap.new()
	_map.box = MAP_BOX
	_map.anchored = false
	_map.scale_factor = 1.0
	_map.name_size = 17
	_map.line_width = 4.0
	_map.circuit = circuit
	_map.position = Vector2(640.0, 140.0)
	_map.size = MAP_BOX
	add_child(_map)
	_facts.position = Vector2(_map.position.x + 30.0, _map.position.y + MAP_BOX.y + 6.0)
	_facts.size = Vector2(MAP_BOX.x, 40.0)
	var length := 0.0
	var pts := circuit.line_points()
	for i in pts.size():
		length += pts[i].distance_to(pts[(i + 1) % pts.size()])
	_facts.set_meta("length", length)


## Length, your best lap here in this car, and the best of any car, for the road of the chosen conditions.
func _note_facts() -> void:
	var track: TrackSpec = load(GameSettings.TRACKS[GameSettings.track])
	var road := (load(Atmosphere.LOOKS[GameSettings.look]) as LookPreset).road()
	var mine := LapRecords.read(LapRecords.key(track, GameSettings.CARS[GameSettings.car], road)).get("time", -1.0) as float
	var best := -1.0
	for p: String in GameSettings.CARS:
		var t := LapRecords.read(LapRecords.key(track, p, road)).get("time", -1.0) as float
		if t > 0.0 and (best < 0.0 or t < best):
			best = t
	_facts_text = [["LENGTH", "%.1f km" % (float(_facts.get_meta("length", 0.0)) / 1000.0), UiStyle.WHITE],
			["YOUR BEST", Circuit.format_time(mine), UiStyle.YELLOW if mine > 0.0 else UiStyle.dim(0.6)],
			["BEST OF ANY CAR", Circuit.format_time(best), UiStyle.WHITE if best > 0.0 else UiStyle.dim(0.6)]]
	_facts.queue_redraw()


func _draw_facts() -> void:
	if _map == null:
		return
	var x := 0.0
	for f: Array in _facts_text:
		UiStyle.text(_facts, UiStyle.label_font(), Vector2(x, 10), f[0], 7, UiStyle.dim(0.65))
		UiStyle.text(_facts, UiStyle.font(500), Vector2(x, 30), f[1], 15, f[2])
		x += 110.0


func _is_trial() -> bool:
	return GameSettings.mode == GameSettings.Mode.TRIAL


func _choose_track(i: int) -> void:
	if i == GameSettings.track:
		return
	GameSettings.track = i
	track_chosen.emit()


## Dims what does not apply, and keeps the rows in step with the settings.
func _mark() -> void:
	var racing := GameSettings.race_length > 0
	var rivals := GameSettings.rival_count() > 0
	_rivals.modulate.a = 1.0 if racing else 0.4            # practice has no opponents
	_level.modulate.a = 1.0 if racing else 0.4
	_field.modulate.a = 1.0 if rivals else 0.4
	# Only a race with opponents and one player has a grid to qualify for
	_quali.modulate.a = 1.0 if rivals and GameSettings.players == 1 else 0.4
	# Only a race has a weather to change: practice and the time trial keep theirs, for the records
	_weather_row.modulate.a = 1.0 if racing else 0.4
	_note_facts()
