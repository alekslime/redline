class_name WeatherPicker
extends Control
## Time of day and weather. The track behind fills the screen and shows the choice at once; at the top left its name,
## what it means and three bars (grip, sight, light), at the bottom one slim strip: the times, then the weathers.
## Walking along the strip chooses; Enter takes it.

signal previewed(look: int)
signal chosen(look: int)

const CARD := Vector2(86, 72)

var _time := 0                   # shown now; chosen once you leave with Enter
var _weather := 0
var _times := HBoxContainer.new()
var _weathers := HBoxContainer.new()
var _about := Control.new()      # the name, the words and the bars


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation", 22)
	strip.anchor_top = 1.0
	strip.anchor_bottom = 1.0
	strip.offset_left = MenuCard.MARGIN
	strip.offset_top = -66.0 - CARD.y - 14.0
	strip.offset_bottom = -66.0
	add_child(strip)
	for part: Array in [["TIME OF DAY", _times], ["WEATHER", _weathers]]:
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 6)
		var head := Label.new()
		head.text = part[0]
		head.add_theme_font_override("font", UiStyle.label_font())
		head.add_theme_font_size_override("font_size", 7)
		head.add_theme_color_override("font_color", UiStyle.dim(0.7))
		column.add_child(head)
		(part[1] as HBoxContainer).add_theme_constant_override("separation", 10)
		column.add_child(part[1])
		strip.add_child(column)
		if part[1] == _times:
			var line := ColorRect.new()          # between the two groups
			line.color = UiStyle.dim(0.2)
			line.custom_minimum_size = Vector2(1, CARD.y)
			line.size_flags_vertical = Control.SIZE_SHRINK_END
			strip.add_child(line)
	for i in GameSettings.TIME_NAMES.size():
		var c := MenuCard.new(GameSettings.TIME_NAMES[i], CARD)
		c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		c.focus_entered.connect(_on_focus.bind(i, -1))
		c.pressed.connect(func() -> void: chosen.emit(GameSettings.LOOK_OF[i][_weather]))
		_times.add_child(c)
	for i in GameSettings.WEATHER_NAMES.size():
		var c := MenuCard.new(GameSettings.WEATHER_NAMES[i], CARD)
		c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		c.focus_entered.connect(_on_focus.bind(-1, i))
		c.pressed.connect(func() -> void: chosen.emit(GameSettings.LOOK_OF[_time][i]))
		_weathers.add_child(c)
	_about.position = Vector2(MenuCard.MARGIN, 104.0)
	_about.size = Vector2(400, 150)
	_about.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_about.draw.connect(_draw_about)
	add_child(_about)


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
	for n in _weathers.get_child_count():
		var c := _weathers.get_child(n) as MenuCard
		c.marked = n == _weather
		c.picture = picture(GameSettings.LOOK_OF[_time][n])
	_about.queue_redraw()


## What the look means for driving: [words, grip, sight, light].
func _meaning() -> Array:
	var sun: String = ["High sun", "Low sun", "Dark, floodlights on"][_time]
	var road: String = ["Dry road", "Grey sky, dry road", "Wet road", "Snow on the road"][_weather]
	var words := "%s  ·  %s" % [sun, road]
	if _time > 0 and (_time == 2 or _weather >= 2):
		words += "  ·  Headlights on"
	var grip: float = [1.0, 0.95, 0.62, 0.4][_weather]
	var sight: float = [1.0, 0.85, 0.55, 0.5][_weather] * [1.0, 0.9, 0.6][_time]
	var light: float = [1.0, 0.6, 0.3][_time] * [1.0, 0.8, 0.75, 0.85][_weather]
	return [words, grip, sight, light]


func _draw_about() -> void:
	var name := "%s, %s" % [GameSettings.TIME_NAMES[_time], GameSettings.WEATHER_NAMES[_weather]]
	UiStyle.text(_about, UiStyle.font(600, false, 1), Vector2(0, 34), name.to_upper(), 36)
	var m := _meaning()
	UiStyle.text(_about, UiStyle.label_font(), Vector2(0, 54), (m[0] as String).to_upper(), 8, UiStyle.dim(0.8))
	for i in 3:
		var y := 78.0 + i * 13.0
		UiStyle.text(_about, UiStyle.label_font(), Vector2(0, y + 3.0), ["GRIP", "SIGHT", "LIGHT"][i], 7, UiStyle.dim(0.65))
		_about.draw_rect(Rect2(40, y, 100, 1.5), UiStyle.dim(0.2))
		_about.draw_rect(Rect2(40, y, 100.0 * m[i + 1], 1.5), UiStyle.WHITE)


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
