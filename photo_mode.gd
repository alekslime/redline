class_name PhotoMode
extends Node3D
## A free camera around the paused car, without the HUD, for taking pictures. Opened from the pause menu.
## Drag with the mouse or use the arrow keys to go round, W / S for closer and further, Z / X for the lens,
## Enter saves the picture in the user folder (photos/), H hides the help line. Esc goes back (menu_system.gd).
## Runs while the game is paused, so everything here moves on real time.

signal saved(path: String)

@export_group("Camera")
@export var start_distance := 6.5
@export var min_distance := 2.5
@export var max_distance := 30.0
@export var start_fov := 40.0
@export var min_fov := 12.0
@export var max_fov := 80.0
@export var turn_speed := 1.6               ## radians a second with the arrow keys
@export var mouse_turn := 0.006             ## radians per pixel dragged
@export var zoom_speed := 1.2               ## seconds of holding W or S to halve or double the distance
@export var lowest_pitch := -0.05           ## a little below the middle of the car: low shots, but not under the road
@export var highest_pitch := 1.3
@export var aim_height := 0.6               ## the point it looks at, above the car's origin
@export var smoothing := 12.0               ## higher = follows the controls more tightly (1/s)

@export_group("Saving")
@export var folder := "user://photos/"
@export var flash_seconds := 0.25

var car: Car
var circuit: Circuit                       ## keeps the camera above the ground, if set

var _cam: Camera3D
var _layer: CanvasLayer
var _help: Label
var _flash: ColorRect
var _yaw := 0.0
var _pitch := 0.18
var _distance := 6.5
var _fov := 40.0
var _shown := Vector4.ZERO                 # yaw, pitch, distance, fov as drawn, eased towards the wanted ones
var _dragging := false
var _busy := false
var _note_left := 0.0                     # seconds the "saved" line stays
const HELP := "Drag or arrows  turn      W / S  closer      Z / X  lens      Enter  save picture      H  hide this      Esc  back"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_cam = Camera3D.new()
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_cam)
	_layer = CanvasLayer.new()
	_layer.layer = 50
	_layer.visible = false
	add_child(_layer)
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_flash)
	_help = Label.new()
	_help.add_theme_font_override("font", UiStyle.font(500, false))
	_help.add_theme_font_size_override("font_size", 15)
	_help.add_theme_color_override("font_color", UiStyle.WHITE)
	_help.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	_help.add_theme_constant_override("shadow_offset_y", 1)
	_help.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_help.offset_left = 48.0
	_help.offset_top = -48.0
	_help.offset_bottom = -24.0
	_help.text = HELP
	_layer.add_child(_help)
	set_process(false)


func is_open() -> bool:
	return _layer.visible


## Starts behind the car, a little to the side, the way the chase camera looked.
func open() -> void:
	if car == null:
		return
	var back := car.global_basis.z
	_yaw = atan2(back.x, back.z) + 0.5
	_pitch = 0.18
	_distance = start_distance
	_fov = start_fov
	_shown = Vector4(_yaw, _pitch, _distance, _fov)
	_help.visible = true
	_help.text = HELP
	_note_left = 0.0
	_layer.visible = true
	_place()
	_cam.make_current()
	set_process(true)


func close() -> void:
	_layer.visible = false
	_dragging = false
	set_process(false)


func _unhandled_input(event: InputEvent) -> void:
	if not is_open():
		return
	var b := event as InputEventMouseButton
	if b:
		if b.button_index == MOUSE_BUTTON_LEFT:
			_dragging = b.pressed
		elif b.pressed and b.button_index == MOUSE_BUTTON_WHEEL_UP:
			_distance = maxf(_distance * 0.9, min_distance)
		elif b.pressed and b.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_distance = minf(_distance / 0.9, max_distance)
	var m := event as InputEventMouseMotion
	if m and _dragging:
		_yaw -= m.relative.x * mouse_turn
		_pitch = clampf(_pitch + m.relative.y * mouse_turn, lowest_pitch, highest_pitch)
	var k := event as InputEventKey
	if k and k.pressed and not k.echo:
		match k.physical_keycode:
			KEY_ENTER, KEY_KP_ENTER:
				_save()
				get_viewport().set_input_as_handled()
			KEY_H:
				_help.visible = not _help.visible


func _process(delta: float) -> void:
	var turn := Input.get_axis("ui_left", "ui_right")
	var tilt := Input.get_axis("ui_down", "ui_up")
	_yaw -= turn * turn_speed * delta
	_pitch = clampf(_pitch + tilt * turn_speed * 0.6 * delta, lowest_pitch, highest_pitch)
	var zoom := float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	_distance = clampf(_distance * pow(2.0, zoom * delta / zoom_speed), min_distance, max_distance)
	var lens := float(Input.is_physical_key_pressed(KEY_X)) - float(Input.is_physical_key_pressed(KEY_Z))
	_fov = clampf(_fov + lens * 20.0 * delta, min_fov, max_fov)
	_shown = _shown.lerp(Vector4(_yaw, _pitch, _distance, _fov), 1.0 - exp(-smoothing * delta))
	_place()
	_flash.color.a = maxf(_flash.color.a - delta / flash_seconds, 0.0)
	if _note_left > 0.0:
		_note_left -= delta
		if _note_left <= 0.0:
			_help.text = HELP


func _place() -> void:
	var aim := car.global_position + Vector3.UP * aim_height
	var dir := Vector3(sin(_shown.x) * cos(_shown.y), sin(_shown.y), cos(_shown.x) * cos(_shown.y))
	var pos := aim + dir * _shown.z
	if circuit:
		pos.y = maxf(pos.y, circuit.ground_y(pos, pos.y - 50.0) + 0.25)
	_cam.fov = _shown.w
	_cam.look_at_from_position(pos, aim)


## Saves what is on screen, without the help line, and flashes white.
func _save() -> void:
	if _busy:
		return
	_busy = true
	_help.visible = false
	_flash.color.a = 0.0
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(folder)
	var path := folder + "redline_%s.png" % Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	img.save_png(path)
	_help.visible = true
	_help.text = "Saved  " + ProjectSettings.globalize_path(path)
	_note_left = 3.0
	_flash.color.a = 0.8
	_busy = false
	saved.emit(ProjectSettings.globalize_path(path))
