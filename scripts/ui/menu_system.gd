class_name MenuSystem
extends CanvasLayer
## The menus: which screen is open, how to get from one to the next, and what they share (background, title, list).
## The larger screens are race_setup.gd, weather_picker.gd, garage_panel.gd, season_panel.gd, online_panel.gd and settings_panel.gd.
## game.gd creates it, calls show_main() (or start_game()) and listens to the signals.
## It pauses the game tree while a menu is open. Esc = pause / back.
## Sizes are for the 1152x648 base window; the project's canvas_items stretch scales them.

signal view_changed(view: View)
signal start_requested
signal resume_requested
signal restart_requested
signal main_menu_requested
signal quit_requested                      ## game.gd quits once background work is done
signal grid_accepted                       ## the qualifying screen's START RACE (or Esc)
signal replay_requested                    ## the results screen's REPLAY
signal track_chosen                       ## GameSettings.track changed: the world has to be built again
signal school_called                      ## the driving school
signal round_called                       ## the next race of the championship
signal option_changed(key: String, value)   ## "tc" "abs" "esp" "manual" "mph" "look" "quality" "resolution" "blur" (the rest is applied here)
signal look_previewed(index: int)           ## shown behind the menu, not chosen yet
signal paint_previewed(index: int)
signal car_previewed(index: int)            ## index into GameSettings.CARS
signal showroom_idle(on: bool)              ## the car selection was left alone: only the car, in close-ups

enum View { NONE, MAIN, CONDITIONS, GARAGE, PAUSE, SETTINGS, RESULTS, PHOTO, ONLINE, LOBBY, WEATHER, CHAMPIONSHIP, GRID, CAREER, LEADERBOARD, SCHOOL }

@export var car: Car:
	set(value):
		car = value
		_settings.car = value
var board: Leaderboard:
	set(value):
		board = value
		_leaders.board = value
var net: Net                  ## the online connection (game.gd sets it)
var circuit: Circuit          ## the loaded circuit, drawn on the race screen (game.gd sets it)
var world_runs := false       ## an online race: the menus do not stop it
var rivals: Rivals            ## the opponents, for the results
var limits: TrackLimits       ## penalties, for the results
var replay: Replay            ## offered on the results screen when it has something
@export var subtitle := ""

const MARGIN := MenuCard.MARGIN
const IDLE_SECONDS := 9.0          ## untouched this long, the car selection hands the screen to the car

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
var _hint: KeyHints
var _brand: Control              # the logo, top left
var _big_brand := false
var _status: Control             # the next race and the car, top right of the main menu
var _list: MenuList
var _tabs := TabRow.new()        # the pages of the settings
var _table: ResultTable
# The screens that are more than a list, each in a file of its own
var _settings := SettingsPanel.new()
var _setup := RaceSetup.new()
var _weather := WeatherPicker.new()
var _garage := GaragePanel.new()
var _career := CareerPanel.new()
var _leaders := LeaderboardPanel.new()
var _season := SeasonPanel.new()
var _news: Label                 # the championships a race has opened, beside its results
var _online := OnlinePanel.new()
var _track_loaded := GameSettings.track      # the circuit this menu was built with
var _home := View.MAIN           # where the car selection goes back to
var _tween: Tween
var _cover_tween: Tween
var _blur: ShaderMaterial
var _idle_time := 0.0
var _idle := false
var _idle_tag: Control           # the name of the car, while the menu is away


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
	_build_screens()
	_build_idle_tag()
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
		["RACE", show_conditions, "Up to 9 opponents, 1 to 10 laps"],
		["CAREER", show_career, "Short championships, one for every class of car"],
		["TIME TRIAL", _time_trial, "Alone against the clock, for a medal"],
		["DRIVING SCHOOL", _call_school, "New here? A first lap, step by step"],
		["SPLIT SCREEN", _split_screen, "Two players on one screen"],
		["ONLINE", show_online, "Race friends at home or over the internet"],
		["LEADERBOARD", show_leaderboard, "The best laps of every circuit"],
		["GARAGE", show_garage, "Choose your car and its paint"],
		["SETTINGS", show_settings, "Driving aids, controls, sound and picture"],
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


func _call_school() -> void:
	GameSettings.mode = GameSettings.Mode.SCHOOL
	GameSettings.lend(GameSettings.SCHOOL)
	school_called.emit()


