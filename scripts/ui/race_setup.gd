class_name RaceSetup
extends Control
## The screen before a race: circuit, laps, opponents, the car, the weather and the start. In a time trial the medals
## take the place of laps and opponents; in split screen player two chooses a car here.

signal car_wanted                 ## the card of the car was pressed
signal weather_wanted
signal start_wanted
signal track_chosen               ## GameSettings.track changed: the world has to be built again

enum Focus { CAR, WEATHER, START }

var _main: HBoxContainer          # the car, the time and weather, and the start
var _tracks: HBoxContainer
var _laps: HBoxContainer
var _rivals: HBoxContainer
var _rival_buttons: Array[MenuCard] = []
var _quali: MenuCard
var _weather: MenuCard
var _fields: HBoxContainer
var _medals := MedalPanel.new()
var _car_of_two: OptionRow


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_main = MenuCard.row(self, 172.0)
	for entry: Array in [["", car_wanted], ["", weather_wanted], ["START", start_wanted]]:
		var c := MenuCard.new(entry[0], Vector2(150, 172))
		c.pressed.connect((entry[1] as Signal).emit)
		_main.add_child(c)
	(_main.get_child(Focus.START) as MenuCard).go = true

	_laps = MenuCard.row(self, 44.0, 184.0)
	for i in GameSettings.LAP_NAMES.size():
		var c := MenuCard.small(GameSettings.LAP_NAMES[i], 120)
		c.focus_entered.connect(_on_lap_focus.bind(i))
		c.pressed.connect(func() -> void:
			_choose_laps(i)
			(_main.get_child(Focus.START) as Control).grab_focus())
		_laps.add_child(c)
	_fields = MenuCard.row(self, 44.0, 184.0)            # to the right of the laps
	_fields.offset_left += GameSettings.LAP_NAMES.size() * 132.0 + 24.0
	for i in GameSettings.FIELD_NAMES.size():
		var c := MenuCard.small(GameSettings.FIELD_NAMES[i], 100)
		c.pressed.connect(_choose_field.bind(i))
		_fields.add_child(c)

	_rivals = MenuCard.row(self, 44.0, 236.0)
	var count := GameSettings.RIVAL_NAMES.size()
	for i in count + GameSettings.LEVEL_NAMES.size():
		if i == count:
			var space := Control.new()
			space.custom_minimum_size.x = 24.0
			_rivals.add_child(space)
		var c := MenuCard.small(GameSettings.RIVAL_NAMES[i], 120) if i < count else MenuCard.small(GameSettings.LEVEL_NAMES[i - count], 100)
		c.pressed.connect(_choose_rivals.bind(i))
		_rival_buttons.append(c)
		_rivals.add_child(c)
	var gap := Control.new()
	gap.custom_minimum_size.x = 24.0
	_rivals.add_child(gap)
	_quali = MenuCard.small("Qualifying", 120)
	_quali.pressed.connect(func() -> void:
		GameSettings.qualifying = not GameSettings.qualifying
		GameSettings.save_all()
		_mark())
	_rivals.add_child(_quali)
	_weather = MenuCard.small("Weather changes", 150)
	_weather.pressed.connect(func() -> void:
		GameSettings.changing_weather = not GameSettings.changing_weather
		GameSettings.save_all()
		_mark())
	_rivals.add_child(_weather)

	_tracks = MenuCard.row(self, 44.0, 288.0)            # on top: the circuit is the first thing to choose
	for i in GameSettings.TRACKS.size():
		var c := MenuCard.small((load(GameSettings.TRACKS[i]) as TrackSpec).label, 120)
		c.pressed.connect(_choose_track.bind(i))
		_tracks.add_child(c)

	var above := MenuCard.row(self, MedalPanel.H, 186.0)      # where the opponents and laps are in a race
	above.mouse_filter = Control.MOUSE_FILTER_IGNORE
	above.add_child(_medals)

	_car_of_two = OptionRow.new("Player two drives", GameSettings.CARS.map(func(p: String) -> String: return (load(p) as CarSpec).label),
			GameSettings.car2)
	_car_of_two.skip = GameSettings.missing_cars()
	_car_of_two.slab = true
	_car_of_two.anchor_top = 1.0
	_car_of_two.anchor_bottom = 1.0
	_car_of_two.offset_left = MenuCard.MARGIN
	_car_of_two.offset_right = MenuCard.MARGIN + 560.0
	_car_of_two.offset_top = -72.0 - 340.0 - 40.0        # above the circuits
	_car_of_two.offset_bottom = -72.0 - 340.0
	_car_of_two.changed.connect(func(i: int) -> void:
		GameSettings.car2 = i
		GameSettings.save_all())
	add_child(_car_of_two)
	_car_of_two.focus_neighbor_bottom = _car_of_two.get_path_to(_tracks.get_child(0))


