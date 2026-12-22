class_name WeatherPicker
extends Control
## Every time of day in every weather: two rows of cards. The track behind them shows the choice at once.

signal previewed(look: int)
signal chosen(look: int)

var _time := 0                   # shown now; chosen once you leave with Enter
var _weather := 0
var _times: HBoxContainer
var _weathers: HBoxContainer


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_times = MenuCard.row(self, 150.0, 174.0)
	for i in GameSettings.TIME_NAMES.size():
		var c := MenuCard.new(GameSettings.TIME_NAMES[i], Vector2(150, 150))
		c.focus_entered.connect(_on_focus.bind(i, -1))
		c.pressed.connect(func() -> void:
			_set_weather(i, -1)
			(_weathers.get_child(_weather) as Control).grab_focus())
		_times.add_child(c)
	_weathers = MenuCard.row(self, 150.0)
	for i in GameSettings.WEATHER_NAMES.size():
		var c := MenuCard.new(GameSettings.WEATHER_NAMES[i], Vector2(150, 150))
		c.focus_entered.connect(_on_focus.bind(-1, i))
		c.pressed.connect(func() -> void:
			_weather = i
			chosen.emit(GameSettings.LOOK_OF[_time][_weather]))
		_weathers.add_child(c)


## Begins with the look in use. Call it once this is on screen.
func open() -> void:
	var now := GameSettings.time_and_weather(GameSettings.look)
	_time = now[0]
	_weather = now[1]
	_fill()
	(_weathers.get_child(_weather) as Control).grab_focus()


## The picture of a look on the chosen circuit.
static func picture(look: int) -> Texture2D:
	var path := (load(GameSettings.TRACKS[GameSettings.track]) as TrackSpec).cards % look
	return load(path) if ResourceLoader.exists(path) else null


func _fill() -> void:
	for n in _times.get_child_count():
		var c := _times.get_child(n) as MenuCard
		c.marked = n == _time
		c.picture = picture(GameSettings.LOOK_OF[n][_weather])
		c.focus_neighbor_bottom = c.get_path_to(_weathers.get_child(_weather))
	for n in _weathers.get_child_count():
		var c := _weathers.get_child(n) as MenuCard
		c.marked = n == _weather
		c.picture = picture(GameSettings.LOOK_OF[_time][n])
		c.focus_neighbor_top = c.get_path_to(_times.get_child(_time))


## Walking with the keys chooses; the mouse has to click, as it crosses the cards on its way.
func _on_focus(time: int, weather: int) -> void:
	if Input.is_action_pressed("ui_left") or Input.is_action_pressed("ui_right"):
		_set_weather(time, weather)


## -1 = as it is.
func _set_weather(time: int, weather: int) -> void:
	_time = time if time >= 0 else _time
	_weather = weather if weather >= 0 else _weather
	_fill()
	var want: int = GameSettings.LOOK_OF[_time][_weather]
	await get_tree().create_timer(0.18).timeout          # running along the cards does not relight the track at every one
	if is_visible_in_tree() and want == GameSettings.LOOK_OF[_time][_weather]:
		previewed.emit(want)