## The very first start: who has never driven gets the help switched on and the school.
func show_welcome() -> void:
	_open(View.SCHOOL, "NEW TO RACING GAMES?", "YOU CAN CHANGE ALL OF THIS LATER IN THE SETTINGS", [
		["YES, SHOW ME HOW", _welcome.bind(true), "Aids on, a line on the road, easy opponents, and a first lap step by step"],
		["NO, I CAN DRIVE", _welcome.bind(false), "Straight to the main menu"],
	])


func _welcome(new_here: bool) -> void:
	GameSettings.first_start = false
	if new_here:
		GameSettings.tc = true
		GameSettings.abs_aid = true
		GameSettings.esp = true
		GameSettings.racing_line = 2
		GameSettings.level = 0
		car.tc_on = true
		car.abs_on = true
		car.esp_on = true
	GameSettings.save_all()
	if new_here:
		_call_school()
	else:
		show_main()


## The first lap is done.
func show_school_end(lap_time: float) -> void:
	_open(View.SCHOOL, "YOU CAN DRIVE", "YOUR FIRST LAP      %s" % Circuit.format_time(lap_time), [
		["A FIRST RACE", _first_race, "Three opponents who take it easy"],
		["DRIVE ON", _resume, "Stay here and practise"],
		["MAIN MENU", _to_main],
	])


## The race screen, filled in for a beginner.
func _first_race() -> void:
	_end_mode()
	GameSettings.level = 0
	GameSettings.rivals = 1
	GameSettings.race_length = 2
	GameSettings.save_all()
	GameSettings.reopen = "conditions"
	main_menu_requested.emit()


func show_leaderboard() -> void:
	_open(View.LEADERBOARD, "LEADERBOARD", "", [])
	_leaders.open()


## Every championship.
func show_career() -> void:
	_end_mode()
	_open(View.CAREER, "CAREER", "%d OF %d TITLES" % [Championship.titles(), Championship.SEASONS.size()], [])
	_career.open()


func _choose_season(n: int) -> void:
	Championship.select(n)
	Championship.save()
	show_championship()


## Before the season its options, during it the table, at the end who has won.
func show_championship() -> void:
	_end_mode()                # a season only lends its settings while one of its races runs
	_home = View.CHAMPIONSHIP
	var entries := []
	var name: String = Championship.season().name
	var head := name + " CHAMPIONSHIP"
	var car_name := (load(GameSettings.CARS[Championship.car]) as CarSpec).label.to_upper()
	var sub := "%d RACES AGAINST THE SAME NINE DRIVERS      %s" % [Championship.rounds().size(), car_name]
	if not Championship.running:
		entries = [["START", _start_season], ["CHOOSE CAR", show_garage.bind(View.CHAMPIONSHIP)], ["CAREER", show_career]]
	elif Championship.is_over():
		var place := Championship.standing()
		head = "%s CHAMPION" % name if place == 1 else "%s IN THE CHAMPIONSHIP" % nth(place)
		sub = "FINAL TABLE"
		entries = [["CAREER", _leave_season], ["RACE IT AGAIN", _end_season]]
	else:
		var r: Array = Championship.rounds()[Championship.round]
		sub = "RACE %d OF %d      %s      %s      %s" % [Championship.round + 1, Championship.rounds().size(),
				(load(GameSettings.TRACKS[r[0]]) as TrackSpec).label.to_upper(), GameSettings.LOOK_NAMES[r[1]].to_upper(), car_name]
		entries = [["RACE", _call_round], ["CHOOSE CAR", show_garage.bind(View.CHAMPIONSHIP)], ["GIVE UP", _ask_give_up], ["CAREER", show_career]]
	_table.show_points(Championship.table())
	_open(View.CHAMPIONSHIP, head, sub, entries)
	_season.refresh()


func _start_season() -> void:
	Championship.start()
	_call_round()


func _ask_give_up() -> void:
	_open(View.CHAMPIONSHIP, "GIVE UP?", "YOUR POINTS ARE LOST", [["KEEP RACING", show_championship], ["GIVE UP", _end_season]])


func _end_season() -> void:
	Championship.give_up()
	show_championship()


func _leave_season() -> void:
	Championship.give_up()
	show_career()


func _call_round() -> void:
	GameSettings.mode = GameSettings.Mode.CHAMPIONSHIP
	round_called.emit()


static func nth(place: int) -> String:
	return ["1ST", "2ND", "3RD"][place - 1] if place < 4 else "%dTH" % place


