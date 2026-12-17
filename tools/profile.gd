extends SceneTree
## Measures what each part of the picture costs the graphics card, by switching it off.
## Run it with:  CAP_SCRIPT=res://tools/profile.gd CAP_TIMEOUT=200 tools/capture.sh <folder>
## PROFILE_LOOK=0..4 picks the conditions, PROFILE_SHORT=1 only measures the full picture. Every part is compared with a full picture taken just before it.

const FRAMES := 40

var _game: Node
var _viewport: RID


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file("res://node_3d.tscn")
	while current_scene == null or current_scene.get("menu") == null:
		await process_frame
	_game = current_scene
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_MAILBOX)
	_viewport = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_viewport, true)
	GameSettings.race_length = 2
	GameSettings.rivals = 3
	_game._show_look(int(OS.get_environment("PROFILE_LOOK")))
	_game.menu.start_game()
	while _game.race.state != Race.State.LIGHTS or not _game.rivals.active():
		await physics_frame
	_game.race.process_mode = Node.PROCESS_MODE_DISABLED      # the lights stay on, so the cars stay put
	for i in 90:
		await process_frame
	await _gpu()
	await _parts()
	quit()


func _parts() -> void:
	var look: Atmosphere = _game.atmosphere
	var env := look._env
	var sun := look._sun
	var blur := look._compositor.compositor_effects
	var msaa := root.msaa_3d
	print("P full picture %.1f ms, %.2f million triangles, %d draw calls" % [await _gpu(),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1e6,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	if OS.get_environment("PROFILE_SHORT"):
		return
	await _without("contact shadows", func(on: bool) -> void: env.ssao_enabled = on)
	await _without("glow", func(on: bool) -> void: env.glow_enabled = on)
	await _without("motion blur", func(on: bool) -> void:
		look._compositor.compositor_effects = blur if on else [] as Array[CompositorEffect])
	if look.look.sun_shadows:
		await _without("sun shadow", func(on: bool) -> void: sun.shadow_enabled = on)
		await _without("4 shadow splits (2 instead)", func(on: bool) -> void:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if on else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS)
	await _without("anti-aliasing", func(on: bool) -> void: root.msaa_3d = msaa if on else Viewport.MSAA_DISABLED)
	await _without("full resolution (77 % instead)", func(on: bool) -> void: root.scaling_3d_scale = 1.0 if on else 0.77)
	await _without("full resolution (50 % instead)", func(on: bool) -> void: root.scaling_3d_scale = 1.0 if on else 0.5)
	await _without("sky picture", func(on: bool) -> void: env.background_mode = Environment.BG_SKY if on else Environment.BG_COLOR)
	await _without("HUD", func(on: bool) -> void: _game.hud.visible = on)
	await _without("your car", func(on: bool) -> void: _game.car.visible = on)
	await _without("opponents", func(on: bool) -> void:
		for r in _game.rivals.field:
			if not r.is_you():
				r.car.process_mode = Node.PROCESS_MODE_INHERIT
				r.car.position.y += 500.0 if on else -500.0)
	await _without("track", func(on: bool) -> void: _game.circuit.visible = on)
	await _without("floodlights", func(on: bool) -> void: _game.floodlights.visible = on)
	await _without("all lighting", func(on: bool) -> void:
		root.debug_draw = Viewport.DEBUG_DRAW_DISABLED if on else Viewport.DEBUG_DRAW_UNSHADED)


## `switch` gets false to take the part away and true to bring it back.
func _without(part: String, switch: Callable) -> void:
	var full := await _gpu()
	switch.call(false)
	var less := await _gpu()
	switch.call(true)
	print("P %5.1f ms  %s   (%.1f -> %.1f)" % [full - less, part, full, less])


func _gpu() -> float:
	for i in 12:                # let the change arrive, and the card settle
		await process_frame
	var sum := 0.0
	for i in FRAMES:
		await process_frame
		sum += RenderingServer.viewport_get_measured_render_time_gpu(_viewport)
	return sum / FRAMES
