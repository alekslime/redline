class_name ChaseCamera
extends Camera3D
## Racing chase camera. Press C to cycle: chase -> far chase -> hood.
## - Swings toward the direction you're actually travelling, so drifts look dramatic
## - Pulls back and widens FOV with speed
## - Looks slightly ahead of the car at speed

enum Mode { CHASE, FAR, HOOD }

@export var target: Car
@export var mode: Mode = Mode.CHASE

@export_group("Chase")
@export var distance_near := 4.4               ## distance behind car at standstill
@export var distance_far := 6.4                ## distance behind car at full speed
@export var height := 1.8
@export var look_height := 0.9
@export var look_ahead := 3.0                 ## metres to look ahead at full speed
@export var heading_speed := 3.0              ## how fast the camera swings behind the car
@export_range(0.0, 1.0) var drift_follow := 0.5   ## 0 = follows car nose, 1 = follows travel direction
@export var height_smooth := 6.0

@export_group("FOV")
@export var fov_min := 68.0
@export var fov_max := 92.0
@export var fov_full_speed := 70.0            ## m/s

@export_group("Hood")
@export var hood_offset := Vector3(0.0, 1.0, -0.4)   ## position in car space; tweak to sit in the cockpit

var _heading := Vector3.FORWARD
var _snap := true


func _ready() -> void:
	_ensure_input()
	near = 0.05
	fov = fov_min
	if target:
		_heading = _flat_forward()


func _physics_process(delta: float) -> void:
	if target == null:
		return

	if Input.is_action_just_pressed("change_camera"):
		mode = ((mode + 1) % 3) as Mode
		_snap = true

	var speed := target.linear_velocity.length()
	var t := clampf(speed / fov_full_speed, 0.0, 1.0)
	fov = lerpf(fov, lerpf(fov_min, fov_max, t), 1.0 - exp(-4.0 * delta))

	# --- Hood / cockpit view: locked to the car ---
	if mode == Mode.HOOD:
		global_transform = target.global_transform * Transform3D(Basis.IDENTITY, hood_offset)
		_land()
		return

	# --- Heading: blend car nose with travel direction ---
	var fwd := _flat_forward()
	var want := fwd
	var vel := target.linear_velocity
	vel.y = 0.0
	if vel.length() > 6.0 and vel.normalized().dot(fwd) > 0.3:
		want = fwd.slerp(vel.normalized(), drift_follow)
	if _snap:
		_heading = want
	else:
		_heading = _heading.slerp(want, 1.0 - exp(-heading_speed * delta))
	_heading = _heading.normalized()

	# --- Position ---
	var far_view := mode == Mode.FAR
	var dist := lerpf(distance_near, distance_far, t) * (1.35 if far_view else 1.0)
	var h := height * (1.6 if far_view else 1.0)
	var pos := target.global_position - _heading * dist + Vector3.UP * h
	if not _snap:
		pos.y = lerpf(global_position.y, pos.y, 1.0 - exp(-height_smooth * delta))
	global_position = pos

	var look := target.global_position + Vector3.UP * look_height + _heading * look_ahead * t
	look_at(look)
	_land()


## After a jump (new view, car put back) the engine must not glide the camera to the new place.
func _land() -> void:
	if _snap:
		reset_physics_interpolation()
	_snap = false


## Jumps straight to the right place behind the car. Needed at load: the menu pauses the game
## before the first physics frame, which would leave the camera at the world origin, under the road.
func snap_to_target() -> void:
	_snap = true
	_physics_process(0.0)


func _flat_forward() -> Vector3:
	var f := -target.global_transform.basis.z
	f.y = 0.0
	if f.length() < 0.01:
		return _heading
	return f.normalized()


func _ensure_input() -> void:
	if InputMap.has_action("change_camera"):
		return
	InputMap.add_action("change_camera")
	var e := InputEventKey.new()
	e.physical_keycode = KEY_C
	InputMap.action_add_event("change_camera", e)
