extends SceneTree
## Lets the computer drive two laps with every car on one circuit, dry, in the rain and in the snow, and prints the
## best ones for LapTargets.TIMES (lap_targets.gd), which the medals are made from. Takes about twenty minutes.
## Run it again when the physics or the racing line change:
##   godot --headless --fixed-fps 60 --path . -s tools/measure_laps.gd -- track=0 > laps.txt
## from=10 leaves out the cars before that number, to=12 those after it; roads=dry,wet only those weathers.
## tools/measure_all.py runs it on every core at once and writes the results into the game.

const LOOKS := {"dry": 0, "wet": 4, "snow": 5}
const LAPS := 2
const PATIENCE := 60 * 900          ## steps before a car that is stuck is given up
const LOST_AFTER := 7.0             ## seconds stuck before the car is put back on the road, as in a race (rivals.gd)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var from := 0
	var to := GameSettings.CARS.size() - 1
	var roads: Array = LOOKS.keys()
	GameSettings.load_all()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("track="):
			GameSettings.track = int(a.trim_prefix("track="))
		elif a.begins_with("from="):
			from = int(a.trim_prefix("from="))
		elif a.begins_with("to="):
			to = int(a.trim_prefix("to="))
		elif a.begins_with("roads="):
			roads = Array(a.trim_prefix("roads=").split(","))
	GameSettings.race_length = 0
	GameSettings.rivals = 0
	GameSettings.save_all()             # the scene reads them again; use an XDG_DATA_HOME of its own
	change_scene_to_file("res://game.tscn")
	while current_scene == null or current_scene.get("net") == null or current_scene.net.car == null:
		await process_frame
	var g := current_scene
	for i in range(from, to + 1):
		if not GameSettings.installed(i):
			print("not installed: ", GameSettings.CARS[i])
			continue
		var line := "\t\t\"%s\": {" % GameSettings.CARS[i].get_file().get_basename()
		for road: String in roads:
			GameSettings.car = i
			g._show_car(i)
			g._show_look(LOOKS[road])
			g.menu.start_game()
			g._to_grid()
			g.clock.best_time = -1.0
			g.race.start(0)
			var driver := RacingDriver.new(g.car, g.circuit)
			g.car.driver = driver
			var steps := 0
			var upright := 1.0
			while g.clock.lap <= LAPS and steps < PATIENCE:
				await physics_frame
				steps += 1
				upright = minf(upright, g.car.global_basis.y.y)
				# Wedged against a barrier: back on the road, as a race does it. The best of the two laps counts, so a
				# clean second lap still gives a clean time.
				if driver.lost > LOST_AFTER:
					print("put back: %s %s at %s" % [g.car.spec.label, road, g.car.global_position.round()])
					g.car.reset_state()
					g.circuit.place_car(g.car, driver.index)
					g.car.reset_physics_interpolation()
					g.car.linear_velocity = g.circuit.direction(driver.index) * 12.0
					driver.reset(0.0)
			g.car.driver = null
			line += "%s = %.1f, " % [road, g.clock.best_time]
			if upright < 0.8:
				print("LEANED %s %s %.2f" % [g.car.spec.label, road, upright])
		print(line.trim_suffix(", ") + "},")
	quit()