## Host or join. `why` tells what went wrong the last time.
func show_online(why := "") -> void:
	_online.say(why)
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
		_online.say(wrong)
	else:
		show_lobby()


func _join() -> void:
	GameSettings.save_all()
	var wrong := net.join(GameSettings.last_address)
	_online.say(wrong if wrong != "" else "Connecting ...")


## Where others can join a race this computer hosts: here at home, and over the internet when the router opened
## the port (net.gd asks it, which takes a few seconds; router_answered brings the answer).
func _join_text() -> String:
	var home := "At home:  %s" % "   or   ".join(Net.addresses())
	match net.router_said:
		"":
			return home + "      Internet:  asking the router ..."
		"open":
			return home + "      Internet:  %s" % (net.public_address if net.public_address != "" else "the port is open, see your public address")
		_:
			return home + "      Internet: %s; open UDP port %d by hand, or use a virtual LAN (see README)" % [net.router_said, Net.PORT]


func refresh_join_text() -> void:
	if screen == View.LOBBY and net.hosting():
		_online.say(_join_text())


## Everybody who is connected. The host goes on to the race screen from here.
func show_lobby() -> void:
	GameSettings.save_all()
	var entries := [["GARAGE", show_garage], ["LEAVE", net.leave]]
	if net.hosting():
		entries.push_front(["SET UP RACE", show_conditions])
	_online.say(_join_text() if net.hosting() else "The host chooses the race and starts it")
	_open(View.LOBBY, "LOBBY", "", entries)
	net.tell_me()
	refresh_people()


func refresh_people() -> void:
	if screen == View.ONLINE and net.people.size() > 0 and not net.hosting():
		show_lobby()
		return
	_online.list_people(net)


## Online the others may still be driving when you have finished.
func refresh_results() -> void:
	if screen == View.RESULTS and rivals and rivals.active():
		_table.show_order(rivals)
		_list.position.y = _table.position.y + _table.size.y + 18.0


## Two players on one screen: the same race screen, with a choice of car for player two.
func _split_screen() -> void:
	GameSettings.players = 2
	GameSettings.setup_inputs()
	show_conditions()


func show_conditions(focus := RaceSetup.Focus.START) -> void:
	_open(View.CONDITIONS, "ONLINE RACE" if _is_online() else "SPLIT SCREEN" if GameSettings.players == 2 else "TIME TRIAL" if _is_trial() else "RACE", subtitle, [])
	_home = View.CONDITIONS
	_setup.open(focus, _is_online(), circuit)


func _is_trial() -> bool:
	return GameSettings.mode == GameSettings.Mode.TRIAL


## Every time of day in every weather. The track behind the cards shows it at once.
func show_weather() -> void:
	_open(View.WEATHER, "", "TIME AND WEATHER   ·   %s" % (load(GameSettings.TRACKS[GameSettings.track]) as TrackSpec).label.to_upper(), [])
	_weather.open()


func _keep_weather(look: int) -> void:
	GameSettings.look = look
	GameSettings.save_all()
	option_changed.emit("look", look)
	show_conditions(RaceSetup.Focus.WEATHER)


## `from`: the screen it goes back to. `player` 1: player two chooses their car in split screen.
func show_garage(from := View.MAIN, player := 0) -> void:
	_home = from
	_open(View.GARAGE, "", "", [])
	_garage.open(player, from == View.CHAMPIONSHIP)
	_refresh_hint()


## The race is over. `lap_times` in order, `total` from the start lights to the flag.
## `again`: shown once more after a replay; a championship race is not scored twice.
func show_results(lap_times: Array[float], total: float, again := false) -> void:
	var head := "FINISHED"
	if rivals and rivals.active() and rivals.players.size() > 1:
		_table.show_order(rivals, limits)
		var ahead := 0 if rivals.place(0) < rivals.place(1) else 1
		head = "PLAYER %d WINS" % (ahead + 1) if rivals.place(ahead) == 1 else "PLAYER %d AHEAD" % (ahead + 1)
	elif rivals and rivals.active():
		_table.show_order(rivals, limits)
		head = "YOU WIN" if rivals.place() == 1 else "YOU FINISHED %s" % nth(rivals.place())
	else:
		_table.show_times(lap_times, total, limits.penalty_of(car) if limits else 0.0)
	_open(View.RESULTS, head, "%s      %s      %s" % [subtitle, car.spec.label.to_upper(), GameSettings.LOOK_NAMES[GameSettings.look].to_upper()],
			[["LOBBY", _to_main]] if world_runs else
			_with_replay([["CONTINUE", _to_main]] if GameSettings.mode == GameSettings.Mode.CHAMPIONSHIP else [["RACE AGAIN", _restart], ["MAIN MENU", _to_main]]))
	if GameSettings.mode == GameSettings.Mode.CHAMPIONSHIP and not again:
		var names: Array[String] = []
		for who in rivals.order:
			names.append(who.name)
		Championship.score(names)
	if GameSettings.mode == GameSettings.Mode.CHAMPIONSHIP:
		_show_news()


