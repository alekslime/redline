extends Node3D
## The game: the root of game.tscn, the main scene. Loads the chosen circuit (or a flat test area), the cars,
## cameras, HUD and menus, and runs races, the championship, time trials, split screen and online play.

@export var use_circuit := true         ## drive on the chosen circuit (GameSettings.track); off (or model missing) = flat test area

var car: Car
var cam: ChaseCamera
var squeal: TireSqueal
var circuit: Circuit
var clock: LapClock             ## your lap times; only on the circuit
var menu: MenuSystem
var top_bar: TopBar
var gauge: Speedometer
var atmosphere: Atmosphere
var rain: Rain
var world_sounds: WorldSounds
var ears: Array[Hearing] = []    ## what each player's camera hears of their car
var smoke: TireSmoke
var dust: GroundDust
var floodlights: TrackLights
var trackside: Trackside
var showroom: Showroom
var marks: SkidMarks
var menu_cam: MenuCamera
var racing_line: RacingLine
var school: DrivingSchool      ## only while a first lap is being driven
var hud: CanvasLayer
var notice: Notice
var photo: PhotoMode
var ghost: GhostCar             ## only on the circuit
var race: Race                  ## only on the circuit
var limits: TrackLimits         ## only on the circuit
var replay: Replay              ## only on the circuit
var weather: WeatherChange      ## only on the circuit
var _last_results := []        # what the results screen showed, to show it again after a replay
var _camera_before := 0
var _session_of_replay := 0
var start_lights: StartLights
var _lap_panel: LapPanel
var rivals: Rivals
var crashes: Crashes
var _map: Minimap
var split: SplitScreen
## Player two in split screen: car, camera, clock, HUD and effects. Empty when you drive alone.
var two := {}
const SPLIT_ROWS := 3             ## cars listed in the standings of a half
var _standings: StandingsPanel
var net: Net
var board: Leaderboard
var music: Music             ## null while a tool runs the game
var _round := 0             # counts the online races, so one that was left does not go on loading
var _session := 0           # counts starts and returns to the menu, so a qualifying that was left ends
var _q_best := INF          # qualifying: best lap without a cut
var _q_laps := 0
var _q_cut := false         # this lap had a cut

const QUALIFYING_LAPS := 3  ## the first starts from the grid, so two flying laps
var _online := false        # an online race is being built or driven
var _wanted: Array[float] = []       # the medal times of this car here; empty in a race
var _medal := -1            # the one your best lap has won
var _road := ""             # LookPreset.road of what is shown
var _car_shown := 0         # index into GameSettings.CARS; the garage can show one that is not chosen yet


