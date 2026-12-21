class_name MenuSystem
extends CanvasLayer
## Main menu, conditions, garage, pause menu and settings, built in code like the rest of the HUD.
## test_track.gd creates it, calls show_main() (or start_game()) and listens to the signals.
## It pauses the game tree while a menu is open. Esc = pause / back.
## Sizes are for the 1152x648 base window; the project's canvas_items stretch scales them.

signal view_changed(view: View)
signal start_requested
signal resume_requested
signal restart_requested
signal main_menu_requested
signal track_chosen                       ## GameSettings.track changed: the world has to be built again
signal round_called                       ## the next race of the championship
signal option_changed(key: String, value)   ## "tc" "abs" "esp" "manual" "mph" "look" "quality" "resolution" "blur" (the rest is applied here)
signal look_previewed(index: int)           ## shown behind the menu, not chosen yet
signal paint_previewed(index: int)
signal car_previewed(index: int)            ## index into GameSettings.CARS

enum View { NONE, MAIN, CONDITIONS, GARAGE, PAUSE, SETTINGS, RESULTS, PHOTO, ONLINE, LOBBY, WEATHER, CHAMPIONSHIP }

@export var car: Car
var net: Net                  ## the online connection (test_track.gd sets it)
var world_runs := false       ## an online race: the menus do not stop it
var rivals: Rivals            ## the opponents, for the results
@export var subtitle := ""

const MARGIN := 64.0
const MOST_PAINTS := 8          ## a car has at most this many, its livery included
const PANEL_X := 400.0          ## left edge of the settings panel

var screen := View.NONE

var _return_to := View.MAIN
var _root: Control
var _shade: TextureRect         # darkens the left side, so text reads on any background
var _foot: TextureRect          # the same for the bottom, behind the cards
var _head: TextureRect         # and for the top, behind the title
var _dim: ColorRect
var _cover: ColorRect           # black with the logo, while loading and between menu and race
var _cover_text: Label
var _logo: TextureRect
var _title: Label
var _sub: Label
var _hint: Label
var _list: MenuList
var _panel: PanelContainer
var _race_cards: HBoxContainer    # the car, the time and weather, and the start
var _time_cards: HBoxContainer
var _weather_cards: HBoxContainer
var _track_loaded := GameSettings.track      # the circuit this menu was built with
var _medals: MedalPanel
var _round_cards: HBoxContainer   # the races of the championship
var _season: VBoxContainer        # its options, before it begins
var _time := 0                   # shown on the weather screen; chosen once you leave it with Enter
var _weather := 0
var _home := View.MAIN           # where the car selection goes back to
var _lap_cards: HBoxContainer
var _rival_cards: HBoxContainer
var _rival_buttons: Array[MenuCard] = []
var _table: ResultTable
var _paint_cards: HBoxContainer
var _field_cards: HBoxContainer
var _track_cards: HBoxContainer
var _p2_row: OptionRow           # player two's car, on the race screen in split screen
var _car_cards: HBoxContainer
var _car_strip: ScrollContainer  # the cards are wider than the screen
var _facts: CarFacts
var _car_shown := 0             # in the garage; chosen once Enter is pressed
var _pages: Array[Control] = []
var _online_box: PanelContainer # your name and the address, or who is in the lobby
var _fields: VBoxContainer
var _people: GridContainer
var _status: Label
var _toggles := {}              # option key -> OptionRow
var _key_rows := {}             # action -> OptionRow
var _capturing := ""
var _tween: Tween
var _cover_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS    # keep working while the game is paused
	layer = 10
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var theme := Theme.new()
	theme.default_font = UiStyle.font(500)
	theme.default_font_size = 18
	theme.set_color("font_color", "Label", UiStyle.WHITE)
	_root.theme = theme
	add_child(_root)
	add_child(UiSounds.new())
	get_viewport().gui_focus_changed.connect(_on_focus_moved)
	_build_background()
	_build_text()
	_build_settings()
	_build_cards()
	_build_online()
	_build_cover()
	_root.visible = false


# ------------------------------------------------------------------ public

func show_main() -> void:
	if net and net.active():
		show_lobby()             # connected: the lobby is home until you leave it
		return
	if GameSettings.players != 1:
		GameSettings.players = 1
		GameSettings.setup_inputs()
	_end_mode()
	_home = View.MAIN
	_open(View.MAIN, "", subtitle, [
		["RACE", show_conditions],
		["CHAMPIONSHIP", show_championship],
		["TIME TRIAL", _time_trial],
		["SPLIT SCREEN", _split_screen],
		["ONLINE", show_online],
		["GARAGE", show_garage],
		["SETTINGS", show_settings],
		["QUIT", _quit],
	])


func _is_online() -> bool:
	return net != null and net.active()


## Back to your own settings, and the world behind the menu shows them. The circuit that is loaded stays.
func _end_mode() -> void:
	var lent := GameSettings.mode != GameSettings.Mode.RACE
	GameSettings.mode = GameSettings.Mode.RACE
	GameSettings.give_back()
	GameSettings.track = _track_loaded
	if lent:
		car_previewed.emit(GameSettings.car)
		look_previewed.emit(GameSettings.look)


## Alone against the clock, for a medal.
func _time_trial() -> void:
	GameSettings.mode = GameSettings.Mode.TRIAL
	GameSettings.lend(GameSettings.ALONE)
	show_conditions()


