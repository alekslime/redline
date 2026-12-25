extends SceneTree
## Takes the app icon: the Maserati GT3 in black, close and low from the front, in the dark studio of the car
## selection with its red stripes top left. Writes icon.png (the project's icon) and logo/icon.png.
## Run with a window, square:  godot --resolution 1024x1024 --path . -s tools/make_icon.gd
## Then  godot --headless --import --path .  so the game picks it up.

const CAR := 0                                   ## the Maserati GT3
const PAINT := 0                                 ## carbon black
const AT := Vector3(-1.3, 0.64, -4.05)          ## the camera, in metres from the car (forward is -z)
const LOOK := Vector3(0.38, 0.72, -0.8)          ## the point it looks at
const LENS := 38.0                               ## field of view, degrees
const STRIPES := Vector2(0.78, 0.02)             ## moves the stripes to the top left


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file("res://game.tscn")
	while current_scene == null or current_scene.get("menu") == null:
		await process_frame
	var game := current_scene
	await _frames(20)
	game._show_car(CAR)
	game._show_paint(PAINT)
	game._enter_showroom(true)
	game.menu.visible = false
	game.showroom.move_stripes(STRIPES)
	var cam := Camera3D.new()
	cam.fov = LENS
	game.add_child(cam)
	var car: Car = game.car
	cam.global_position = car.global_transform * AT
	cam.look_at(car.global_transform * LOOK)
	cam.make_current()
	await _frames(90)
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var side := mini(img.get_width(), img.get_height())          # the window may not come out quite square
	img = img.get_region(Rect2i((img.get_width() - side) / 2, (img.get_height() - side) / 2, side, side))
	var out := OS.get_cmdline_user_args()
	if not out.is_empty():                       # a trial: save it elsewhere
		img.save_png(out[0])
		quit()
		return
	var big := img.duplicate() as Image
	big.resize(512, 512, Image.INTERPOLATE_LANCZOS)
	big.save_png("res://logo/icon.png")
	var small := img.duplicate() as Image
	small.resize(256, 256, Image.INTERPOLATE_LANCZOS)
	small.save_png("res://icon.png")
	print("icon saved")
	quit()


func _frames(n: int) -> void:
	for i in n:
		await process_frame