func _ready() -> void:
	GameSettings.load_all()
	Championship.load_all()
	# Building a car the first time takes up to 3.5 s; do that for every car while the menus are open. Not when
	# a tool runs the game: it quits at any moment, and builds each car when it needs it anyway.
	if not _run_by_tool():
		CarParts.warm_up(GameSettings.opponent_cars(load(GameSettings.CARS[GameSettings.car])))
	get_tree().auto_accept_quit = false            # closing waits for the warm-up: see _notification()
	if not get_window().window_input.is_connected(_on_window_input):
		get_window().window_input.connect(_on_window_input)
	if GameSettings.mode == GameSettings.Mode.CHAMPIONSHIP:
		Championship.prepare()             # the saved settings just came back
	elif GameSettings.mode == GameSettings.Mode.TRIAL:
		GameSettings.lend(GameSettings.ALONE)
	elif GameSettings.mode == GameSettings.Mode.SCHOOL:
		GameSettings.lend(GameSettings.SCHOOL)
	net = Net.of(get_tree())
	if net.called:                     # an online race on another circuit than the one saved here
		GameSettings.track = net.setup.track
	GameSettings.setup_inputs()
	# Who has which gamepad. A method, not a lambda: a lambda left on Input (which outlives every script) made
	# Godot crash every time it quit.
	if not Input.joy_connection_changed.is_connected(_on_pads_changed):
		Input.joy_connection_changed.connect(_on_pads_changed)
	GameSettings.apply_audio()
	GameSettings.apply_video(get_tree())
	music = Music.of(get_tree())
	board = Leaderboard.of(get_tree())
	var m := MenuSystem.new()
	add_child(m)
	m.show_cover()
	await get_tree().process_frame     # so the cover is on screen during the slow part
	await get_tree().process_frame
	if not _run_by_tool():
		await ShaderWarmup.run(get_tree(), m.show_cover)
	_build_world()
	var track: TrackSpec = load(GameSettings.TRACKS[GameSettings.track])
	var on_circuit := use_circuit and ResourceLoader.exists(track.model_path)
	if on_circuit:
		circuit = Circuit.new()
		circuit.spec = track
		add_child(circuit)
		await circuit.ground_ready()
	else:
		_build_flat_ground()

	car = Car.new()
	_car_shown = GameSettings.car
	car.spec = load(GameSettings.CARS[_car_shown])
	car.position = Vector3(0.0, 1.0, 0.0)
	var paint := GameSettings.paints[_car_shown]
	car.paint_color = GameSettings.colours(car.spec)[paint][1]
	car.design = GameSettings.design(car.spec, paint)
	add_child(car)
	if on_circuit:
		clock = circuit.add_clock(car)
		clock.spawn()

	ears.append(Hearing.new(car, null))
	add_child(ears[0])
	var fx := _add_effects(car, ears[0])
	squeal = fx.squeal
	smoke = fx.smoke
	dust = fx.dust
	marks = fx.marks

	rain = Rain.new()
	rain.car = car
	add_child(rain)

	if circuit:
		floodlights = TrackLights.new()
		floodlights.circuit = circuit
		add_child(floodlights)
		trackside = Trackside.new()
		trackside.circuit = circuit
		add_child(trackside)
		world_sounds = WorldSounds.new()
		world_sounds.crowd = trackside.crowd
		world_sounds.circuit = circuit
		world_sounds.ears = ears
		add_child(world_sounds)

	cam = ChaseCamera.new()
	cam.target = car
	cam.circuit = circuit
	add_child(cam)
	cam.set_mode(GameSettings.camera)
	cam.view_changed.connect(_on_camera)
	cam.make_current()
	cam.snap_to_target()

	photo = PhotoMode.new()
	add_child(photo)
	menu_cam = MenuCamera.new()
	menu_cam.target = car
	add_child(menu_cam)
	showroom = Showroom.new()
	add_child(showroom)

	var parts := _build_hud(car, clock, 0, squeal)
	hud = parts.hud
	top_bar = parts.top_bar
	gauge = parts.gauge
	notice = parts.notice
	_lap_panel = parts.get("laps")
	_map = parts.get("map")
	start_lights = parts.get("lights")
	if circuit:
		ghost = GhostCar.new()
		ghost.car = car
		ghost.clock = clock
		add_child(ghost)
		_lap_panel.ghost = ghost
		racing_line = RacingLine.new()
		racing_line.car = car
		racing_line.circuit = circuit
		add_child(racing_line)
		race = Race.new()
		race.set_players([car] as Array[Car], [clock] as Array[LapClock])
		add_child(race)
		race.announced.connect(_announce)
		race.lights_out.connect(world_sounds.cheer)
		limits = TrackLimits.new()
		limits.race = race
		add_child(limits)
		limits.watch(car, clock)
		race.limits = limits
		_lap_panel.limits = limits
		_lap_panel.car = car
		replay = Replay.new()
		replay.circuit = circuit
		add_child(replay)
		race.lights_out.connect(_record_replay)
		race.finished.connect(func(times: Array[float], total: float) -> void:
			replay.stop_recording()
			_last_results = [times, total])
		replay.ended.connect(_replay_ended)
		var bar_layer := CanvasLayer.new()          # not in the HUD: that is hidden during a replay
		add_child(bar_layer)
		var bar := ReplayBar.new()
		bar.replay = replay
		bar_layer.add_child(bar)
		weather = WeatherChange.new()
		weather.atmosphere = atmosphere
		weather.race = race
		add_child(weather)
		weather.changed.connect(_apply_look)
		weather.announced.connect(func(text: String) -> void: _announce(text, -1))
		race.lights_out.connect(_plan_weather)
		crashes = Crashes.new()
		add_child(crashes)
		crashes.watch(car)
		rivals = Rivals.new()
		rivals.car = car
		rivals.players = [car] as Array[Car]
		rivals.cameras = [cam] as Array[Camera3D]
		rivals.circuit = circuit
		rivals.race = race
		rivals.limits = limits
		add_child(rivals)
		rivals.joined.connect(crashes.watch)
		_map.rivals = rivals
		m.rivals = rivals
		m.limits = limits
		m.replay = replay
		m.replay_requested.connect(_play_replay)
		_standings = parts.standings
		_standings.rivals = rivals
		start_lights.race = race
	add_child(hud)
	split = SplitScreen.new()
	add_child(split)

	_apply_look()

	# Saved settings, then the menu (it pauses the game until a race starts)
	car.tc_on = GameSettings.tc
	car.abs_on = GameSettings.abs_aid
	car.esp_on = GameSettings.esp
	car.manual = GameSettings.manual
	gauge.use_mph = GameSettings.use_mph
	top_bar.use_mph = GameSettings.use_mph

	m.car = car
	m.subtitle = track.label.to_upper() if on_circuit else "TEST TRACK"
	await _settle()
	menu = m
	menu.view_changed.connect(_on_view)
	menu.look_previewed.connect(_show_look)
	menu.paint_previewed.connect(_show_paint)
	menu.car_previewed.connect(_show_car)
	menu.showroom_idle.connect(func(on: bool) -> void: menu_cam.idle = on)
	menu.option_changed.connect(_on_option)
	menu.restart_requested.connect(_restart)
	menu.start_requested.connect(_on_start)
	if race:
		race.finished.connect(menu.show_results)
	menu.main_menu_requested.connect(_back_to_main)
	menu.quit_requested.connect(close_game)
	menu.track_chosen.connect(_change_track.bind("conditions"))
	menu.round_called.connect(_start_round)
	menu.school_called.connect(_start_school)
	if clock:
		clock.lap_completed.connect(_on_medal_lap)
	net.car = car
	menu.net = net
	menu.board = board
	menu.circuit = circuit
	net.people_changed.connect(menu.refresh_people)
	net.router_answered.connect(menu.refresh_join_text)
	net.race_called.connect(_start_online)
	net.everybody_ready.connect(_online_go)
	net.person_left.connect(_on_person_left)
	net.finish_told.connect(_on_finish_told)
	net.ended.connect(_on_net_ended)
	if race:
		race.player_finished.connect(_on_player_finished)
	if net.called:                    # the host started a race on this circuit
		GameSettings.reopen = ""
		_start_online()
		return
	if GameSettings.reopen in ["championship", "school"]:
		GameSettings.reopen = ""
		_restart()
		return
	if GameSettings.reopen == "conditions":
		menu.show_conditions()
	elif GameSettings.first_start and (not _run_by_tool() or "welcome" in OS.get_cmdline_user_args()):
		menu.show_welcome()
	else:
		menu.show_main()
	GameSettings.reopen = ""
	menu.fade_cover()