## Before the season its options, during it the table, at the end who has won.
func show_championship() -> void:
	_end_mode()                # a season only lends its settings while one of its races runs
	_home = View.CHAMPIONSHIP
	var entries := []
	var head := "CHAMPIONSHIP"
	var sub := "%d RACES AGAINST THE SAME NINE DRIVERS" % Championship.ROUNDS.size()
	if not Championship.running:
		entries = [["START", _start_season], ["CHOOSE CAR", show_garage.bind(View.CHAMPIONSHIP)], ["MAIN MENU", show_main]]
		sub += "      %s" % (load(GameSettings.CARS[GameSettings.car]) as CarSpec).label.to_upper()
	elif Championship.is_over():
		var place := Championship.standing()
		head = "CHAMPION" if place == 1 else "%s IN THE CHAMPIONSHIP" % nth(place)
		sub = "FINAL TABLE"
		entries = [["NEW SEASON", _end_season], ["MAIN MENU", show_main]]
	else:
		var r: Array = Championship.ROUNDS[Championship.round]
		sub = "RACE %d OF %d      %s      %s" % [Championship.round + 1, Championship.ROUNDS.size(),
				(load(GameSettings.TRACKS[r[0]]) as TrackSpec).label.to_upper(), GameSettings.LOOK_NAMES[r[1]].to_upper()]
		entries = [["RACE", _call_round], ["GIVE UP", _ask_give_up], ["MAIN MENU", show_main]]
	_table.show_points(Championship.table())
	_open(View.CHAMPIONSHIP, head, sub, entries)
	for n in _round_cards.get_child_count():
		var c := _round_cards.get_child(n) as MenuCard
		var driven := Championship.running and n < Championship.places.size()
		c.caption = "%d  %s" % [n + 1, (load(GameSettings.TRACKS[Championship.ROUNDS[n][0]]) as TrackSpec).label]
		if driven:
			c.caption += "   P%d" % Championship.places[n]
		c.lit = not Championship.running or n == Championship.round
		c.marked = Championship.running and n == Championship.round


func _start_season() -> void:
	Championship.start()
	_call_round()


func _ask_give_up() -> void:
	_open(View.CHAMPIONSHIP, "GIVE UP?", "YOUR POINTS ARE LOST", [["KEEP RACING", show_championship], ["GIVE UP", _end_season]])


func _end_season() -> void:
	Championship.give_up()
	show_championship()


func _call_round() -> void:
	GameSettings.mode = GameSettings.Mode.CHAMPIONSHIP
	round_called.emit()


static func nth(place: int) -> String:
	return ["1ST", "2ND", "3RD"][place - 1] if place < 4 else "%dTH" % place


## Host or join. `why` tells what went wrong the last time.
func show_online(why := "") -> void:
	_status.text = why
	_open(View.ONLINE, "ONLINE", "", [
		["HOST A RACE", _host],
		["JOIN", _join],
		["BACK", _leave_online],
	])


## Also stops a join that has no answer yet.
func _leave_online() -> void:
	net.leave()
	show_main()


func _host() -> void:
	var wrong := net.host()
	if wrong != "":
		_status.text = wrong
	else:
		show_lobby()


func _join() -> void:
	GameSettings.save_all()
	var wrong := net.join(GameSettings.last_address)
	_status.text = wrong if wrong != "" else "Connecting ..."


## Everybody who is connected. The host goes on to the race screen from here.
func show_lobby() -> void:
	GameSettings.save_all()
	var entries := [["GARAGE", show_garage], ["LEAVE", net.leave]]
	if net.hosting():
		entries.push_front(["SET UP RACE", show_conditions])
	_status.text = "Others join with this address:  %s" % "   or   ".join(Net.addresses()) if net.hosting() \
			else "The host chooses the race and starts it"
	_open(View.LOBBY, "LOBBY", "", entries)
	net.tell_me()
	refresh_people()


func refresh_people() -> void:
	if screen == View.ONLINE and net.people.size() > 0 and not net.hosting():
		show_lobby()
		return
	for c in _people.get_children():
		c.queue_free()
	for id in net.people:
		var who: Dictionary = net.people[id]
		for text: String in [who.name, (load(GameSettings.CARS[who.car]) as CarSpec).label, "Host" if id == 1 else ""]:
			var l := Label.new()
			l.text = text
			l.custom_minimum_size.x = 190.0 if text != "" else 0.0
			l.add_theme_color_override("font_color", UiStyle.WHITE if id == net.my_id() else UiStyle.dim(0.7))
			_people.add_child(l)


## Online the others may still be driving when you have finished.
func refresh_results() -> void:
	if screen == View.RESULTS and rivals and rivals.active():
		_table.show_order(rivals)
		_list.position.y = _table.position.y + _table.size.y + 18.0


func _build_online() -> void:
	_online_box = PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = UiStyle.slab(0.9)
	s.set_content_margin_all(22.0)
	_online_box.add_theme_stylebox_override("panel", s)
	_online_box.position = Vector2(PANEL_X, 178.0)
	_online_box.custom_minimum_size = Vector2(560.0, 0.0)
	_root.add_child(_online_box)
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 14)
	_online_box.add_child(all)
	_fields = VBoxContainer.new()
	_fields.add_theme_constant_override("separation", 8)
	all.add_child(_fields)
	_add_field("Your name", GameSettings.player_name, Net.NAME_LENGTH, func(t: String) -> void: GameSettings.player_name = t)
	_add_field("Address of the host (only to join)", GameSettings.last_address, 60, func(t: String) -> void: GameSettings.last_address = t)
	_people = GridContainer.new()
	_people.columns = 3
	all.add_child(_people)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_font_size_override("font_size", 16)
	_status.add_theme_color_override("font_color", UiStyle.dim(0.6))
	all.add_child(_status)