## The championships that are open now.
func _show_news() -> void:
	_news.visible = not Championship.opened.is_empty()
	_news.text = "NOW OPEN      " + "   ".join(Championship.opened.map(func(n: int) -> String: return Championship.SEASONS[n].name))
	_news.position = Vector2(_table.position.x + _table.size.x + 50.0, 140.0)


## After qualifying: the grid in order with everybody's lap, yours marked. `rows` as ResultTable.show_rows().
func show_grid(rows: Array, head: String) -> void:
	_table.show_rows(rows)
	_open(View.GRID, head, "QUALIFYING      %s      %s" % [car.spec.label.to_upper(), GameSettings.LOOK_NAMES[GameSettings.look].to_upper()],
			[["START RACE", _accept_grid]])


func _accept_grid() -> void:
	_close()
	show_cover("Getting the cars ready")
	grid_accepted.emit()


func _with_replay(buttons: Array) -> Array:
	return [["REPLAY", replay_requested.emit]] + buttons if replay and replay.has_any() else buttons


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
	_open(View.SETTINGS, "SETTINGS", "", [])
	_settings.sync()
	_tabs.mark(0)
	_tabs.focus_page(0)
	_show_page(0, false)


func _show_page(i: int, enter: bool) -> void:
	_list.marked = i
	_settings.show_page(i, enter)


## Closes any menu and unpauses. From the screens a race is set up on, it also asks for its start; not with
## `may_start` false, on the way back to the main menu.
func start_game(may_start := true) -> void:
	var first := may_start and screen != View.NONE and screen != View.PAUSE and screen != View.RESULTS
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
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton \
			or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.5):
		_idle_time = 0.0
		if _idle and event.is_pressed():
			_wake()
			get_viewport().set_input_as_handled()       # the first key only brings the menu back
			return
	if _settings.is_capturing():
		if _settings.capture(event):
			get_viewport().set_input_as_handled()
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
				show_conditions(RaceSetup.Focus.WEATHER)
			View.CAREER, View.LEADERBOARD:
				show_main()
			View.SCHOOL:
				if GameSettings.first_start:
					_welcome(false)
				else:
					_to_main()
			View.CHAMPIONSHIP:
				if Championship.running and Championship.is_over():
					_leave_season()
				else:
					show_career()
			View.RESULTS:
				_to_main()
			View.GRID:
				_accept_grid()
			View.ONLINE:
				_leave_online()
			View.GARAGE:
				car_previewed.emit(GameSettings.car)       # with its own colour
				_leave_garage()
			_:
				return
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if screen != View.GARAGE:
		_idle_time = 0.0
		return
	_idle_time += delta
	if not _idle and _idle_time > IDLE_SECONDS:
		_idle = true
		var t := create_tween().set_parallel()
		t.tween_property(_root, "modulate:a", 0.0, 1.2)
		_idle_tag.visible = true
		_idle_tag.modulate.a = 0.0
		t.tween_property(_idle_tag, "modulate:a", 1.0, 1.2)
		_idle_tag.queue_redraw()
		showroom_idle.emit(true)


## Back from the close-ups: the menu returns as it was.
func _wake() -> void:
	if not _idle:
		return
	_idle = false
	_idle_time = 0.0
	_root.modulate.a = 1.0
	_idle_tag.visible = false
	showroom_idle.emit(false)