## Another circuit: the whole world is built again, behind the black screen, and the race screen comes back.
func _change_track(then := "conditions") -> void:
	menu.show_cover("Loading %s" % (load(GameSettings.TRACKS[GameSettings.track]) as TrackSpec).label)
	await get_tree().process_frame
	await get_tree().process_frame
	GameSettings.reopen = then
	get_tree().paused = false
	get_tree().reload_current_scene()


# ------------------------------------------------------------------ championship and medals

## The next race of the championship: its circuit first, if it is another one than this.
func _start_round() -> void:
	var here := circuit.spec
	Championship.prepare()
	if load(GameSettings.TRACKS[GameSettings.track]) != here:
		_change_track("championship")
		return
	_show_car(GameSettings.car)
	_show_look(GameSettings.look)
	menu.start_game()                  # asks for the start, like the race screen does


## The driving school, on its own circuit.
func _start_school() -> void:
	if circuit == null or load(GameSettings.TRACKS[GameSettings.track]) != circuit.spec:
		_change_track("school")
		return
	_show_car(GameSettings.car)
	_show_look(GameSettings.look)
	menu.start_game()


func _begin_school() -> void:
	_end_school()
	car.tc_on = true
	car.abs_on = true
	car.esp_on = true
	car.manual = false
	racing_line.forced = true
	_wanted = []                     # no medals here
	_lap_panel.goal = []
	school = DrivingSchool.new()
	school.car = car
	school.circuit = circuit
	school.clock = clock
	school.finished.connect(func(time: float) -> void:
		_end_school()
		menu.show_school_end(time))
	hud.add_child(school)


## Leaves the aids on and the line there until the main menu: the lap may go on.
func _end_school() -> void:
	if school:
		school.queue_free()
		school = null


## In practice and time trials: the next medal to win, beside the lap times.
func _show_goal() -> void:
	if _lap_panel == null:
		return
	_lap_panel.goal = []
	_wanted = []
	if GameSettings.LAP_CHOICES[GameSettings.race_length] == 0 and two.is_empty() and not net.active():
		_wanted = LapTargets.times(circuit.spec, GameSettings.CARS[_car_shown], atmosphere.look.road())
		_medal = LapTargets.medal(clock.best_time, _wanted)
		var next := (LapTargets.NAMES.size() if _medal < 0 else _medal) - 1
		if next >= 0 and not _wanted.is_empty():
			_lap_panel.goal = [(LapTargets.NAMES[next] as String).to_upper(), _wanted[next], LapTargets.METALS[next]]


func _on_medal_lap(_number: int, time: float, is_best: bool) -> void:
	if not (race and race.state != Race.State.OFF and race.laps > 0 and _number >= race.laps):   # the flag has its own sound
		UiSounds.play("best_lap" if is_best else "lap")
	# Alone, in practice or a time trial. Not when a tool drives: its laps are the computer's
	if clock.last_counted and not _wanted.is_empty() and (not _run_by_tool() or "leaderboard" in OS.get_cmdline_user_args()):
		board.add_lap(circuit.spec, GameSettings.CARS[_car_shown], atmosphere.look.road(), time)
	if not is_best or _wanted.is_empty():
		return
	var before := _medal
	_show_goal()
	var won := LapTargets.medal(time, _wanted)
	if won >= 0 and (before < 0 or won < before):
		notice.say("%s medal" % LapTargets.NAMES[won])


# ------------------------------------------------------------------ online

## The host called a race: load its circuit if it is another one, fill the grid, then wait for the others.
func _start_online() -> void:
	if circuit == null:
		return
	_round += 1
	var mine := _round
	_online = true
	if net.setup.track != GameSettings.track:
		GameSettings.track = net.setup.track
		_change_track("")
		return
	menu.world_runs = true
	menu.start_game()
	menu.show_cover("Getting the cars ready")
	race.stop()
	_hold(true)
	ghost.silent = true
	_show_car(GameSettings.car)
	GameSettings.look = net.setup.look
	_show_look(net.setup.look)
	await rivals.line_up_online(net)
	if mine != _round:
		return
	_to_grid()
	await _settle()
	if mine != _round:
		return
	rivals.ready_to_start()
	menu.show_cover("Waiting for the others")
	net.loaded()