func _add_field(text: String, value: String, most: int, changed: Callable) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", UiStyle.dim(0.6))
	_fields.add_child(l)
	var e := LineEdit.new()
	e.text = value
	e.max_length = most
	e.custom_minimum_size.y = 40.0
	for state in ["normal", "focus"]:
		var b := StyleBoxFlat.new()
		b.bg_color = UiStyle.dim(0.06 if state == "normal" else 0.12)
		b.content_margin_left = 14.0
		b.content_margin_right = 14.0
		b.border_width_left = 0 if state == "normal" else 4
		b.border_color = UiStyle.RED_LIT
		e.add_theme_stylebox_override(state, b)
	e.text_changed.connect(changed)
	_fields.add_child(e)


## Two players on one screen: the same race screen, with a choice of car for player two.
func _split_screen() -> void:
	GameSettings.players = 2
	GameSettings.setup_inputs()
	show_conditions()


func _is_trial() -> bool:
	return GameSettings.mode == GameSettings.Mode.TRIAL


## `focus`: 0 = the car, 1 = time and weather, 2 = start.
func show_conditions(focus := 2) -> void:
	_open(View.CONDITIONS, "ONLINE RACE" if _is_online() else "SPLIT SCREEN" if GameSettings.players == 2 else "TIME TRIAL" if _is_trial() else "RACE", subtitle, [])
	for c in _track_cards.get_children():       # up from the circuits reaches player two's car
		(c as Control).focus_neighbor_top = c.get_path_to(_p2_row) if GameSettings.players == 2 else NodePath("")
	_home = View.CONDITIONS
	_mark_laps()
	if _is_trial():
		var look: LookPreset = load(Atmosphere.LOOKS[GameSettings.look])
		_medals.show_for(load(GameSettings.TRACKS[GameSettings.track]), GameSettings.CARS[GameSettings.car], look.road())
	_fill_race_cards()
	_race_cards.get_child(focus).grab_focus()


## Every time of day in every weather. The track behind the cards shows it at once.
func show_weather() -> void:
	var now := GameSettings.time_and_weather(GameSettings.look)
	_time = now[0]
	_weather = now[1]
	_open(View.WEATHER, "TIME AND WEATHER", "", [])
	_fill_weather()
	(_weather_cards.get_child(_weather) as Control).grab_focus()


func _fill_weather() -> void:
	for n in _time_cards.get_child_count():
		var c := _time_cards.get_child(n) as MenuCard
		c.marked = n == _time
		c.picture = _look_picture(GameSettings.LOOK_OF[n][_weather])
		c.focus_neighbor_bottom = c.get_path_to(_weather_cards.get_child(_weather))
	for n in _weather_cards.get_child_count():
		var c := _weather_cards.get_child(n) as MenuCard
		c.marked = n == _weather
		c.picture = _look_picture(GameSettings.LOOK_OF[_time][n])
		c.focus_neighbor_top = c.get_path_to(_time_cards.get_child(_time))


## Walking with the keys chooses; the mouse has to click, as it crosses the cards on its way.
func _on_weather_focus(time: int, weather: int) -> void:
	if Input.is_action_pressed("ui_left") or Input.is_action_pressed("ui_right"):
		_set_weather(time, weather)


## -1 = as it is.
func _set_weather(time: int, weather: int) -> void:
	_time = time if time >= 0 else _time
	_weather = weather if weather >= 0 else _weather
	_fill_weather()
	var want: int = GameSettings.LOOK_OF[_time][_weather]
	await get_tree().create_timer(0.18).timeout          # running along the cards does not relight the track at every one
	if screen == View.WEATHER and want == GameSettings.LOOK_OF[_time][_weather]:
		look_previewed.emit(want)


func _keep_weather() -> void:
	GameSettings.look = GameSettings.LOOK_OF[_time][_weather]
	GameSettings.save_all()
	option_changed.emit("look", GameSettings.look)
	show_conditions(1)


func _look_picture(i: int) -> Texture2D:
	var path := (load(GameSettings.TRACKS[GameSettings.track]) as TrackSpec).cards % i
	return load(path) if ResourceLoader.exists(path) else null


func _fill_race_cards() -> void:
	var car_card := _race_cards.get_child(0) as MenuCard
	var spec := load(GameSettings.CARS[GameSettings.car]) as CarSpec
	car_card.caption = "Car:  " + spec.label
	car_card.picture = _picture_of(GameSettings.car)
	var sky := _race_cards.get_child(1) as MenuCard
	sky.caption = "Conditions:  " + GameSettings.LOOK_NAMES[GameSettings.look]
	sky.picture = _look_picture(GameSettings.look)


## `from`: the screen it goes back to.
func show_garage(from := View.MAIN) -> void:
	_home = from
	_open(View.GARAGE, "CAR SELECTION", "", [])
	_mark_car(GameSettings.car)
	_focus_car()
	# Loading the big model takes seconds, so it starts before anybody asks for it
	for path in GameSettings.CARS:
		ResourceLoader.load_threaded_request((load(path) as CarSpec).model_path)