func _draw_idle_tag() -> void:
	var h := _idle_tag.size.y
	var name := car.spec.label.to_upper() if car else ""
	UiStyle.text(_idle_tag, UiStyle.label_font(), Vector2(MARGIN, h - 92.0), "CAR SELECTION", 8, UiStyle.dim(0.65))
	UiStyle.text(_idle_tag, UiStyle.font(600, false, 1), Vector2(MARGIN, h - 64.0), name, 28, UiStyle.WHITE)
	var key := UiStyle.font(500, false, 1)
	var w := _idle_tag.size.x - MARGIN
	var words := "SHOW MENU"
	var ww := UiStyle.text_width(UiStyle.label_font(), words, 8)
	UiStyle.text(_idle_tag, UiStyle.label_font(), Vector2(w - ww, h - 35.0), words, 8, UiStyle.dim(0.8))
	var kw := UiStyle.text_width(key, "ANY KEY", 8) + 9.0
	_idle_tag.draw_rect(Rect2(w - ww - kw - 6.0, h - 45.0, kw, 14.0), UiStyle.dim(0.55), false, 1.0)
	UiStyle.text(_idle_tag, key, Vector2(w - ww - kw - 1.5, h - 35.0), "ANY KEY", 8, UiStyle.WHITE)


# ------------------------------------------------------------------ actions

func _resume() -> void:
	_close()
	resume_requested.emit()


func _restart() -> void:
	restart_requested.emit()


func _to_main() -> void:
	main_menu_requested.emit()


func _quit() -> void:
	quit_requested.emit()


## The menu steps aside while the game stays paused; game.gd opens photo_mode.gd. Esc comes back here.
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
	_tick.call_deferred("ui_car" if _garage.is_car_card(c) else "ui_move")


## Later in the frame: a button that opens a screen moves the focus before its press is heard.
func _tick(sound: String) -> void:
	if not UiSounds.just_chose():        # a new screen putting its first button in focus is heard as the choice only
		UiSounds.play(sound)


func _on_any_press() -> void:
	UiSounds.play("ui_confirm")


func _close() -> void:
	_wake()
	screen = View.NONE
	_settings.stop_capture()
	_root.visible = false
	var f := get_viewport().gui_get_focus_owner()
	if f:
		f.release_focus()      # or Space (handbrake) would still press a hidden button
	get_tree().paused = false
	view_changed.emit(screen)


## Shows one screen: text on the left, then whatever belongs to it, sliding in softly.
func _open(view: View, head: String, sub: String, entries: Array) -> void:
	_wake()
	screen = view
	get_tree().paused = not (world_runs and view in [View.PAUSE, View.SETTINGS, View.RESULTS])
	_root.visible = true
	_dim.visible = view in [View.PAUSE, View.CHAMPIONSHIP, View.CAREER, View.LEADERBOARD, View.SCHOOL] or (view == View.SETTINGS and _return_to == View.PAUSE)
	# Over the race the picture is softened, so the menu reads on it; the championship only darkens
	_dim.material = _blur if view == View.PAUSE or (view == View.SETTINGS and _return_to == View.PAUSE) else null
	_logo.visible = false
	_big_brand = view == View.MAIN
	_brand.queue_redraw()
	_title.visible = head != ""
	_title.text = head
	_sub.visible = sub != ""
	_sub.text = sub
	_sub.position.y = 96.0 if head != "" else 66.0
	_sub.visible = sub != "" and view != View.MAIN
	_list.position.y = 214.0 if view == View.MAIN else 150.0     # under the big title on the main menu
	if view == View.RESULTS or view == View.GRID:
		_list.position.y = _table.position.y + _table.size.y + 18.0
	_table.visible = view == View.RESULTS or view == View.GRID or (view == View.CHAMPIONSHIP and Championship.running)
	_table.position = Vector2(400.0, 150.0) if view == View.CHAMPIONSHIP else Vector2(MARGIN, 140.0)
	_season.visible = view == View.CHAMPIONSHIP
	_career.visible = view == View.CAREER
	_leaders.visible = view == View.LEADERBOARD
	_news.visible = false
	_settings.visible = view == View.SETTINGS
	_tabs.visible = view == View.SETTINGS
	_setup.visible = view == View.CONDITIONS
	_weather.visible = view == View.WEATHER
	_garage.visible = view == View.GARAGE
	_online.visible = view == View.ONLINE or view == View.LOBBY
	_online.show_lobby(view == View.LOBBY)
	_foot.visible = view in [View.CONDITIONS, View.WEATHER, View.CHAMPIONSHIP, View.CAREER]
	_head.visible = _foot.visible
	_shade.visible = not _foot.visible and view != View.GARAGE          # the dark studio needs no shades
	_list.clear()
	_list.row_height = 30.0 if entries.size() < 7 else 27.0         # the main menu is long
	_list.font_size = 18 if entries.size() < 7 else 17
	for e in entries:
		_list.add(e[0], e[1], e[2] if e.size() > 2 else "")
	_status.visible = view == View.MAIN
	_status.queue_redraw()
	if not entries.is_empty():
		_list.focus_first()
	_refresh_hint()
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_root.modulate.a = 0.0
	_tween.tween_property(_root, "modulate:a", 1.0, 0.25)
	_list.position.x = MARGIN - 40.0
	_tween.tween_property(_list, "position:x", MARGIN - 16.0, 0.35)    # the text lines up with the title
	view_changed.emit(view)