func _online_go(hold: float) -> void:
	if not _online:
		return
	var laps: int = GameSettings.LAP_CHOICES[net.setup.laps]
	_hold(false)
	_start_music()
	race.start(laps, hold)
	start_lights.reset()
	if laps == 0:
		rivals.let_go()
	menu.fade_cover()


func _on_player_finished(_player: int) -> void:
	UiSounds.play("finish")
	if world_sounds:
		world_sounds.cheer()
	if _online and rivals.you:
		if rivals.you.finish_time < 0.0:
			rivals.you.finish_time = rivals.clock
		net.tell_finish(rivals.you.finish_time)


func _on_finish_told(id: int, time: float) -> void:
	if _online:
		rivals.told_finish(id, time)
		menu.refresh_results()


func _on_person_left(id: int, who: String) -> void:
	if _online:
		rivals.drop(id)
		menu.refresh_results()
		notice.say("%s has left" % who)


## The connection is gone, by choice or not.
func _on_net_ended(why: String) -> void:
	if _online:
		await _back_to_main()
	if why != "":
		menu.show_online(why)
	elif menu.screen == MenuSystem.View.LOBBY:
		menu.show_main()


func _on_option(key: String, value) -> void:
	match key:
		"tc": car.tc_on = value
		"abs": car.abs_on = value
		"esp": car.esp_on = value
		"manual": car.manual = value
		"mph":
			gauge.use_mph = value
			top_bar.use_mph = value
		"look":
			_show_look(value)
		"blur": atmosphere.set_motion_blur(0 if split.is_open() else value)
		"quality":
			atmosphere.set_quality(value)
			if trackside:
				trackside.set_quality(value)
		"resolution": atmosphere.set_resolution(GameSettings.resolution)
	if not two.is_empty():               # player two has aids of their own; the rest is for both
		match key:
			"tc2": two.car.tc_on = value
			"abs2": two.car.abs_on = value
			"esp2": two.car.esp_on = value
			"manual2": two.car.manual = value
			"layout": split.refit()
			"mph":
				two.gauge.use_mph = value
				two.top_bar.use_mph = value
	split.sync()


## A lap time only means something against the same car in the same weather.
func _use_record() -> void:
	if ghost:
		ghost.use_record(LapRecords.key(circuit.spec, GameSettings.CARS[_car_shown], atmosphere.look.road()))


func _show_look(index: int) -> void:
	atmosphere.set_look(index)
	_apply_look()


func _show_car(index: int) -> void:
	if index != _car_shown:
		_car_shown = index
		car.set_spec(load(GameSettings.CARS[index]))
		car.reset_physics_interpolation()
		cam.snap_to_target()
		_use_record()
		if showroom.visible:              # another car stands on the floor at another height
			showroom.open(car)
			menu_cam.refit()
	_show_paint(GameSettings.paints[index])


func _show_paint(index: int) -> void:
	var before := car.spec
	car.set_paint(GameSettings.colours(car.base_spec)[index][1], GameSettings.design(car.base_spec, index))
	if car.spec != before and showroom.visible:        # a version with a model of its own stands there now
		showroom.open(car)
		menu_cam.refit()


func _on_camera(label: String) -> void:
	notice.say(label)
	GameSettings.camera = cam.mode
	GameSettings.save_all()


## Which camera films the car, and whether the HUD is there. The pause menu keeps the race in view.
func _on_view(view: MenuSystem.View) -> void:
	hud.visible = view == MenuSystem.View.NONE
	car.hands_off = view != MenuSystem.View.NONE      # online the world runs on behind the menu
	if not two.is_empty():
		two.hud.visible = hud.visible
		_show_split(view == MenuSystem.View.NONE or view == MenuSystem.View.PAUSE)
	if photo.is_open() and view != MenuSystem.View.PHOTO:
		photo.close()
	_enter_showroom(view == MenuSystem.View.GARAGE)
	_tell_music(view)
	match view:
		MenuSystem.View.PHOTO:
			photo.car = car
			photo.circuit = circuit
			photo.open()
		MenuSystem.View.NONE, MenuSystem.View.PAUSE:
			if not split.is_open():
				cam.make_current()
		MenuSystem.View.CHAMPIONSHIP, MenuSystem.View.CAREER, MenuSystem.View.LEADERBOARD:
			menu_cam.show_shot("results", not menu_cam.current)
		MenuSystem.View.MAIN, MenuSystem.View.ONLINE, MenuSystem.View.LOBBY:
			_drop_player_two()
			menu_cam.show_shot("main", not menu_cam.current)
		MenuSystem.View.CONDITIONS:
			menu_cam.show_shot("conditions")
		MenuSystem.View.WEATHER:
			menu_cam.show_shot("weather")
		MenuSystem.View.RESULTS:
			menu_cam.show_shot("results", true)
		MenuSystem.View.GARAGE:
			menu_cam.show_shot("garage", true)
			car.set_cabin_detail(true)


