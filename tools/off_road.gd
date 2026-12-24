extends SceneTree
## Lets the computer drive cars round one circuit and prints every place where two or more wheels left the road:
## the points of the racing line, the metres and the most wheels off. To check a fix of the racing line or the braking.
##   godot --headless --fixed-fps 60 --path . -s tools/off_road.gd -- track=1 look=4 cars=4,2 laps=2
## look: index into Atmosphere.LOOKS (0 dry midday, 4 rain, 5 snow). cars: numbers in GameSettings.CARS.

const PATIENCE := 60 * 900          ## steps before a car that is stuck is given up


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var look := 0
	var laps := 2
	var cars: Array[int] = [0]
	GameSettings.load_all()
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		match kv[0]:
			"track": GameSettings.track = int(kv[1])
			"look": look = int(kv[1])
			"laps": laps = int(kv[1])
			"cars":
				cars.clear()
				for c in kv[1].split(","):
					cars.append(int(c))
	GameSettings.race_length = 0
	GameSettings.rivals = 0
	GameSettings.save_all()             # the scene reads them again; use an XDG_DATA_HOME of its own
	change_scene_to_file("res://game.tscn")
	while current_scene == null or current_scene.get("net") == null or current_scene.net.car == null:
		await process_frame
	var g := current_scene
	var total := 0
	for i in cars:
		if not GameSettings.installed(i):
			continue
		GameSettings.car = i
		g._show_car(i)
		g._show_look(look)
		g.menu.start_game()
		g._to_grid()
		g.clock.best_time = -1.0
		g.race.start(0)
		var driver := RacingDriver.new(g.car, g.circuit)
		g.car.driver = driver
		var steps := 0
		var trips: Array = []            # [first point, last point, metres, most wheels off]
		var off_now := false
		var last: Vector3 = g.car.global_position
		while g.clock.lap <= laps and steps < PATIENCE:
			await physics_frame
			steps += 1
			if g.clock.lap < 1:
				continue
			var off := 0
			for w: VehicleWheel3D in g.car.wheels():
				if w.is_in_contact() and not g.car.is_on_road(w):
					off += 1
			var moved: float = g.car.global_position.distance_to(last)
			last = g.car.global_position
			if off >= 2:
				if not off_now:
					trips.append([driver.index, driver.index, 0.0, off])
				var t: Array = trips[-1]
				t[1] = driver.index
				t[2] += moved
				t[3] = maxi(t[3], off)
			off_now = off >= 2
		g.car.driver = null
		print("%s: best %.1f, %d times off" % [g.car.spec.label, g.clock.best_time, trips.size()])
		for t: Array in trips:
			print("    points %d to %d, %.0f m, %d wheels" % t)
		total += trips.size()
	print("OFF ROAD TOTAL ", total)
	quit()