## Out of the car selection, to the screen it was opened from.
func _leave_garage() -> void:
	var two := _garage.player == 1
	if two or _garage.career:
		car_previewed.emit(GameSettings.car)        # player one's car stands on the stage again
	if _home == View.CONDITIONS:
		show_conditions(RaceSetup.Focus.CAR_TWO if two else RaceSetup.Focus.CAR)
	elif _home == View.CHAMPIONSHIP:
		show_championship()
	else:
		show_main()


## Esc goes from the options to the page names first, then out.
func _back_in_settings() -> void:
	var f := get_viewport().gui_get_focus_owner()
	if f and f.get_parent() != _tabs:
		_tabs.focus_page(_tabs.marked)
	else:
		_close_settings()


func _close_settings() -> void:
	_settings.stop_capture()
	if _return_to == View.PAUSE:
		show_pause()
	else:
		show_main()


# ------------------------------------------------------------------ building

func _build_background() -> void:
	_dim = ColorRect.new()
	_dim.color = UiStyle.slab(0.45)
	_blur = ShaderMaterial.new()
	_blur.shader = preload("res://shaders/menu_blur.gdshader")
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_dim)
	_shade = _gradient(Vector2(0, 0), Vector2(1, 0), 0.7)
	_shade.anchor_right = 0.62
	_shade.anchor_bottom = 1.0
	_foot = _gradient(Vector2(0, 1), Vector2(0, 0), 0.72)
	_head = _gradient(Vector2(0, 0), Vector2(0, 1), 0.4)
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
	_logo.visible = false
	_root.add_child(_logo)
	_brand = Control.new()
	_brand.position = Vector2(MARGIN, 34.0)
	_brand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_brand.draw.connect(_draw_brand)
	_root.add_child(_brand)
	_title = Label.new()
	_title.add_theme_font_override("font", UiStyle.font(600, false, 1))
	_title.add_theme_font_size_override("font_size", 30)
	_title.add_theme_color_override("font_shadow_color", UiStyle.SHADOW)
	_title.add_theme_constant_override("shadow_offset_y", 1)
	_title.position = Vector2(MARGIN, 50.0)
	_root.add_child(_title)
	_sub = Label.new()
	_sub.add_theme_font_override("font", UiStyle.label_font())
	_sub.add_theme_font_size_override("font_size", 8)
	_sub.add_theme_color_override("font_color", UiStyle.dim(0.7))
	_sub.add_theme_color_override("font_shadow_color", UiStyle.SHADOW)
	_sub.add_theme_constant_override("shadow_offset_y", 1)
	_sub.position = Vector2(MARGIN, 96.0)
	_root.add_child(_sub)
	_list = MenuList.new()
	_root.add_child(_list)
	_tabs.position = Vector2(MARGIN, 108.0)
	_tabs.set_pages(["DRIVING", "CONTROLS", "AUDIO", "VIDEO"])
	_tabs.page_shown.connect(_show_page.bind(false))
	_tabs.entered.connect(_show_page.bind(true))
	_root.add_child(_tabs)
	_hint = KeyHints.new()
	_root.add_child(_hint)
	_status = Control.new()
	_status.anchor_left = 1.0
	_status.anchor_right = 1.0
	_status.offset_left = -400.0
	_status.offset_right = -MARGIN
	_status.offset_top = 34.0
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status.draw.connect(_draw_status)
	_root.add_child(_status)


