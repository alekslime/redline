extends SceneTree
## Goes through the driving school as a newcomer does, with the computer at the wheel, and checks every way out of
## it. Prints SCHOOL OK or what went wrong, and exits with 1 when something did. One way at a time, so they can run
## side by side:
##   godot --headless --fixed-fps 60 --path . -s tools/check_school.gd -- welcome way=race      to the end, then a first race
##   ... way=on       to the end, then drives on, and leaves over the pause menu
##   ... way=esc      to the end, then B for the main menu, and starts an ordinary race
##   ... way=leave    leaves halfway, over the pause menu, and starts an ordinary race
##   ... way=again    restarts halfway
##   ... way=pad      the first lessons with a gamepad: pedals, hints, Back to the road, pause
## Use a user folder of its own (APPDATA, XDG_DATA_HOME): "welcome" is the very first start, without any settings.

var _wrong := 0
var _way := "race"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	AudioServer.lock()          # no mixing: run faster than real time, Godot 4.8's mixer now and then crashes
	for a in OS.get_cmdline_user_args():
		if a.begins_with("way="):
			_way = a.trim_prefix("way=")
	change_scene_to_file("res://game.tscn")
	await _until(func() -> bool: return _menu() and _menu().screen == MenuSystem.View.SCHOOL, 60.0, "the welcome screen")
	var car_before := GameSettings.car
	await _press("YES, SHOW ME HOW")
	await _until(func() -> bool: return _school() != null, 120.0, "the school")
	if _school() == null:
		_end()
		return
	_check(_game().circuit.spec.resource_path == GameSettings.TRACKS[GameSettings.SCHOOL.track], "on its own circuit")
	_check(_game().car.tc_on and _game().car.abs_on and _game().car.esp_on and not _game().car.manual, "every aid is on")
	_check(_game().racing_line.forced, "the line is on the road")
	match _way:
		"race", "on", "esc": await _whole()
		"leave": await _leave()
		"again": await _again()
		"pad": await _pad()
	if _way != "on" and _way != "again" and _way != "pad":
		_check(GameSettings.car == car_before, "your own car is back")
	_end()


func _whole() -> void:
	_drive()
	var seen := [-1]
	await _until(func() -> bool:
		if _school() and _school().step != seen[0]:
			seen[0] = _school().step
			print("  lesson %d: %s" % [seen[0] + 1, _school()._lesson()[0]])
		return _menu().screen == MenuSystem.View.SCHOOL, 400.0, "the end screen")
	_game().car.driver = null
	_check(_school() == null, "the lessons are gone")
	_check(paused, "the game stands still")
	print("  ", _menu()._title.text, "   ", _menu()._sub.text)
	if _way == "on":
		await _press("DRIVE ON")
		_check(not paused and _menu().screen == MenuSystem.View.NONE, "driving on")
		await _wait(1.0)
		await _to_main()
		return
	if _way == "esc":
		await _button(JOY_BUTTON_B)
		await _at_main()
		await _race()
		return
	await _press("A FIRST RACE")
	await _until(func() -> bool: return _menu().screen == MenuSystem.View.CONDITIONS and not _menu()._cover.visible, 30.0, "the race screen")
	_check(GameSettings.mode == GameSettings.Mode.RACE, "an ordinary race")
	_check(GameSettings.level == 0 and GameSettings.rival_count() == 3 and GameSettings.LAP_CHOICES[GameSettings.race_length] == 3, "three easy opponents, three laps")
	_check(not _game().racing_line.forced, "the line follows the settings again")
	_check(_game().car.tc_on == GameSettings.tc, "the aids too")
	await _race()


func _leave() -> void:
	_drive()
	await _until(func() -> bool: return _school().step >= 2, 90.0, "the third lesson")
	_game().car.driver = null
	await _to_main()
	await _race()


func _again() -> void:
	_drive()
	await _until(func() -> bool: return _school().step >= 1, 60.0, "the second lesson")
	var old: WeakRef = weakref(_school())
	_game().car.driver = null
	await _button(JOY_BUTTON_START)
	await _press("RESTART")
	await _until(func() -> bool: return old.get_ref() == null and _school() != null, 30.0, "a new school")
	_check(_school() != null and _school().step == 0, "from the first lesson")
	_check(_game().hud.get_children().filter(func(c: Node) -> bool: return c is DrivingSchool and not c.is_queued_for_deletion()).size() == 1, "one panel, not two")


