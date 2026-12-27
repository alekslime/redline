extends SceneTree
## Takes screenshots of the real game, so visual work can be checked without driving by hand.
## See tools/capture.sh. Not used by the game itself.
##
## Arguments after "--":  out=<folder>  shots=<name,name,...>  (default: all)

## name -> [point on the racing line, metres/second, camera: "game", a menu to open ("show_..."), or an offset from the car]
const SHOTS := {
	"menu": [-4, 0.0, "show_main"],
	"conditions": [-4, 0.0, "show_conditions"],
	"garage": [-4, 0.0, "show_garage"],
	"settings": [-4, 0.0, "show_settings"],
	"pause": [-4, 0.0, "show_pause"],
	"grid": [-4, 0.0, "game"],
	"speed": [150, 55.0, "game"],
	"corner": [420, 35.0, "game"],
	"far_side": [800, 50.0, "game"],
	"car_front": [-4, 0.0, Vector3(3.2, 1.1, -4.6)],
	"car_rear": [-4, 0.0, Vector3(-3.0, 1.3, 4.8)],
	"car_side": [-4, 0.0, Vector3(6.0, 1.0, 0.0)],
	"kerb": [420, 0.0, Vector3(5.0, 2.2, 7.0)],
	"overview": [420, 0.0, Vector3(60.0, 45.0, 80.0)],
	"wheels_fast": [150, 45.0, Vector3(4.2, 0.7, 0.3)],       # moving: the camera rides along with the car
	"wheels_fast_rear": [150, 45.0, Vector3(-3.6, 0.9, 3.4)],
}

var _out := "user://"
var _want: PackedStringArray = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			_out = a.trim_prefix("out=")
		elif a.begins_with("shots="):
			_want = a.trim_prefix("shots=").split(",")
	if _want.is_empty():
		_want = PackedStringArray(SHOTS.keys())
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file("res://game.tscn")
	while current_scene == null or current_scene.get("menu") == null:
		await process_frame
	var game := current_scene
	GameSettings.race_length = 0        # no waiting at the start lights
	# Wayland has no "off"; normal VSync can wait forever for a compositor without a real screen
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_MAILBOX)
	await _frames(30)
	for shot in _want:
		await _take(game, shot)
	print("primitives %d, draw calls %d, video memory %d MB" % [
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	quit()


func _take(game: Node, shot: String) -> void:
	if not SHOTS.has(shot):
		push_error("capture: no shot called " + shot)
		return
	var setup: Array = SHOTS[shot]
	if setup[2] is String and setup[2].begins_with("show_"):
		game.menu.start_game()
		game.clock.restart()
		await _frames(60)
		game.menu.call(setup[2])
		await _frames(90)    # the camera glides to its place
		_save(shot)
		return
	game.menu.start_game()
	var car: Car = game.car
	game.circuit.place_car(car, setup[0])
	await _frames(40)    # let the suspension settle
	if setup[1] > 0.0:
		car.linear_velocity = -car.global_transform.basis.z * float(setup[1])
		game.cam._snap = true
		var started := Time.get_ticks_usec()
		await _frames(45)
		print("%s: %.1f ms per frame" % [shot, (Time.get_ticks_usec() - started) / 45000.0])
	if setup[2] is Vector3:
		var cam := Camera3D.new()
		cam.fov = 45.0
		cam.far = 4000.0
		game.add_child(cam)
		cam.global_position = car.global_transform * (setup[2] as Vector3)
		cam.look_at(car.global_position + Vector3.UP * 0.2)
		if setup[1] > 0.0:
			cam.reparent(car)
		cam.make_current()
		await _frames(4 if setup[1] > 0.0 else 20)
		_save(shot)
		cam.queue_free()
		game.cam.make_current()
	else:
		_save(shot)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _save(shot: String) -> void:
	var path := _out.path_join(shot + ".png")
	root.get_texture().get_image().save_png(path)
	print("saved %s at %.1f s" % [path, Time.get_ticks_msec() / 1000.0])