## Top right of the main menu: what RACE would start with.
func _draw_status() -> void:
	var w := _status.size.x
	var track := (load(GameSettings.TRACKS[GameSettings.track]) as TrackSpec).label
	var lines := [["NEXT RACE", "%s  ·  %s" % [track, GameSettings.LOOK_NAMES[GameSettings.look]]],
			["CAR", (load(GameSettings.CARS[GameSettings.car]) as CarSpec).label]]
	var y := 6.0
	for l: Array in lines:
		UiStyle.text(_status, UiStyle.label_font(), Vector2(0, y), l[0], 8, UiStyle.dim(0.65), HORIZONTAL_ALIGNMENT_RIGHT, w)
		UiStyle.text(_status, UiStyle.font(500), Vector2(0, y + 16.0), l[1], 13, UiStyle.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, w)
		y += 38.0


## The logo, small in the corner, large on the main menu; dark letters in the light car selection.
func _draw_brand() -> void:
	# On the main menu a title over the choices, not a header: big, and lower down
	var h := 64.0 if _big_brand else 13.0
	var tex := UiStyle.logo(false, h)
	_brand.draw_texture_rect(tex, Rect2(-16.0 if _big_brand else 0.0, 50.0 if _big_brand else -3.0, h * tex.get_width() / tex.get_height(), h), false)


func _logo_rect(width: float) -> TextureRect:
	var r := TextureRect.new()
	var probe := UiStyle.logo(false, 100.0)
	r.texture = UiStyle.logo(false, width * probe.get_height() / probe.get_width())
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	r.size = Vector2(width, width * r.texture.get_height() / r.texture.get_width())
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _build_idle_tag() -> void:
	_idle_tag = Control.new()
	_idle_tag.set_anchors_preset(Control.PRESET_FULL_RECT)
	_idle_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_idle_tag.visible = false
	_idle_tag.draw.connect(_draw_idle_tag)
	add_child(_idle_tag)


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
	var keys: Array
	match screen:
		View.CONDITIONS:
			keys = [["↑ ↓", "Choose"], ["← →", "Change"], ["ENTER", "Select"], ["ESC", "Back"]]
		View.CHAMPIONSHIP:
			keys = [["↑ ↓", "Choose"], ["← →", "Change"], ["ENTER", "Select"], ["ESC", "Back"]]
		View.CAREER:
			keys = [["← →", "Choose"], ["ENTER", "Open"], ["ESC", "Back"]]
		View.WEATHER:
			keys = [["← →", "Choose"], ["ENTER", "Take it"], ["ESC", "Back"]]
		View.GARAGE:
			keys = [["Q  E", "Class"], ["← →", "Choose"], ["↑ ↓", "Paint or car"], ["ENTER", "Take it"], ["ESC", "Back"]]
			if _garage.career:
				keys.pop_front()
		View.SETTINGS, View.LEADERBOARD:
			keys = [["↑ ↓", "Choose"], ["← →", "Change"], ["ESC", "Back"]]
		View.PAUSE:
			keys = [[GameSettings.key_label("change_camera"), "Camera"], [GameSettings.key_label("reset_track"), "Back to track"],
					[GameSettings.key_label("reset_car"), "Flip car"], ["ESC", "Resume"]]
		View.ONLINE, View.LOBBY:
			keys = [["↑ ↓", "Choose"], ["ENTER", "Select"], ["ESC", "Back"]]
		_:
			keys = [["↑ ↓", "Choose"], ["ENTER", "Select"]]
	_hint.dark = false
	_hint.show_keys(keys)


func _build_screens() -> void:
	_table = ResultTable.new()
	_table.position = Vector2(MARGIN, 160.0)
	for part: Control in [_settings, _setup, _weather, _career, _leaders, _season, _table, _garage, _online]:
		part.visible = false
		_root.add_child(part)
	_settings.option_changed.connect(option_changed.emit)
	_setup.car_wanted.connect(show_garage.bind(View.CONDITIONS))
	_setup.car_two_wanted.connect(show_garage.bind(View.CONDITIONS, 1))
	_setup.weather_wanted.connect(show_weather)
	_setup.start_wanted.connect(start_game)
	_setup.track_chosen.connect(track_chosen.emit)
	_weather.previewed.connect(look_previewed.emit)
	_weather.chosen.connect(_keep_weather)
	_garage.car_previewed.connect(car_previewed.emit)
	_garage.paint_previewed.connect(paint_previewed.emit)
	_garage.chosen.connect(_leave_garage)
	_career.chosen.connect(_choose_season)
	_news = Label.new()
	_news.add_theme_font_override("font", UiStyle.label_font())
	_news.add_theme_font_size_override("font_size", 10)
	_news.add_theme_color_override("font_color", UiStyle.YELLOW)
	_news.visible = false
	_root.add_child(_news)