## The song goes on from screen to screen; the pause menu makes it quieter, and the credit stands clear of the HUD.
func _tell_music(view: MenuSystem.View) -> void:
	if music == null:
		return
	var driving := view == MenuSystem.View.NONE
	music.credit.place = SongCredit.Place.MENU if not driving else SongCredit.Place.SPLIT \
			if not two.is_empty() and GameSettings.split_layout == 0 else SongCredit.Place.RACE
	music.set_quiet(view == MenuSystem.View.PAUSE)
	if view in [MenuSystem.View.MAIN, MenuSystem.View.CONDITIONS, MenuSystem.View.CAREER, MenuSystem.View.CHAMPIONSHIP, MenuSystem.View.LOBBY]:
		music.in_menus()


## The race's own song. Player two may have joined since the menu closed, so the place is asked for again.
func _start_music() -> void:
	if music:
		_tell_music(MenuSystem.View.NONE)
		music.in_race()


## The garage is a room of its own: the circuit, its weather and the sky are gone while it is open.
func _enter_showroom(on: bool) -> void:
	if on == showroom.visible:
		return
	if circuit:
		circuit.visible = not on
		trackside.visible = not on
	atmosphere.go_inside(showroom.environment if on else null)
	if on:
		rain.set_weather(0.0, 0.0)
		if circuit:
			floodlights.set_energy(0.0)
		car.set_headlights(false)
		showroom.open(car)
	else:
		showroom.close()
		_apply_look()


## The parts of a look that live outside the sky: rain, wet ground and lamps.
func _apply_look() -> void:
	var l := atmosphere.look
	rain.set_weather(l.rain, l.snow)
	if l.road() != _road:              # tracks in the snow are gone with the snow
		_road = l.road()
		marks.clear()
		if not two.is_empty():
			two.fx.marks.clear()
	smoke.wet = l.road() != "dry"
	dust.wet = l.wetness > 0.5
	car.wetness = l.wetness
	car.snow = l.snow
	_use_record()
	if ghost:
		ghost.set_brightness(l.ghost_light)
	car.set_headlights(l.headlights)
	if rivals:
		rivals.set_weather(l.wetness, l.snow, l.headlights)
	if not two.is_empty():
		two.rain.set_weather(l.rain, l.snow)
		two.fx.smoke.wet = l.road() != "dry"
		two.fx.dust.wet = l.wetness > 0.5
		two.car.wetness = l.wetness
		two.car.snow = l.snow
		two.car.set_headlights(l.headlights)
	if circuit:
		circuit.set_wetness(l.wetness)
		circuit.set_snow(l.snow)
		circuit.set_window_glow(l.window_glow)
		floodlights.set_energy(l.floodlights)
		trackside.set_weather(maxf(l.rain, l.snow), l.wetness, l.snow)
		world_sounds.set_weather(l)


## Somebody is using the menus: the cars being prepared in the background wait a moment (car_parts.gd).
## From the window, as the menus take their keys before this node would see them.
func _on_window_input(event: InputEvent) -> void:
	if replay and replay.playing:
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			replay.stop()
			return
		var key := event as InputEventKey
		if key and key.pressed and not key.echo:
			match key.keycode:
				KEY_SPACE:
					replay.set_paused(not replay.paused)
				KEY_LEFT:
					replay.seek(replay.clock - 5.0)
				KEY_RIGHT:
					replay.seek(replay.clock + 5.0)
				KEY_UP:
					replay.change_speed(1)
				KEY_DOWN:
					replay.change_speed(-1)
	if event.is_pressed() and not event.is_echo() and (event is InputEventKey or event is InputEventJoypadButton
			or event is InputEventMouseButton):
		CarParts.hold()


func _on_pads_changed(_device: int, _connected: bool) -> void:
	GameSettings.setup_inputs()


static func _run_by_tool() -> bool:
	var args := OS.get_cmdline_args()
	return "-s" in args or "--script" in args


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		close_game()


## Quits once the cars being prepared in the background are done with (CarParts.stop()); the menu's Quit and
## the window's close button both come here.
func close_game() -> void:
	CarParts.stop()
	while CarParts.busy() or CarDamage.busy():
		await get_tree().process_frame
	get_tree().quit()


func _process(_delta: float) -> void:
	if menu and menu.screen == MenuSystem.View.NONE:
		CarParts.hold(2.0)            # driving or loading (slow frames): cars waiting to be prepared wait for the menus
	elif menu and menu.screen == MenuSystem.View.GARAGE:
		CarParts.in_garage()
	CarParts.pump()
	if car:
		var others: Array[Car] = []
		if rivals and rivals.active():
			others = rivals.nearest(MotionBlur.MOST_CARS - 1)
		atmosphere.follow_car(car, ghost, others)


## Puts the car back on the grid and the clock at zero, without loading everything again.
func _to_grid() -> void:
	marks.clear()
	if not two.is_empty():
		two.fx.marks.clear()
		two.clock.restart()
		two.cam.snap_to_target()
	if circuit:
		clock.restart()
	else:
		car.reset_state()
		car.linear_velocity = Vector3.ZERO
		car.angular_velocity = Vector3.ZERO
		car.global_transform = Transform3D(Basis.IDENTITY, Vector3.UP)
		car.reset_physics_interpolation()
	cam.snap_to_target()


