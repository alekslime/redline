extends SceneTree
## Takes the pictures the project shows: the cards in the conditions menu (the circuit's `cards`) and the
## screenshots in the README (screenshots/*.jpg). Run it again when the look of the game changes:
##   CAP_SCRIPT=res://tools/make_pictures.gd CAP_MSAA=2 CAP_TIMEOUT=200 tools/capture.sh <any folder> [cards|shots]
## Without Linux: godot --path . -s tools/make_pictures.gd -- shots=cars from=15 (only the cards of the cars from number 15 on)
## CAP_TRACK=1 makes the cards and README pictures of Suzuka, 2 of Spa (the garage card stays Silverstone's).

const CARD := Vector2i(480, 270)

## [file, look, paint, point on the racing line, metres/second, camera offset from the car or a menu, field of view, hud, car (0 if left out)]
const SHOTS := [
	["midday", 0, 0, 420, 35.0, "game", 0.0, true],
	["golden_hour", 1, 6, 14, 0.0, Vector3(4.2, 0.8, -4.6), 42.0, false],
	["overcast", 2, 1, 12, 0.0, Vector3(3.6, 1.0, 5.4), 42.0, false],
	["night", 3, 0, -4, 0.0, "game", 0.0, true],
	["night_front", 3, 6, 6, 25.0, Vector3(2.6, 0.8, -6.0), 40.0, false],
	["rain", 4, 1, 12, 45.0, "game", 0.0, true],
	["rain_front", 4, 4, 30, 45.0, Vector3(-3.0, 0.9, -6.0), 40.0, false],
	["menu_main", 1, 1, -4, 0.0, "show_main", 0.0, false],
	["menu_conditions", 0, 1, -4, 0.0, "show_conditions", 0.0, false],
	["cockpit", 0, 6, 12, 50.0, "cam5", 0.0, true],
	["trackside", 0, 6, 12, 50.0, "cam6", 0.0, false],
	["zafira", 1, 3, 12, 0.0, Vector3(4.0, 1.2, -4.6), 42.0, false, 1],
	["zafira_race", 0, 4, 12, 40.0, "game", 0.0, true, 1],
	["menu_garage", 2, 6, -4, 0.0, "show_garage", 0.0, false],
	["snow", 5, 6, 150, 40.0, "game", 0.0, true],
	["snow_night", 11, 7, 30, 35.0, Vector3(-3.2, 1.0, -6.0), 42.0, false, 4],
	["menu_weather", 8, 6, -4, 0.0, "show_weather", 0.0, false],
	["menu_championship", 1, 6, -4, 0.0, "show_championship", 0.0, false],
	["menu_settings", 1, 1, -4, 0.0, "show_settings", 0.0, false],
	["menu_pause", 1, 1, 440, 30.0, "show_pause", 0.0, false],
	# Taken on the circuit their name starts with (its TrackSpec.records); the ones above on Silverstone
	["suzuka", 1, 6, 150, 0.0, Vector3(4.0, 1.0, -5.0), 42.0, false, 4],
	["suzuka_bridge", 0, 0, 420, 40.0, "game", 0.0, true],
]
const OTHER_TRACKS := ["suzuka", "spa"]

var _game: Node


func _initialize() -> void:
	GameSettings.resolution = 100        # never Auto
	_run.call_deferred()


func _run() -> void:
	var want := "cards shots"
	var only := ""
	var from := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("from="):
			from = int(a.trim_prefix("from="))
		elif a.begins_with("shots="):
			want = a.trim_prefix("shots=")
			if want != "cards" and want != "shots" and want != "cars":
				only = want
	change_scene_to_file("res://game.tscn")
	while current_scene == null or current_scene.get("menu") == null:
		await process_frame
	_game = current_scene
	GameSettings.race_length = 0        # no waiting at the start lights
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_MAILBOX)    # see capture.gd
	if want == "cars":
		await _car_cards(from)
		quit()
		return
	if "cards" in want:
		for i in GameSettings.LOOK_NAMES.size():
			var img := await _take(["", i, 0, -4, 0.0, Vector3(-2.2, 1.5, 6.4), 60.0, false])
			var tall := roundi(img.get_width() * float(CARD.y) / CARD.x)     # a window with borders is not quite 16:9
			if tall < img.get_height():
				img = img.get_region(Rect2i(0, (img.get_height() - tall) / 2, img.get_width(), tall))
			img.resize(CARD.x, CARD.y, Image.INTERPOLATE_LANCZOS)
			img.save_webp(_game.circuit.spec.cards % i, true, 0.9)
		if GameSettings.track != 0:
			quit()
			return
		await _car_cards()
	if not want == "cards":
		for s in SHOTS:
			if (only == "" or s[0] in only.split(",")) and _taken_here(s[0]):
				(await _take(s)).save_jpg("res://screenshots/%s.jpg" % s[0], 0.92)
				print("PICTURE ", s[0])
	quit()


