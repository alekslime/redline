extends SceneTree
## How long the first race against all cars takes to load, from pressing start until the lights. Needs a window,
## and a user folder of its own each time so the shader cache starts empty (APPDATA, XDG_DATA_HOME):
##   godot --path . --resolution 1280x720 -s tools/grid_time.gd [-- models=first] [-- wait=20]
## models=first loads every car model before the clock starts, to tell the models' share from the rest.
## wait=20 leaves the main menu open for 20 seconds first, as a player would, so anything done there counts.
## press=1 presses a key in the menu every second meanwhile, like somebody looking through it.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var wait := 0.0
	for a in args:
		if a.begins_with("wait="):
			wait = float(a.trim_prefix("wait="))
	GameSettings.load_all()
	GameSettings.track = 0
	GameSettings.race_length = 2
	GameSettings.rivals = 3              # 9 opponents
	GameSettings.opponents = 2           # all cars
	GameSettings.save_all()
	change_scene_to_file("res://game.tscn")
	while current_scene == null or current_scene.get("menu") == null:
		await process_frame
	var g := current_scene
	CarParts.warm_up(GameSettings.opponent_cars(load(GameSettings.CARS[GameSettings.car])))    # the game skips it for tools
	for i in 30:
		await process_frame
	if "models=first" in args:
		for i in GameSettings.CARS.size():
			if GameSettings.installed(i):
				load((load(GameSettings.CARS[i]) as CarSpec).model_path)
	var until := Time.get_ticks_msec() + int(wait * 1000.0)
	var menu_worst := 0
	var menu_slow := 0
	var before := Time.get_ticks_msec()
	var press := "press=1" in args
	var next_press := 0
	while Time.get_ticks_msec() < until:
		if press and Time.get_ticks_msec() > next_press:
			next_press = Time.get_ticks_msec() + 1000
			var k := InputEventKey.new()
			k.physical_keycode = KEY_SHIFT        # nothing in the menus answers to it
			k.pressed = true
			Input.parse_input_event(k)
			k = k.duplicate()
			k.pressed = false
			Input.parse_input_event(k)
		await process_frame
		var gap := Time.get_ticks_msec() - before
		before += gap
		menu_worst = maxi(menu_worst, gap)
		menu_slow += 1 if gap > 50 else 0
	if wait > 0.0:
		print("G menu open %.0f s: longest frame %d ms, %d frames slower than 50 ms" % [wait, menu_worst, menu_slow])
	var t0 := Time.get_ticks_msec()
	var worst := 0.0
	var last := t0
	g.menu.start_game()
	while g.race.state != Race.State.LIGHTS or not g.rivals.active():
		await process_frame
		var now := Time.get_ticks_msec()
		worst = maxf(worst, now - last)
		last = now
	var loaded := (Time.get_ticks_msec() - t0) / 1000.0
	# The first frames with every car in view compile what was not compiled yet
	var t1 := Time.get_ticks_msec()
	var slow := 0
	for i in 180:
		await process_frame
		var now := Time.get_ticks_msec()
		if now - last > 50:
			slow += 1
		worst = maxf(worst, now - last)
		last = now
	print("G loading %.1f s, then 180 frames in %.1f s (%d slower than 50 ms), longest frame %.0f ms" % [loaded,
			(Time.get_ticks_msec() - t1) / 1000.0, slow, worst])
	CarParts.stop()                  # Godot crashes when it shuts down under the warm-up
	while CarParts.busy():
		await process_frame
	quit()