## The race is over. `lap_times` in order, `total` from the start lights to the flag.
func show_results(lap_times: Array[float], total: float) -> void:
	var head := "FINISHED"
	if rivals and rivals.active() and rivals.players.size() > 1:
		_table.show_order(rivals)
		var ahead := 0 if rivals.place(0) < rivals.place(1) else 1
		head = "PLAYER %d WINS" % (ahead + 1) if rivals.place(ahead) == 1 else "PLAYER %d AHEAD" % (ahead + 1)
	elif rivals and rivals.active():
		_table.show_order(rivals)
		head = "YOU WIN" if rivals.place() == 1 else "YOU FINISHED %s" % nth(rivals.place())
	else:
		_table.show_times(lap_times, total)
	_open(View.RESULTS, head, "%s      %s      %s" % [subtitle, car.spec.label.to_upper(), GameSettings.LOOK_NAMES[GameSettings.look].to_upper()],
			[["LOBBY", _to_main]] if world_runs else
			[["CONTINUE", _to_main]] if GameSettings.mode == GameSettings.Mode.CHAMPIONSHIP else [["RACE AGAIN", _restart], ["MAIN MENU", _to_main]])
	if GameSettings.mode == GameSettings.Mode.CHAMPIONSHIP:
		var names: Array[String] = []
		for who in rivals.order:
			names.append(who.name)
		Championship.score(names)


func show_pause() -> void:
	if world_runs:
		_open(View.PAUSE, "MENU", "The race goes on", [["RESUME", _resume], ["SETTINGS", show_settings], ["LOBBY", _to_main]])
		return
	_open(View.PAUSE, "PAUSED", subtitle, [
		["RESUME", _resume],
		["PHOTO MODE", _photo],
		["RESTART", _restart],
		["SETTINGS", show_settings],
		["CHAMPIONSHIP" if GameSettings.mode == GameSettings.Mode.CHAMPIONSHIP else "MAIN MENU", _to_main],
		["QUIT", _quit],
	])


func show_settings() -> void:
	_return_to = View.PAUSE if screen == View.PAUSE else View.MAIN
	_open(View.SETTINGS, "SETTINGS", "", [
		["DRIVING", _show_page.bind(0, true)],
		["CONTROLS", _show_page.bind(1, true)],
		["AUDIO", _show_page.bind(2, true)],
		["VIDEO", _show_page.bind(3, true)],
		["BACK", _close_settings],
	])
	_sync_toggles()
	_show_page(0, false)


## Closes any menu and unpauses.
func start_game() -> void:
	var first := screen != View.NONE and screen != View.PAUSE and screen != View.RESULTS
	_close()
	_cover.modulate.a = 1.0
	fade_cover()
	if first:
		start_requested.emit()


## Black with the logo, at once, and a line below it when it may take long. fade_cover() takes it away.
func show_cover(text := "") -> void:
	_cover_text.text = text
	if _cover_tween:
		_cover_tween.kill()
	_cover.visible = true
	_cover.modulate.a = 1.0


func fade_cover(seconds := 0.6) -> void:
	if _cover_tween:
		_cover_tween.kill()
	_cover.visible = true
	_cover_tween = create_tween()
	_cover_tween.tween_property(_cover, "modulate:a", 0.0, seconds).set_trans(Tween.TRANS_SINE)
	_cover_tween.tween_callback(_cover.hide)


# ------------------------------------------------------------------ input

func _input(event: InputEvent) -> void:
	if _cover.visible and _cover.modulate.a > 0.9:
		return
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
		if screen != View.NONE and screen != View.PHOTO:
			UiSounds.play("ui_back")
		match screen:
			View.NONE:
				show_pause()
			View.PAUSE:
				_resume()
			View.PHOTO:
				show_pause()
			View.SETTINGS:
				_back_in_settings()
			View.CONDITIONS:
				show_main()
			View.WEATHER:
				look_previewed.emit(GameSettings.look)     # nothing was chosen
				show_conditions(1)
			View.CHAMPIONSHIP:
				show_main()
			View.RESULTS:
				_to_main()
			View.ONLINE:
				_leave_online()
			View.GARAGE:
				car_previewed.emit(GameSettings.car)       # with its own colour
				_leave_garage()
			_:
				return
		get_viewport().set_input_as_handled()


# ------------------------------------------------------------------ actions

func _resume() -> void:
	_close()
	resume_requested.emit()


func _restart() -> void:
	restart_requested.emit()


func _to_main() -> void:
	main_menu_requested.emit()


func _quit() -> void:
	get_tree().quit()


## The menu steps aside while the game stays paused; test_track.gd opens photo_mode.gd. Esc comes back here.
func _photo() -> void:
	screen = View.PHOTO
	_root.visible = false
	var f := get_viewport().gui_get_focus_owner()
	if f:
		f.release_focus()
	view_changed.emit(screen)


## Moving between buttons ticks; pressing one is heard through the BaseButton it is.
func _on_focus_moved(c: Control) -> void:
	if not _root.visible or not c.is_visible_in_tree():
		return
	var b := c as BaseButton
	if b and not b.pressed.is_connected(_on_any_press):
		b.pressed.connect(_on_any_press)
	_tick.call_deferred("ui_car" if c.get_parent() == _car_cards else "ui_move")


## Later in the frame: a button that opens a screen moves the focus before its press is heard.
func _tick(sound: String) -> void:
	if not UiSounds.just_chose():        # a new screen putting its first button in focus is heard as the choice only
		UiSounds.play(sound)


func _on_any_press() -> void:
	UiSounds.play("ui_confirm")


func _close() -> void:
	screen = View.NONE
	_capturing = ""
	_root.visible = false
	var f := get_viewport().gui_get_focus_owner()
	if f:
		f.release_focus()      # or Space (handbrake) would still press a hidden button
	get_tree().paused = false
	view_changed.emit(screen)


