extends SceneTree
## Checks that driving did not change: the computer drives four cars (rear, front and four-wheel drive, and the
## lorry) for 15 seconds on Silverstone in the dry, rain and snow, and where each ends up is compared with
## tools/physics_baseline.json (on Linux physics_baseline_linux.json). Prints PHYSICS OK or what moved, and exits with 1 when something did.
##   godot --headless --fixed-fps 60 --path . -s tools/physics_check.gd            compare
##   godot --headless --fixed-fps 60 --path . -s tools/physics_check.gd -- save    write a new baseline
## Write a new baseline only on purpose: after a change that is meant to change the driving (and then measure the
## laps again with measure_laps.gd), and then on both systems. Jolt gives the same result on the same computer; another
## may differ a little: Linux and Windows end up to 2.3 cm apart, so each has a baseline of its own.

const BASELINE := "res://tools/physics_baseline.json"
const BASELINE_LINUX := "res://tools/physics_baseline_linux.json"
const CARS: Array[int] = [0, 8, 11, 18]       ## Maserati GT3, Golf GTI, Hoonicorn, DAF
const LOOKS := {"dry": 0, "wet": 4, "snow": 5}
const STEPS := 60 * 15
const TOLERANCE := 0.001                      ## metres


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var save := "save" in OS.get_cmdline_user_args()
	var baseline := BASELINE_LINUX if OS.get_name() == "Linux" else BASELINE
	GameSettings.load_all()
	GameSettings.track = 0
	GameSettings.race_length = 0
	GameSettings.rivals = 0
	GameSettings.save_all()             # the scene reads them again; use a user folder of its own (APPDATA, XDG_DATA_HOME)
	change_scene_to_file("res://game.tscn")
	while current_scene == null or current_scene.get("net") == null or current_scene.net.car == null:
		await process_frame
	var g := current_scene
	var now := {}
	for i in CARS:
		for road: String in LOOKS:
			GameSettings.car = i
			g._show_car(i)
			g._show_look(LOOKS[road])
			g.menu.start_game()
			g._to_grid()
			g.race.start(0)
			var driver := RacingDriver.new(g.car, g.circuit)
			driver.nerve = 0.0
			g.car.driver = driver
			for s in STEPS:
				await physics_frame
			g.car.driver = null
			var p: Vector3 = g.car.global_position
			var v: Vector3 = g.car.linear_velocity
			now["%s %s" % [GameSettings.CARS[i].get_file().get_basename(), road]] = [p.x, p.y, p.z, v.length()]
	if save:
		var f := FileAccess.open(baseline, FileAccess.WRITE)
		f.store_string(JSON.stringify(now, "\t") + "\n")
		f.close()
		print("PHYSICS BASELINE SAVED, ", now.size(), " runs")
		quit()
		return
	if not FileAccess.file_exists(baseline):
		print("PHYSICS no baseline yet: run with -- save")
		quit(1)
		return
	var before: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(baseline))
	var moved := 0
	for key: String in now:
		var a: Array = now[key]
		var b: Array = before.get(key, [])
		if b.size() != 4:
			print("  %s: not in the baseline" % key)
			moved += 1
			continue
		var d := Vector3(a[0], a[1], a[2]).distance_to(Vector3(b[0], b[1], b[2]))
		if d > TOLERANCE:
			print("  %s: %.3f m from before, %.1f km/h then %.1f now" % [key, d, b[3] * 3.6, a[3] * 3.6])
			moved += 1
	print("PHYSICS OK" if moved == 0 else "PHYSICS CHANGED in %d of %d runs" % [moved, now.size()])
	quit(0 if moved == 0 else 1)
