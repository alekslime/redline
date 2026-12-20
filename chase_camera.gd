class_name ChaseCamera
extends Camera3D
## All driving cameras. Press C to cycle, hold B to look back. The choice is saved.
## - Chase views swing toward the direction you travel, so drifts look dramatic
## - They fall back under power, close in under braking, and lean a little into corners
## - Trackside films the car from fixed spots along the circuit, like television

signal view_changed(label: String)

enum Mode { CHASE, CLOSE, FAR, ROOF, BONNET, COCKPIT, TRACKSIDE }
const NAMES: Array[String] = ["Chase", "Close", "Far", "Roof", "Bonnet", "Cockpit", "Trackside"]

@export var target: Car
@export var circuit: Circuit                   ## needed for Trackside; without it that view is skipped
@export var mode: Mode = Mode.CHASE

@export_group("Chase")
## x = metres behind the car standing still, y = at full speed, z = height
@export var chase := Vector3(4.7, 5.9, 1.55)
@export var close := Vector3(3.5, 4.3, 1.15)
@export var far_back := Vector3(6.8, 8.6, 2.6)
@export var look_height := 0.85
@export var look_ahead := 4.0                 ## metres to look ahead at full speed
@export var heading_speed := 4.2              ## how fast the camera swings behind the car
@export_range(0.0, 1.0) var drift_follow := 0.5   ## 0 = follows car nose, 1 = follows travel direction
@export var height_smooth := 7.0

@export_group("Weight")
@export var g_distance := 0.035               ## metres the camera falls back per m/s² of acceleration
@export var corner_look := 1.1                ## metres the view shifts into a corner, per g
@export var corner_lean := 1.3                ## degrees of roll per g
@export var shake := 0.010                    ## metres of trembling at full speed (0 = off)

@export_group("FOV")
@export var fov_min := 60.0
@export var fov_max := 82.0
@export var fov_full_speed := 75.0            ## m/s

@export_group("On the car")
## Where these cameras sit belongs to the car: see car_spec.gd.
@export var cockpit_fov := 64.0

@export_group("Trackside")
@export var tv_ahead := 75.0                  ## metres in front of the car where the next camera stands
@export var tv_side := 8.5                   ## metres from the racing line
@export var tv_height := 5.0
@export var tv_leave := 85.0                  ## metres past the camera before it cuts to the next
@export var tv_framing := 6.5                 ## metres of scene around the car; smaller = tighter zoom

var _heading := Vector3.FORWARD
var _snap := true
var _speed_was := Vector3.ZERO
var _g := Vector3.ZERO            # smoothed acceleration: x right, z forward (m/s²)
var _time := 0.0
var _tv_pos := Vector3.ZERO
var _tv_ready := false
var _tv_hidden := 0.0             # seconds the car has been out of sight
var _tv_side_sign := 1.0


func _ready() -> void:
	_ensure_input()
	near = 0.05
	fov = fov_min
	if target:
		_heading = _flat_forward()


func set_mode(m: int) -> void:
	mode = clampi(m, 0, Mode.size() - 1) as Mode
	if mode == Mode.TRACKSIDE and circuit == null:
		mode = Mode.CHASE
	_tv_ready = false
	_snap = true


func _physics_process(delta: float) -> void:
	if target == null:
		return
	if Input.is_action_just_pressed(GameSettings.action("change_camera", target.player)):
		set_mode((mode + 1) % Mode.size())
		view_changed.emit(NAMES[mode])
	if Input.is_action_just_pressed(_look_back()) or Input.is_action_just_released(_look_back()):
		_snap = true
	_time += delta
	_feel_weight(delta)

	var back := Input.is_action_pressed(_look_back())
	match mode:
		Mode.TRACKSIDE:
			_film_trackside(delta)
		Mode.ROOF:
			_ride(target.spec.roof_offset, 0.0, 70.0, back)
		Mode.BONNET:
			_ride(target.spec.bonnet_offset, 0.0, 68.0, back)
		Mode.COCKPIT:
			_ride(target.spec.cockpit_offset, target.spec.cockpit_tilt, cockpit_fov, back)
		Mode.CLOSE:
			_chase(close, back, delta)
		Mode.FAR:
			_chase(far_back, back, delta)
		_:
			_chase(chase, back, delta)
	_land()
	target.set_cabin_detail(mode in [Mode.ROOF, Mode.BONNET, Mode.COCKPIT])


## What the driver would feel. Moves the chase views, so the car seems to have weight.
func _feel_weight(delta: float) -> void:
	var v := target.linear_velocity
	if _snap or delta <= 0.0:
		_g = Vector3.ZERO
	else:
		var a := ((v - _speed_was) / delta) * target.global_basis
		a = a.clamp(Vector3.ONE * -30.0, Vector3.ONE * 30.0)      # a crash must not throw the camera
		_g = _g.lerp(a, 1.0 - exp(-4.0 * delta))
	_speed_was = v