## Shows one screen: text on the left, then whatever belongs to it, sliding in softly.
func _open(view: View, head: String, sub: String, entries: Array) -> void:
	screen = view
	get_tree().paused = not (world_runs and view in [View.PAUSE, View.SETTINGS, View.RESULTS])
	_root.visible = true
	_dim.visible = view == View.PAUSE or view == View.CHAMPIONSHIP or (view == View.SETTINGS and _return_to == View.PAUSE)
	_logo.visible = view == View.MAIN
	_title.visible = head != ""
	_title.text = head
	_sub.visible = sub != ""
	_sub.text = sub
	_sub.position.y = 148.0 if view == View.MAIN else 114.0
	_list.position.y = 218.0 if view == View.MAIN else 178.0
	if view == View.RESULTS:
		_list.position.y = _table.position.y + _table.size.y + 18.0
	_table.visible = view == View.RESULTS or (view == View.CHAMPIONSHIP and Championship.running)
	_table.position = Vector2(430.0, 160.0) if view == View.CHAMPIONSHIP else Vector2(MARGIN, 160.0)
	_season.visible = view == View.CHAMPIONSHIP and not Championship.running
	_round_cards.visible = view == View.CHAMPIONSHIP
	_medals.visible = view == View.CONDITIONS and _is_trial()
	_panel.visible = view == View.SETTINGS
	_race_cards.visible = view == View.CONDITIONS
	_time_cards.visible = view == View.WEATHER
	_weather_cards.visible = view == View.WEATHER
	_lap_cards.visible = view == View.CONDITIONS and not _is_trial()
	_rival_cards.visible = _lap_cards.visible and not _is_online()     # no computer opponents online
	_field_cards.visible = _rival_cards.visible
	_online_box.visible = view == View.ONLINE or view == View.LOBBY
	_fields.visible = view == View.ONLINE
	_people.visible = view == View.LOBBY
	_track_cards.visible = view == View.CONDITIONS
	_p2_row.visible = view == View.CONDITIONS and GameSettings.players == 2
	_paint_cards.visible = view == View.GARAGE
	_car_strip.visible = view == View.GARAGE
	_facts.visible = view == View.GARAGE
	_foot.visible = view in [View.CONDITIONS, View.GARAGE, View.WEATHER, View.CHAMPIONSHIP]
	_head.visible = _foot.visible
	_shade.visible = not _foot.visible
	_list.clear()
	_list.row_height = 50.0 if entries.size() < 7 else 41.0         # the main menu is long
	_list.font_size = 30 if entries.size() < 7 else 27
	for e in entries:
		_list.add(e[0], e[1])
	if not entries.is_empty():
		_list.focus_first()
	_refresh_hint()
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_root.modulate.a = 0.0
	_tween.tween_property(_root, "modulate:a", 1.0, 0.25)
	_list.position.x = MARGIN - 50.0
	_tween.tween_property(_list, "position:x", MARGIN - 26.0, 0.35)    # the text lines up with the title
	view_changed.emit(view)


## Out of the car selection, to the screen it was opened from.
func _leave_garage() -> void:
	if _home == View.CONDITIONS:
		show_conditions(0)
	elif _home == View.CHAMPIONSHIP:
		show_championship()
	else:
		show_main()


func _choose_laps(i: int) -> void:
	GameSettings.race_length = i
	GameSettings.save_all()
	_mark_laps()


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
	_mark_laps()


func _choose_track(i: int) -> void:
	if i == GameSettings.track:
		return
	GameSettings.track = i
	GameSettings.save_all()
	track_chosen.emit()


func _choose_field(i: int) -> void:
	GameSettings.opponents = i
	GameSettings.save_all()
	_mark_laps()


func _mark_laps() -> void:
	for n in _track_cards.get_child_count():
		(_track_cards.get_child(n) as MenuCard).marked = n == GameSettings.track
	for n in _field_cards.get_child_count():
		var c := _field_cards.get_child(n) as MenuCard
		c.marked = n == GameSettings.opponents
		c.modulate.a = 1.0 if GameSettings.rival_count() > 0 else 0.4
	for n in _rival_buttons.size():
		var count := GameSettings.RIVAL_NAMES.size()
		_rival_buttons[n].marked = n == GameSettings.rivals or n - count == GameSettings.level
		# Practice has no opponents
		_rival_buttons[n].modulate.a = 1.0 if GameSettings.race_length > 0 else 0.4
	for n in _lap_cards.get_child_count():
		(_lap_cards.get_child(n) as MenuCard).marked = n == GameSettings.race_length
	for c: Control in _race_cards.get_children():
		c.focus_neighbor_top = c.get_path_to(_track_cards.get_child(GameSettings.track) if _is_trial() else _lap_cards.get_child(GameSettings.race_length))
	for c: Control in _track_cards.get_children():
		c.focus_neighbor_bottom = c.get_path_to(_race_cards.get_child(2)) if _is_trial() else NodePath("")
	for c: Control in _lap_cards.get_children() + _field_cards.get_children():
		c.focus_neighbor_bottom = c.get_path_to(_race_cards.get_child(2))


func _choose_paint(i: int) -> void:
	GameSettings.car = _car_shown
	GameSettings.paints[_car_shown] = i
	GameSettings.save_all()
	paint_previewed.emit(i)
	_leave_garage()


func _focus_paint() -> void:
	(_paint_cards.get_child(GameSettings.paints[_car_shown]) as Control).grab_focus()


func _focus_car() -> void:
	(_car_cards.get_child(_car_shown) as Control).grab_focus()


func _choose_car(i: int) -> void:
	GameSettings.car = i
	GameSettings.save_all()
	_mark_car(i)
	car_previewed.emit(i)
	_leave_garage()