func _pad() -> void:
	var g := _game()
	await _axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_check("trigger" in _school()._lesson()[1], "hints for the gamepad")
	await _until(func() -> bool: return _school().step >= 1, 30.0, "the trigger drives off")
	_check("stick" in _school()._lesson()[1], "the stick steers")
	await _axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_school().step = 4
	_check(not "keyboard" in _school()._lesson()[1], "the way back to the road is a button: " + _school()._lesson()[1])
	# Thrown into the grass: Back puts it on the road again
	g.car.global_position += g.circuit.direction(g.circuit.nearest_index(g.car.global_position)).cross(Vector3.UP) * 14.0
	await _wait(1.0)
	await _button(JOY_BUTTON_BACK)
	await _wait(1.0)
	var i: int = g.circuit.nearest_index(g.car.global_position)
	_check(g.car.global_position.distance_to(g.circuit.line_points()[i]) < 6.0, "Back is the way to the road")
	await _to_main()


## Over the pause menu, as a player does.
func _to_main() -> void:
	await _button(JOY_BUTTON_START)
	_check(_menu().screen == MenuSystem.View.PAUSE, "the pause menu")
	await _press("MAIN MENU")
	await _at_main()


func _at_main() -> void:
	await _until(func() -> bool: return _menu().screen == MenuSystem.View.MAIN and not _menu()._cover.visible, 30.0, "the main menu")
	_check(_school() == null, "no school any more")
	_check(not _game().racing_line.forced, "the line follows the settings")
	_check(GameSettings.mode == GameSettings.Mode.RACE and GameSettings._kept.is_empty(), "your own settings are back")


## The race that is set up now starts.
func _race() -> void:
	_menu().show_conditions()
	_menu().start_game()
	await _until(func() -> bool: return _game().race.state == Race.State.RUNNING, 90.0, "the start of the race")
	_check(_game().rivals.field.size() == GameSettings.rival_count() + 1, "%d opponents" % GameSettings.rival_count())
	_check(_school() == null, "no lessons in the race")
	var cars := {}
	for r: Racer in _game().rivals.field:
		cars[r.car] = true
	_check(cars.size() == _game().rivals.field.size(), "every car is there once")


func _game() -> Node:
	return current_scene


func _menu() -> MenuSystem:
	return current_scene.menu if current_scene and current_scene.get("menu") else null


func _school() -> DrivingSchool:
	return current_scene.school if current_scene and is_instance_valid(current_scene.get("school")) else null


func _drive() -> void:
	var d := RacingDriver.new(_game().car, _game().circuit)
	d.skill = 0.7
	_game().car.driver = d


## The button with these words, as the menu would press it.
func _press(words: String) -> void:
	for b in _menu()._list.find_children("*", "BaseButton", true, false):
		if b.is_visible_in_tree() and (b.get("text") == words or b.get("label") == words):
			b.pressed.emit()
			await process_frame
			return
	_check(false, "a button " + words)


func _button(which: JoyButton) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = which
		e.pressed = down
		Input.parse_input_event(e)
		for f in 4:
			await physics_frame


func _axis(which: JoyAxis, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = which
	e.axis_value = value
	Input.parse_input_event(e)
	for f in 4:
		await physics_frame


func _wait(seconds: float) -> void:
	for f in int(seconds * 60.0):
		await physics_frame


## Seconds of the game, not of the clock: headless it runs faster. Loading counts in real ones.
func _until(there: Callable, seconds: float, what: String) -> void:
	var from := Time.get_ticks_msec()
	var frames := 0
	while not there.call():
		await process_frame
		frames += 1
		if frames > seconds * 60.0 and Time.get_ticks_msec() - from > 20000:
			_check(false, what)
			return
	_check(true, what)


func _check(good: bool, what: String) -> void:
	print("  %s  %s" % ["ok   " if good else "WRONG", what])
	_wrong += int(not good)


func _end() -> void:
	print("SCHOOL OK, way=%s" % _way if _wrong == 0 else "SCHOOL WRONG in %d, way=%s" % [_wrong, _way])
	AudioServer.unlock()
	quit(1 if _wrong else 0)
