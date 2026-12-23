extends SceneTree
## What Ultra's sun shadows cost the graphics card, part by part, with ten cars on the grid. Needs a window:
##   godot --path . --resolution 1920x1080 -s tools/profile_shadows.gd -- look=0 [shots=<folder>]
## With shots= it also saves the picture with each soft filter, to compare them by eye.
## Each line is the picture with one thing changed from Ultra, next to Ultra itself measured just before.

const FRAMES := 60

var _game: Node
var _viewport: RID


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var look := 0
	var shots := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("look="):
			look = int(a.trim_prefix("look="))
		elif a.begins_with("shots="):
			shots = a.trim_prefix("shots=")
	GameSettings.load_all()
	GameSettings.quality = 3
	GameSettings.resolution = 100
	GameSettings.race_length = 2
	GameSettings.rivals = 3              # 9 opponents
	GameSettings.opponents = 0
	GameSettings.save_all()             # the scene reads them again; use a user folder of its own
	change_scene_to_file("res://game.tscn")
	while current_scene == null or current_scene.get("menu") == null:
		await process_frame
	_game = current_scene
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_viewport = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_viewport, true)
	_game._show_look(look)
	_game.menu.start_game()
	while _game.race.state != Race.State.LIGHTS or not _game.rivals.active():
		await physics_frame
	_game.race.process_mode = Node.PROCESS_MODE_DISABLED      # the lights stay on, so the cars stay put
	for i in 120:
		await process_frame
	var at: Atmosphere = _game.atmosphere
	if shots != "":
		DirAccess.make_dir_recursive_absolute(shots)
		for q: Array in [["high", RenderingServer.SHADOW_QUALITY_SOFT_HIGH], ["medium", RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM],
				["low", RenderingServer.SHADOW_QUALITY_SOFT_LOW]]:
			RenderingServer.directional_soft_shadow_filter_set_quality(q[1])
			for i in 150:
				await process_frame
			root.get_texture().get_image().save_png(shots.path_join("soft_%s.png" % q[0]))
		RenderingServer.directional_soft_shadow_filter_set_quality(Atmosphere._FILTERS[3])
	var sun: DirectionalLight3D = at._sun
	print("S Ultra, %s: %.1f ms" % [Atmosphere.LOOKS[look].get_file(), await _gpu()])
	var ultra: int = Atmosphere._FILTERS[3]
	await _try("soft filter high instead", func(on: bool) -> void:
		RenderingServer.directional_soft_shadow_filter_set_quality(ultra if on else RenderingServer.SHADOW_QUALITY_SOFT_HIGH))
	await _try("soft filter low instead", func(on: bool) -> void:
		RenderingServer.directional_soft_shadow_filter_set_quality(ultra if on else RenderingServer.SHADOW_QUALITY_SOFT_LOW))
	var angle := sun.light_angular_distance
	await _try("no real soft edges (blur as on High)", func(on: bool) -> void:
		sun.light_angular_distance = angle if on else 0.0
		sun.shadow_blur = 1.0 if on else 1.0 + angle * 0.8)
	await _try("no blended splits", func(on: bool) -> void: sun.directional_shadow_blend_splits = on)
	await _try("shadow map 4096", func(on: bool) -> void:
		RenderingServer.directional_shadow_atlas_set_size(8192 if on else 4096, true))
	var far := sun.directional_shadow_max_distance
	await _try("shadows to 220 m", func(on: bool) -> void: sun.directional_shadow_max_distance = far if on else 220.0)
	quit()


func _try(part: String, change: Callable) -> void:
	var full := await _gpu()
	change.call(false)
	var less := await _gpu()
	change.call(true)
	print("S %5.1f ms saved  %s   (%.1f -> %.1f)" % [full - less, part, full, less])


func _gpu() -> float:
	for i in 120:              # a changed filter compiles new shaders first
		await process_frame
	var sum := 0.0
	for i in FRAMES:
		await process_frame
		sum += RenderingServer.viewport_get_measured_render_time_gpu(_viewport)
	return sum / FRAMES