## Every car of the race, from lights out until the flag.
func _record_replay() -> void:
	var cars: Array[Car] = []
	if rivals and rivals.active():
		for r in rivals.field:
			cars.append(r.car)
	else:
		cars.append(car)
		if not two.is_empty():
			cars.append(two.car)
	replay.start_recording(cars)


## The results screen's REPLAY: the race again from the cinematic camera, without the HUD. Esc ends it.
func _play_replay() -> void:
	menu.start_game()
	_camera_before = cam.mode
	cam.set_mode(ChaseCamera.Mode.CINEMATIC)
	hud.visible = false
	if not two.is_empty():
		two.hud.visible = false
	replay.play()            # the bar along the bottom (replay_bar.gd) shows the keys


func _replay_ended() -> void:
	cam.set_mode(_camera_before)
	if not _last_results.is_empty() and _session_of_replay == _session:
		menu.show_results(_last_results[0], _last_results[1], true)


## A new start or the menus while a replay runs: it stops without showing the results again.
func _end_replay() -> void:
	if replay and replay.playing:
		_session_of_replay = -1
		replay.stop()
	_session_of_replay = _session
	if replay:
		replay.stop_recording()


## Lights out: a race with changing weather plans when it turns (weather_change.gd). Not in a time trial, which keeps
## its weather for the records. Online the host has chosen the moment and sent it (net.setup.weather_at), so the
## grip changes for everybody together.
func _plan_weather() -> void:
	if _online:
		var at: float = net.setup.get("weather_at", -1.0)
		if at >= 0.0:
			weather.plan(net.setup.look, 0.0, at)
		return
	if not GameSettings.changing_weather or race.laps <= 0 or GameSettings.mode == GameSettings.Mode.TRIAL:
		return
	weather.plan(GameSettings.look, race.laps * car.spec.lap_seconds)


## The host's choice for an online race: seconds after lights out the weather turns, or -1 when it stays.
func _weather_start() -> float:
	if not GameSettings.changing_weather or GameSettings.race_length <= 0 or weather == null \
			or not WeatherChange.NEXT.has(GameSettings.look):
		return -1.0
	return weather.pick_start(GameSettings.LAP_CHOICES[GameSettings.race_length] * car.spec.lap_seconds)


## The weather chosen in the menus again, after a race in which it changed.
func _calm_weather() -> void:
	if weather and weather.stop():
		_show_look(GameSettings.look)


func _wants_qualifying() -> bool:
	return GameSettings.qualifying and GameSettings.rival_count() > 0 and two.is_empty() and not _online \
			and GameSettings.mode != GameSettings.Mode.TRIAL


## Three laps alone; the best without a cut decides the place on the grid among the opponents' predicted laps.
## Returns the place (0 = pole), or -1 when the player left meanwhile.
func _qualify(mine: int) -> int:
	var predicted := rivals.predicted_laps(atmosphere.look.road())
	rivals.leave()
	_to_grid()
	await _settle()
	if mine != _session:
		return -1
	limits.reset()
	_start_music()
	race.start(0)                 # like practice: no lights, the clock starts at the line
	_hold(false)
	menu.fade_cover()
	_q_best = INF
	_q_laps = 0
	_q_cut = false
	if not clock.lap_completed.is_connected(_on_qualifying_lap):
		clock.lap_completed.connect(_on_qualifying_lap)
		limits.cut.connect(_on_qualifying_cut)
	_announce("Qualifying: best of %d laps" % QUALIFYING_LAPS, -1)
	while _q_laps < QUALIFYING_LAPS and mine == _session:
		await get_tree().process_frame
	if mine != _session:
		return -1                     # the new start has these connected again
	clock.lap_completed.disconnect(_on_qualifying_lap)
	limits.cut.disconnect(_on_qualifying_cut)
	var slot := predicted.filter(func(p: Array) -> bool: return p[1] < _q_best).size()
	race.stop()
	_hold(true)
	# The grid with everybody's lap; START RACE goes on
	var rows: Array = []
	for i in predicted.size() + 1:
		if i == slot:
			rows.append(["YOU", Circuit.format_time(_q_best) if _q_best < INF else "no lap", true, car.spec.label])
		var k := i if i < slot else i - 1
		if i != slot:
			rows.append([predicted[k][0], Circuit.format_time(predicted[k][1]), false, predicted[k][2]])
	var accepted := [false]
	var on_accept := func() -> void: accepted[0] = true
	menu.grid_accepted.connect(on_accept, CONNECT_ONE_SHOT)
	menu.show_grid(rows, "QUALIFIED P%d" % (slot + 1) if _q_best < INF else "NO LAP: YOU START LAST")
	while not accepted[0] and mine == _session:
		await get_tree().process_frame
	if menu.grid_accepted.is_connected(on_accept):
		menu.grid_accepted.disconnect(on_accept)
	if mine != _session:
		return -1
	return slot