## Waits a moment, so running along the names does not build every car on the way.
func _preview_car(i: int) -> void:
	await get_tree().create_timer(0.18).timeout
	if screen == View.GARAGE and i != _car_shown and (_car_cards.get_child(i) as Control).has_focus():
		_mark_car(i)
		car_previewed.emit(i)


## Shows which car the colours below belong to, and where up and down lead.
func _mark_car(i: int) -> void:
	_car_shown = i
	var spec := load(GameSettings.CARS[i]) as CarSpec
	var colours := GameSettings.colours(spec)
	for n in _paint_cards.get_child_count():
		var c := _paint_cards.get_child(n) as MenuCard
		var livery := n == GameSettings.LIVERY and spec.own_paints.is_empty()
		c.visible = n < colours.size() and (not livery or spec.has_livery)
		if c.visible:
			c.caption = colours[n][0]
			c.swatch = colours[n][1]
			var path := car_picture(i, n)
			c.picture = load(path) if GameSettings.design(spec, n) != "" and ResourceLoader.exists(path) else null
	for n in _car_cards.get_child_count():
		var c := _car_cards.get_child(n) as MenuCard
		c.marked = n == i
		c.picture = _picture_of(n)
		c.focus_neighbor_top = c.get_path_to(_paint_cards.get_child(GameSettings.paints[i]))
	for p in _paint_cards.get_children():
		(p as Control).focus_neighbor_bottom = p.get_path_to(_car_cards.get_child(i))
	_facts.show_car(spec)


## Esc goes from the options to the page names first, then out.
func _back_in_settings() -> void:
	var f := get_viewport().gui_get_focus_owner()
	if f and f.get_parent() != _list and _list.marked >= 0:
		(_list.get_child(_list.marked) as Control).grab_focus()
	else:
		_close_settings()


func _close_settings() -> void:
	_capturing = ""
	if _return_to == View.PAUSE:
		show_pause()
	else:
		show_main()


# ------------------------------------------------------------------ building

func _build_background() -> void:
	_dim = ColorRect.new()
	_dim.color = UiStyle.slab(0.45)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_dim)
	_shade = _gradient(Vector2(0, 0), Vector2(1, 0), 0.93)
	_shade.anchor_right = 0.62
	_shade.anchor_bottom = 1.0
	_foot = _gradient(Vector2(0, 1), Vector2(0, 0), 0.9)
	_head = _gradient(Vector2(0, 0), Vector2(0, 1), 0.6)
	_head.anchor_right = 1.0
	_head.anchor_bottom = 0.35
	_foot.anchor_top = 0.45
	_foot.anchor_right = 1.0
	_foot.anchor_bottom = 1.0