## Call it once this is on screen. Online there are no computer opponents, but the weather can change.
func open(focus: Focus, online: bool) -> void:
	var trial := _is_trial()
	var split := GameSettings.players == 2
	_laps.visible = not trial
	_rivals.visible = not trial
	for c in _rivals.get_children():       # online: only the weather card, the host's choice for everybody
		(c as Control).visible = not online or c == _weather
	_fields.visible = not trial and not online
	_medals.visible = trial
	_car_of_two.visible = split
	for c in _tracks.get_children():       # up from the circuits reaches player two's car
		(c as Control).focus_neighbor_top = c.get_path_to(_car_of_two) if split else NodePath("")
	_mark()
	if trial:
		var look: LookPreset = load(Atmosphere.LOOKS[GameSettings.look])
		_medals.show_for(load(GameSettings.TRACKS[GameSettings.track]), GameSettings.CARS[GameSettings.car], look.road())
	var car := _main.get_child(Focus.CAR) as MenuCard
	car.caption = "Car:  " + (load(GameSettings.CARS[GameSettings.car]) as CarSpec).label
	car.picture = GaragePanel.picture_of(GameSettings.car)
	var sky := _main.get_child(Focus.WEATHER) as MenuCard
	sky.caption = "Conditions:  " + GameSettings.LOOK_NAMES[GameSettings.look]
	sky.picture = WeatherPicker.picture(GameSettings.look)
	(_main.get_child(focus) as Control).grab_focus()


func _is_trial() -> bool:
	return GameSettings.mode == GameSettings.Mode.TRIAL


func _choose_laps(i: int) -> void:
	GameSettings.race_length = i
	GameSettings.save_all()
	_mark()


## Walking along the row with the keys chooses; the mouse has to click, as it crosses this row on its way down.
func _on_lap_focus(i: int) -> void:
	if Input.is_action_pressed("ui_left") or Input.is_action_pressed("ui_right"):
		_choose_laps(i)


## The first cards are how many opponents, the others how good they are.
func _choose_rivals(i: int) -> void:
	if i < GameSettings.RIVAL_NAMES.size():
		GameSettings.rivals = i
	else:
		GameSettings.level = i - GameSettings.RIVAL_NAMES.size()
	GameSettings.save_all()
	_mark()


func _choose_track(i: int) -> void:
	if i == GameSettings.track:
		return
	GameSettings.track = i
	GameSettings.save_all()
	track_chosen.emit()


func _choose_field(i: int) -> void:
	GameSettings.opponents = i
	GameSettings.save_all()
	_mark()


## Marks what is chosen, and says where up and down lead.
func _mark() -> void:
	for n in _tracks.get_child_count():
		(_tracks.get_child(n) as MenuCard).marked = n == GameSettings.track
	for n in _fields.get_child_count():
		var c := _fields.get_child(n) as MenuCard
		c.marked = n == GameSettings.opponents
		c.modulate.a = 1.0 if GameSettings.rival_count() > 0 else 0.4
	for n in _rival_buttons.size():
		var count := GameSettings.RIVAL_NAMES.size()
		_rival_buttons[n].marked = n == GameSettings.rivals or n - count == GameSettings.level
		# Practice has no opponents
		_rival_buttons[n].modulate.a = 1.0 if GameSettings.race_length > 0 else 0.4
	_quali.marked = GameSettings.qualifying
	# Only a race with opponents and one player has a grid to qualify for
	_quali.modulate.a = 1.0 if GameSettings.rival_count() > 0 and GameSettings.players == 1 else 0.4
	_weather.marked = GameSettings.changing_weather
	# Only a race has a weather to change: practice and the time trial keep theirs, for the records
	_weather.modulate.a = 1.0 if GameSettings.race_length > 0 else 0.4
	for n in _laps.get_child_count():
		(_laps.get_child(n) as MenuCard).marked = n == GameSettings.race_length
	var start := _main.get_child(Focus.START)
	for c: Control in _main.get_children():
		c.focus_neighbor_top = c.get_path_to(_tracks.get_child(GameSettings.track) if _is_trial() else _laps.get_child(GameSettings.race_length))
	for c: Control in _tracks.get_children():
		c.focus_neighbor_bottom = c.get_path_to(start) if _is_trial() else NodePath("")
	for c: Control in _laps.get_children() + _fields.get_children():
		c.focus_neighbor_bottom = c.get_path_to(start)