func _on_qualifying_lap(_number: int, time: float, _is_best: bool) -> void:
	if not _q_cut:
		_q_best = minf(_q_best, time)
	_q_cut = false
	_q_laps += 1


func _on_qualifying_cut(c: Car, _count: int, _penalty: float) -> void:
	if c == car and clock.running:
		_q_cut = true


## The car stands on the grid and the menu is gone.
func _begin() -> void:
	_start_music()
	if GameSettings.mode == GameSettings.Mode.SCHOOL:
		_begin_school()
	else:
		_show_goal()
	if race:
		limits.reset()
		race.start(GameSettings.LAP_CHOICES[GameSettings.race_length])
		start_lights.reset()
		if not two.is_empty():
			(two.lights as StartLights).reset()


## With opponents the grid has to be filled first, behind the black screen.
func _on_start() -> void:
	if net.active():
		if net.hosting():
			net.call_race(_weather_start())
		return
	if GameSettings.players == 2 and two.is_empty() and circuit:
		menu.show_cover("Getting the cars ready")
		await get_tree().process_frame
		await get_tree().process_frame
		_add_player_two()
	if rivals and (GameSettings.rival_count() > 0 or not two.is_empty()):
		_restart()
	else:
		_begin()


func _restart() -> void:
	_session += 1
	_end_replay()
	_calm_weather()
	var mine := _session
	menu.start_game()     # closes the screen and lets time run, so the car can land on its springs
	menu.show_cover("Getting the cars ready" if GameSettings.rival_count() > 0 and GameSettings.opponents > 0 else "")
	if race:
		race.stop()
	_hold(true)
	if rivals:
		rivals.leave()
		ghost.silent = GameSettings.rival_count() > 0 or not two.is_empty()     # in split screen it would confuse
		if ghost.silent:
			await rivals.line_up(GameSettings.rival_count(), GameSettings.level)
			if _wants_qualifying():
				var slot := await _qualify(mine)
				if slot < 0:
					return                # left for the menus, or started again
				await rivals.line_up(GameSettings.rival_count(), GameSettings.level, slot)
	_to_grid()
	await _settle()
	if rivals and rivals.active():
		rivals.ready_to_start()
	_hold(false)
	_begin()
	menu.fade_cover()


func _back_to_main() -> void:
	_session += 1
	_end_replay()
	_calm_weather()
	if _online:
		_online = false
		_round += 1
		menu.world_runs = false
		net.quit_race()
	menu.start_game(false)     # closes the pause screen or the end of the school, and lets time run
	menu.show_cover()
	if race:
		race.stop()
	if rivals:
		rivals.leave()
		ghost.silent = false
	if racing_line and racing_line.forced:
		_end_school()
		racing_line.forced = false
		car.tc_on = GameSettings.tc
		car.abs_on = GameSettings.abs_aid
		car.esp_on = GameSettings.esp
		car.manual = GameSettings.manual
	_to_grid()
	await _settle()
	if GameSettings.mode == GameSettings.Mode.CHAMPIONSHIP:
		menu.show_championship()
	elif GameSettings.reopen == "conditions":      # the driving school sends its pupil to a race
		GameSettings.reopen = ""
		menu.show_conditions()
	else:
		menu.show_main()
	menu.fade_cover()


## The car starts a little above the road. Lets it land on its springs before the menu stops time.
func _settle() -> void:
	for i in 50:
		await get_tree().physics_frame
	cam.snap_to_target()
	if not two.is_empty():
		two.cam.snap_to_target()


func _hold(on: bool) -> void:
	car.held = on
	if not two.is_empty():
		two.car.held = on


## Engine sound, exhaust flames, tyre squeal, smoke, dust and skid marks of one car.
func _add_effects(c: Car, hears: Hearing) -> Dictionary:
	var engine_sound := EngineSound.new()
	engine_sound.car = c
	engine_sound.ears = hears
	add_child(engine_sound)
	var flames := ExhaustFlames.new()
	flames.car = c
	flames.engine = engine_sound
	add_child(flames)
	var sq := TireSqueal.new()
	sq.car = c
	sq.ears = hears
	add_child(sq)
	var cs := CarSounds.new()
	cs.car = c
	cs.ears = hears
	add_child(cs)
	var sm := TireSmoke.new()
	sm.car = c
	add_child(sm)
	var du := GroundDust.new()
	du.car = c
	add_child(du)
	var mk := SkidMarks.new()
	mk.car = c
	add_child(mk)
	var rumble := Rumble.new()
	rumble.car = c
	add_child(rumble)
	return {"engine": engine_sound, "flames": flames, "squeal": sq, "sounds": cs, "smoke": sm, "dust": du, "marks": mk,
			"rumble": rumble}