func _gradient(from: Vector2, to: Vector2, strength: float) -> TextureRect:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.colors = PackedColorArray([UiStyle.slab(strength), UiStyle.slab(strength * 0.72), UiStyle.slab(0.0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_from = from
	t.fill_to = to
	t.width = 256
	t.height = 256
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(r)
	return r


func _build_text() -> void:
	_logo = _logo_rect(392.0)
	_logo.position = Vector2(MARGIN, 80.0)
	_root.add_child(_logo)
	_title = Label.new()
	_title.add_theme_font_override("font", UiStyle.font(800, true))
	_title.add_theme_font_size_override("font_size", 48)
	_title.position = Vector2(MARGIN, 46.0)
	_root.add_child(_title)
	_sub = Label.new()
	_sub.add_theme_font_override("font", UiStyle.font(500))
	_sub.add_theme_font_size_override("font_size", 18)
	_sub.add_theme_color_override("font_color", UiStyle.dim(0.75))
	_sub.position = Vector2(MARGIN, 148.0)
	_root.add_child(_sub)
	_list = MenuList.new()
	_root.add_child(_list)
	_hint = Label.new()
	_hint.add_theme_font_size_override("font_size", 14)
	_hint.add_theme_color_override("font_color", UiStyle.dim(0.55))
	_hint.anchor_top = 1.0
	_hint.anchor_bottom = 1.0
	_hint.offset_left = MARGIN
	_hint.offset_top = -48.0
	_root.add_child(_hint)


func _logo_rect(width: float) -> TextureRect:
	var r := TextureRect.new()
	r.texture = load("res://logo/redline_light.png")
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	r.size = Vector2(width, width * r.texture.get_height() / r.texture.get_width())
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _build_cover() -> void:
	_cover = ColorRect.new()
	_cover.color = UiStyle.BLACK
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover.visible = false
	add_child(_cover)
	var logo := _logo_rect(370.0)
	logo.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	_cover.add_child(logo)
	_cover_text = Label.new()
	_cover_text.add_theme_font_override("font", UiStyle.font(500, true))
	_cover_text.add_theme_font_size_override("font_size", 17)
	_cover_text.add_theme_color_override("font_color", UiStyle.dim(0.6))
	_cover_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cover_text.set_anchors_and_offsets_preset(Control.PRESET_HCENTER_WIDE)
	_cover_text.offset_top = 90.0
	_cover_text.offset_bottom = 120.0
	_cover.add_child(_cover_text)


func _refresh_hint() -> void:
	match screen:
		View.CONDITIONS:
			_hint.text = "Left / right  choose      Up / down  %s      Enter  select      Esc  back" % ("circuit" if _is_trial() else "circuit, rivals and laps")
		View.CHAMPIONSHIP:
			_hint.text = "Up / down  choose      Enter  select      Esc  back"
		View.WEATHER:
			_hint.text = "Left / right  choose      Up / down  time or weather      Enter  take it      Esc  back"
		View.GARAGE:
			_hint.text = "Left / right  choose      Up / down  paint or car      Enter  take it      Esc  back"
		View.SETTINGS:
			_hint.text = "Left / right  change      Esc  back"
		View.PAUSE:
			_hint.text = "%s  camera      %s  back to track      %s  flip car" % [
				GameSettings.key_label("change_camera"), GameSettings.key_label("reset_track"), GameSettings.key_label("reset_car")]
		_:
			_hint.text = "Up / down  choose      Enter  select"


func _build_cards() -> void:
	_race_cards = _card_row(172.0)
	for entry: Array in [["", show_garage.bind(View.CONDITIONS)], ["", show_weather], ["START", start_game]]:
		var c := MenuCard.new(entry[0], Vector2(150, 172))
		c.pressed.connect(entry[1])
		_race_cards.add_child(c)
	(_race_cards.get_child(2) as MenuCard).go = true
	_time_cards = _card_row(150.0)
	_time_cards.offset_top -= 174.0
	_time_cards.offset_bottom -= 174.0
	for i in GameSettings.TIME_NAMES.size():
		var c := MenuCard.new(GameSettings.TIME_NAMES[i], Vector2(150, 150))
		c.focus_entered.connect(_on_weather_focus.bind(i, -1))
		c.pressed.connect(func() -> void:
			_set_weather(i, -1)
			(_weather_cards.get_child(_weather) as Control).grab_focus())
		_time_cards.add_child(c)
	_weather_cards = _card_row(150.0)
	for i in GameSettings.WEATHER_NAMES.size():
		var c := MenuCard.new(GameSettings.WEATHER_NAMES[i], Vector2(150, 150))
		c.focus_entered.connect(_on_weather_focus.bind(-1, i))
		c.pressed.connect(func() -> void:
			_weather = i
			_keep_weather())
		_weather_cards.add_child(c)
	_lap_cards = _card_row(44.0)
	_lap_cards.offset_top -= 184.0
	_lap_cards.offset_bottom -= 184.0
	for i in GameSettings.LAP_NAMES.size():
		var c := MenuCard.new(GameSettings.LAP_NAMES[i], Vector2(120, 44))
		c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		c.focus_entered.connect(_on_lap_focus.bind(i))
		c.pressed.connect(func() -> void:
			_choose_laps(i)
			(_race_cards.get_child(2) as Control).grab_focus())
		_lap_cards.add_child(c)
	_rival_cards = _card_row(44.0)
	_rival_cards.offset_top -= 236.0
	_rival_cards.offset_bottom -= 236.0
	for i in GameSettings.RIVAL_NAMES.size() + GameSettings.LEVEL_NAMES.size():
		var count := GameSettings.RIVAL_NAMES.size()
		if i == count:
			var space := Control.new()
			space.custom_minimum_size.x = 24.0
			_rival_cards.add_child(space)
		var c := MenuCard.new(GameSettings.RIVAL_NAMES[i] if i < count else GameSettings.LEVEL_NAMES[i - count], Vector2(120 if i < count else 100, 44))
		c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		c.pressed.connect(_choose_rivals.bind(i))
		_rival_buttons.append(c)
		_rival_cards.add_child(c)
	_field_cards = _card_row(44.0)
	_field_cards.offset_top -= 184.0             # to the right of the laps
	_field_cards.offset_bottom -= 184.0
	_field_cards.offset_left += GameSettings.LAP_NAMES.size() * 132.0 + 24.0
	for i in GameSettings.FIELD_NAMES.size():
		var c := MenuCard.new(GameSettings.FIELD_NAMES[i], Vector2(100, 44))
		c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		c.pressed.connect(_choose_field.bind(i))
		_field_cards.add_child(c)
	_track_cards = _card_row(44.0)
	_track_cards.offset_top -= 288.0             # above the opponents: the circuit is the first thing to choose
	_track_cards.offset_bottom -= 288.0
	for i in GameSettings.TRACKS.size():
		var c := MenuCard.new((load(GameSettings.TRACKS[i]) as TrackSpec).label, Vector2(120, 44))
		c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		c.pressed.connect(_choose_track.bind(i))
		_track_cards.add_child(c)
	_medals = MedalPanel.new()
	var above := _card_row(MedalPanel.H)           # where the opponents and laps are in a race
	above.offset_top -= 186.0
	above.offset_bottom -= 186.0
	above.mouse_filter = Control.MOUSE_FILTER_IGNORE
	above.add_child(_medals)
	_round_cards = _card_row(116.0)
	for r: Array in Championship.ROUNDS:
		var c := MenuCard.new("", Vector2(150, 116))
		c.focus_mode = Control.FOCUS_NONE          # only to look at
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var path := (load(GameSettings.TRACKS[r[0]]) as TrackSpec).cards % r[1]
		c.picture = load(path) if ResourceLoader.exists(path) else null
		_round_cards.add_child(c)
	_season = VBoxContainer.new()
	_season.add_theme_constant_override("separation", 6)
	_season.position = Vector2(430.0, 184.0)
	_season.custom_minimum_size.x = 540.0
	_root.add_child(_season)
	for o: Array in [["Difficulty", GameSettings.LEVEL_NAMES, Championship.level, func(i: int) -> void: Championship.level = i],
			["Opponents drive", GameSettings.FIELD_NAMES, Championship.opponents, func(i: int) -> void: Championship.opponents = i],
			["Race length", GameSettings.LAP_NAMES.slice(1), Championship.length - 1, func(i: int) -> void: Championship.length = i + 1]]:
		var row := OptionRow.new(o[0], o[1], o[2])
		row.slab = true
		row.changed.connect(o[3])
		row.changed.connect(func(_i: int) -> void: Championship.save())
		_season.add_child(row)
	_p2_row = OptionRow.new("Player two drives", GameSettings.CARS.map(func(p: String) -> String: return (load(p) as CarSpec).label),
			GameSettings.car2)
	_p2_row.slab = true
	_p2_row.anchor_top = 1.0
	_p2_row.anchor_bottom = 1.0
	_p2_row.offset_left = MARGIN
	_p2_row.offset_right = MARGIN + 560.0
	_p2_row.offset_top = -72.0 - 340.0 - 40.0       # above the circuits
	_p2_row.offset_bottom = -72.0 - 340.0
	_p2_row.changed.connect(func(i: int) -> void:
		GameSettings.car2 = i
		GameSettings.save_all())
	_root.add_child(_p2_row)
	_p2_row.focus_neighbor_bottom = _p2_row.get_path_to(_track_cards.get_child(0))
	_table = ResultTable.new()
	_table.position = Vector2(MARGIN, 160.0)
	_table.visible = false
	_root.add_child(_table)
	_paint_cards = _card_row(74.0)
	_paint_cards.offset_top -= 138.0            # above the cars
	_paint_cards.offset_bottom -= 138.0
	for i in MOST_PAINTS:
		var c := MenuCard.new("", Vector2(100, 74))
		c.focus_entered.connect(paint_previewed.emit.bind(i))
		c.pressed.connect(_choose_paint.bind(i))
		_paint_cards.add_child(c)
	var place := _card_row(126.0)
	_car_strip = ScrollContainer.new()
	_car_strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_car_strip.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_car_strip.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_car_strip.follow_focus = true
	place.add_child(_car_strip)
	_car_cards = HBoxContainer.new()
	_car_cards.add_theme_constant_override("separation", 12)
	_car_strip.add_child(_car_cards)
	for i in GameSettings.CARS.size():
		var c := MenuCard.new((load(GameSettings.CARS[i]) as CarSpec).label, Vector2(162, 126))
		c.picture = _picture_of(i)
		c.focus_entered.connect(_preview_car.bind(i))
		c.pressed.connect(_choose_car.bind(i))
		_car_cards.add_child(c)
	_facts = CarFacts.new()
	_facts.position = Vector2(MARGIN, 138.0)
	_root.add_child(_facts)


## A car in the colour you chose for it.
func _picture_of(i: int) -> Texture2D:
	for path: String in [car_picture(i, GameSettings.paints[i]), car_picture(i)]:
		if ResourceLoader.exists(path):
			return load(path)
	return null


## The picture on a car's card, made by tools/make_pictures.gd.
static func car_picture(i: int, paint := -1) -> String:
	var name := GameSettings.CARS[i].get_file().get_basename()
	return "res://ui/cars/%s%s.webp" % [name, "" if paint < 0 else "_%d" % paint]


func _card_row(height: float) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.anchor_top = 1.0
	row.anchor_bottom = 1.0
	row.anchor_right = 1.0
	row.offset_left = MARGIN
	row.offset_right = -MARGIN
	row.offset_top = -72.0 - height
	row.offset_bottom = -72.0
	_root.add_child(row)
	return row


func _build_settings() -> void:
	_panel = PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = UiStyle.slab(0.9)
	s.set_content_margin_all(22.0)
	_panel.add_theme_stylebox_override("panel", s)
	_panel.anchor_right = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = PANEL_X
	_panel.offset_right = -MARGIN
	_panel.offset_top = 62.0
	_panel.offset_bottom = -62.0
	_root.add_child(_panel)
	for i in 4:
		var page := VBoxContainer.new()
		page.add_theme_constant_override("separation", 6)
		_panel.add_child(page)
		_pages.append(page)
	_build_driving(_pages[0])
	_build_controls(_pages[1])
	_build_audio(_pages[2])
	_build_video(_pages[3])


func _build_driving(page: Control) -> void:
	_add_toggle(page, "Traction control (TC)", "tc")
	_add_toggle(page, "Anti-lock brakes (ABS)", "abs")
	_add_toggle(page, "Stability control (ESP)", "esp")
	_toggles["manual"] = _add_choice(page, "Gearbox", ["Automatic", "Manual"], 0, _on_toggle.bind("manual"))
	_toggles["mph"] = _add_choice(page, "Speed", ["km/h", "mph"], 0, _on_toggle.bind("mph"))
	_add_toggle(page, "Ghost of your best lap", "ghost")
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


# ------------------------------------------------------------------ settings logic

func _value_of(key: String) -> bool:
	match key:
		"tc": return car.tc_on if car else GameSettings.tc
		"abs": return car.abs_on if car else GameSettings.abs_aid
		"esp": return car.esp_on if car else GameSettings.esp
		"manual": return car.manual if car else GameSettings.manual
		"mph": return GameSettings.use_mph
		"ghost": return GameSettings.ghost
		"fullscreen": return GameSettings.fullscreen
		"vsync": return GameSettings.vsync
	return false


func _sync_toggles() -> void:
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
	for action in _key_rows:
		(_key_rows[action] as OptionRow).show_value("press a key..." if action == _capturing else GameSettings.key_label(action))


func _show_page(i: int, enter: bool) -> void:
	for n in _pages.size():
		_pages[n].visible = n == i
	_list.marked = i
	_capturing = ""
	_refresh_keys()
	if enter:
		var first: Control = _key_rows[GameSettings.ACTIONS[0][0]] if i == 1 else _pages[i].get_child(0) as Control
		if first:
			first.grab_focus()


# ------------------------------------------------------------------ small builders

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