func _chase(view: Vector3, back: bool, delta: float) -> void:
	var v := target.linear_velocity
	var t := clampf(v.length() / fov_full_speed, 0.0, 1.0)
	var want_fov := lerpf(fov_min, fov_max, t)
	fov = want_fov if _snap else lerpf(fov, want_fov, 1.0 - exp(-4.0 * delta))

	# Blend car nose with travel direction
	var fwd := _flat_forward()
	var want := fwd
	v.y = 0.0
	if v.length() > 6.0 and v.normalized().dot(fwd) > 0.3:
		want = fwd.slerp(v.normalized(), drift_follow)
	_heading = want if _snap else _heading.slerp(want, 1.0 - exp(-heading_speed * delta))
	_heading = _heading.normalized()
	var dir := -_heading if back else _heading
	var right := dir.cross(Vector3.UP)

	var dist := lerpf(view.x, view.y, t) - _g.z * g_distance + target.spec.chase_back
	var pos := target.global_position - dir * dist + Vector3.UP * (view.z + target.spec.chase_lift)
	if not _snap:
		pos.y = lerpf(global_position.y, pos.y, 1.0 - exp(-height_smooth * delta))
	pos = _keep_clear(target.global_position + Vector3.UP * 0.9, pos)
	var tremble := shake * t * t
	pos += right * sin(_time * 47.0) * tremble * 0.6 + Vector3.UP * sin(_time * 61.0 + sin(_time * 23.0)) * tremble
	global_position = pos

	var corner := 0.0 if back else clampf(_g.x / 9.8, -2.5, 2.5)
	look_at(target.global_position + Vector3.UP * (look_height + target.spec.chase_lift) + dir * look_ahead * t + right * corner * corner_look * t)
	rotate_object_local(Vector3.FORWARD, deg_to_rad(corner * corner_lean))


## A wall between car and camera would fill the screen, so the camera moves in front of it.
func _keep_clear(from: Vector3, to: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [target.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return to if hit.is_empty() else (hit.position as Vector3).lerp(from, 0.12)


## Fixed to the car body.
func _ride(offset: Vector3, tilt: float, view_fov: float, back: bool) -> void:
	fov = view_fov
	var turn := Basis(Vector3.UP, PI if back else 0.0) * Basis(Vector3.RIGHT, deg_to_rad(tilt))
	global_transform = target.global_transform * target.motion.lean * Transform3D(turn, offset)     # fixed to the body, which leans


func _film_trackside(delta: float) -> void:
	var aim := target.global_position + Vector3.UP * 0.6
	var away := aim - _tv_pos
	var leaving := away.dot(target.linear_velocity) > 0.0 and away.length() > tv_leave
	_tv_hidden = 0.0 if _tv_ready and _sees(_tv_pos, aim) else _tv_hidden + delta
	if not _tv_ready or leaving or _tv_hidden > 0.5 or away.length() > tv_ahead * 2.5:
		_place_tv(aim)
		_snap = true
		away = aim - _tv_pos
	global_position = _tv_pos
	var gap := away.length()
	look_at(aim + target.linear_velocity * 0.04)
	# Zooms with distance, so the car keeps about the same size
	var want := clampf(rad_to_deg(2.0 * atan(tv_framing * 0.5 / maxf(gap, 1.0))), 7.0, 62.0)
	fov = want if _snap else lerpf(fov, want, 1.0 - exp(-5.0 * delta))


## Tries a few spots beside the road ahead and takes the first that can see the car.
func _place_tv(aim: Vector3) -> void:
	_tv_ready = true
	_tv_hidden = 0.0
	_tv_side_sign = -_tv_side_sign
	for ahead in [tv_ahead, tv_ahead * 0.6, tv_ahead * 0.3]:
		for side in [_tv_side_sign, -_tv_side_sign]:
			for out in [1.0, 0.6]:
				_tv_pos = circuit.beside_road(target.global_position, ahead, side * tv_side * out) + Vector3.UP * tv_height
				if _sees(_tv_pos, aim):
					return
	_tv_pos = target.global_position + Vector3(6.0, 4.0, 6.0)


func _sees(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [target.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## After a jump (new view, car put back) the engine must not glide the camera to the new place.
func _land() -> void:
	if _snap:
		reset_physics_interpolation()
	_snap = false


## Jumps straight to the right place behind the car. Needed at load: the menu pauses the game
## before the first physics frame, which would leave the camera at the world origin, under the road.
func snap_to_target() -> void:
	_snap = true
	_tv_ready = false
	_physics_process(0.0)


func _flat_forward() -> Vector3:
	var f := -target.global_transform.basis.z
	f.y = 0.0
	if f.length() < 0.01:
		return _heading
	return f.normalized()


func _look_back() -> String:
	return GameSettings.action("look_back", target.player)


func _ensure_input() -> void:
	for a in [["change_camera", KEY_C], ["look_back", KEY_B]]:
		if InputMap.has_action(a[0]):
			continue
		InputMap.add_action(a[0])
		var e := InputEventKey.new()
		e.physical_keycode = a[1]
		InputMap.action_add_event(a[0], e)