## The HUD of one player, in a layer of its own (split screen moves it into that player's half).
func _build_hud(c: Car, k: LapClock, player: int, sq: TireSqueal) -> Dictionary:
	var layer := CanvasLayer.new()
	layer.visible = false
	var out := {"hud": layer}
	var bar := TopBar.new()
	bar.car = c
	bar.squeal = sq
	layer.add_child(bar)
	out.top_bar = bar
	if circuit:
		var laps := LapPanel.new()
		laps.clock = k
		layer.add_child(laps)
		out.laps = laps
		var map := Minimap.new()
		map.circuit = circuit
		map.car = c
		layer.add_child(map)
		out.map = map
	var aids := DriverAids.new()
	aids.car = c
	layer.add_child(aids)
	var g := Speedometer.new()
	g.car = c
	layer.add_child(g)
	out.gauge = g
	var n := Notice.new()
	layer.add_child(n)
	out.notice = n
	if circuit:
		var standings := StandingsPanel.new()
		standings.player = player
		standings.rivals = rivals
		layer.add_child(standings)
		out.standings = standings
		var lights := StartLights.new()
		lights.race = race
		layer.add_child(lights)
		out.lights = lights
	bar.use_mph = GameSettings.use_mph
	g.use_mph = GameSettings.use_mph
	return out


## Builds player two: their car behind yours on the grid, a camera, sounds, effects, lap clock and HUD.
func _add_player_two() -> void:
	var c := Car.new()
	c.player = 1
	c.spec = load(GameSettings.CARS[GameSettings.car2])
	var paint := GameSettings.paint_of_two()
	c.paint_color = GameSettings.colours(c.spec)[paint][1]
	c.design = GameSettings.design(c.spec, paint)
	add_child(c)
	var k := circuit.add_clock(c, 1)
	k.spawn()
	var film := ChaseCamera.new()
	film.target = c
	film.circuit = circuit
	add_child(film)
	film.set_mode(GameSettings.camera2)
	film.view_changed.connect(func(_label: String) -> void:
		GameSettings.camera2 = film.mode
		GameSettings.save_all())
	ears.append(Hearing.new(c, film))
	add_child(ears[1])
	var fx := _add_effects(c, ears[1])
	var wet := Rain.new()
	wet.car = c
	wet.cam = film
	wet.quiet = true
	add_child(wet)
	var parts := _build_hud(c, k, 1, fx.squeal)
	add_child(parts.hud)
	film.view_changed.connect((parts.notice as Notice).say)
	(parts.map as Minimap).rivals = rivals
	crashes.watch(c)
	c.tc_on = GameSettings.tc2
	c.abs_on = GameSettings.abs2
	c.esp_on = GameSettings.esp2
	c.manual = GameSettings.manual2
	two = parts
	two.car = c
	two.clock = k
	two.cam = film
	two.rain = wet
	two.fx = fx
	_standings.rows = SPLIT_ROWS      # half the height: a full list would cover the map
	(parts.standings as StandingsPanel).rows = SPLIT_ROWS
	race.set_players([car, c] as Array[Car], [clock, k] as Array[LapClock])
	limits.watch(c, k)
	if parts.get("laps"):
		(parts.laps as LapPanel).limits = limits
		(parts.laps as LapPanel).car = c
	rivals.players = [car, c] as Array[Car]
	rivals.cameras = [cam, film] as Array[Camera3D]
	_apply_look()


## Back to one player: everything of player two goes.
func _drop_player_two() -> void:
	if two.is_empty():
		return
	_show_split(false)
	race.set_players([car] as Array[Car], [clock] as Array[LapClock])
	rivals.players = [car] as Array[Car]
	rivals.cameras = [cam] as Array[Camera3D]
	circuit.clocks.erase(two.clock)
	limits.forget(two.car)
	_standings.rows = 0
	for n: Node in [ears.pop_back(), two.car, two.clock, two.cam, two.rain, two.hud] + (two.fx as Dictionary).values():
		n.queue_free()
	two = {}


## Split screen on while player two races or the race is paused; off for the menus, results and photos.
func _show_split(on: bool) -> void:
	if on == split.is_open():
		return
	if on:
		split.open([[cam, hud], [two.cam, two.hud]])
		atmosphere.set_motion_blur(0)       # it keeps one car sharp, and the world has only one
	else:
		split.close()
		cam.make_current()
		atmosphere.set_motion_blur(GameSettings.motion_blur)


func _announce(words: String, who: int) -> void:
	if who <= 0:
		notice.say(words)
	if who != 0 and not two.is_empty():
		(two.notice as Notice).say(words)


func _build_world() -> void:
	atmosphere = Atmosphere.new()
	add_child(atmosphere)


func _build_flat_ground() -> void:
	# Big flat ground
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2000.0, 1.0, 2000.0)
	shape.shape = box
	shape.position = Vector3(0.0, -0.5, 0.0)
	ground.add_child(shape)
	var plane := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2000.0, 2000.0)
	plane.mesh = pm
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.22, 0.22, 0.24)
	plane.material_override = gmat
	ground.add_child(plane)
	add_child(ground)

	# Pylons along a straight so you can feel speed
	var pylon_mat := StandardMaterial3D.new()
	pylon_mat.albedo_color = Color(0.95, 0.4, 0.1)
	for i in 80:
		for side in [-8.0, 8.0]:
			var p := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.5, 1.2, 0.5)
			p.mesh = bm
			p.material_override = pylon_mat
			p.position = Vector3(side, 0.6, -i * 30.0)
			add_child(p)