## Whether a picture is taken on the circuit that is loaded.
func _taken_here(file: String) -> bool:
	var records: String = _game.circuit.spec.records
	if records in OTHER_TRACKS:
		return file == records or file.begins_with(records + "_")
	for t: String in OTHER_TRACKS:
		if file == t or file.begins_with(t + "_"):
			return false
	return true


## Every car in every colour on the stage of the showroom, for the cards of the car selection.
func _car_cards(from := 0) -> void:
	DirAccess.make_dir_recursive_absolute("res://ui/cars")
	_game.menu.show_main()
	var cam := Camera3D.new()
	cam.fov = 20.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_game.add_child(cam)
	for i in range(from, GameSettings.CARS.size()):
		if not GameSettings.installed(i):
			continue
		_game._show_car(i)
		var spec: CarSpec = _game.car.spec
		var paints := GameSettings.colours(spec)
		_game._enter_showroom(false)
		_game._enter_showroom(true)
		_game.showroom.show_stripes(false)       # clean black behind the small pictures
		_game.menu.visible = false
		var last := paints.size() - 1
		for p in paints.size():
			if p == GameSettings.LIVERY and spec.own_paints.is_empty() and not spec.has_livery:
				continue
			_game._show_paint(p)
			var mid: Vector3 = _game.car.global_position
			var far := maxf(1.0, spec.half_size().y / 2.9)        # a bus or a lorry only fits from further away
			for ring in spec.body_rings:
				far = maxf(far, ring.x / 1.45)
			# Inside the curtain, with a wider lens where that is not far enough
			var away := Vector3(-4.9, 1.35, -6.4)
			var room: float = _game.showroom.radius * _game.showroom.global_basis.x.length() - 0.8
			var back := minf(far, room / away.length())
			cam.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(10.0)) * far / back))
			cam.global_position = _game.car.global_transform * (away * back)
			mid.y = _game.showroom.global_position.y + 0.62 * far
			cam.look_at(mid)
			cam.make_current()
			await _frames(45)
			var img := root.get_texture().get_image()
			img.resize(CARD.x, CARD.y, Image.INTERPOLATE_LANCZOS)
			img.save_webp(GaragePanel.picture_path(i, p), true, 0.9)
			if p == last:
				img.save_webp(GaragePanel.picture_path(i), true, 0.9)
			print("CARD ", i, " ", p)
	_game.showroom.show_stripes(true)
	_game._enter_showroom(false)
	cam.queue_free()
	_game.menu.visible = true


func _take(s: Array) -> Image:
	GameSettings.look = s[1]
	var which: int = s[8] if s.size() > 8 else 0
	GameSettings.car = which
	GameSettings.paints[which] = s[2]
	_game._show_car(which)
	_game._show_look(s[1])
	_game._show_paint(s[2])
	_game.menu.start_game()
	_game.circuit.place_car(_game.car, s[3])
	var is_cam: bool = s[5] is String and s[5].begins_with("cam")
	_game.cam.set_mode(int(s[5].trim_prefix("cam")) if is_cam else 0)
	_game.cam.snap_to_target()
	await _frames(70)
	var car: Car = _game.car
	if s[4] > 0.0:
		car.linear_velocity = -car.global_basis.z * float(s[4])
		_game.cam.snap_to_target()
	var cam: Camera3D = null
	if s[5] is Vector3:
		cam = Camera3D.new()
		cam.fov = s[6]
		cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_game.add_child(cam)
		cam.make_current()
	for i in 40:
		await process_frame
		if cam:
			# Rides along, so the motion blur shows the road moving and not the car
			var xf := car.get_global_transform_interpolated()
			cam.global_position = xf * (s[5] as Vector3)
			cam.look_at(xf * Vector3(0.0, 0.45, 0.0))
	if s[5] is String and s[5].begins_with("show_"):
		if s[5] != "show_pause":
			_game.menu.show_main()
		_game.menu.call(s[5])
		await _frames(120)
	_game.hud.visible = s[7]
	await _frames(2)
	var img := root.get_texture().get_image()
	if cam:
		_game.cam.make_current()
		cam.queue_free()
	return img


func _frames(n: int) -> void:
	for i in n:
		await process_frame
