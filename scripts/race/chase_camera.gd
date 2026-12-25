class_name ChaseCamera
extends Camera3D
## All driving cameras. Press C to cycle, hold B to look back. The choice is saved.
## - Chase views turn with the car, and swing toward the direction you travel only in a slide, so drifts look dramatic
## - They fall back under power, close in under braking, and lean a little into corners
## - Cinematic films the car like television, from beside the road, the air and other cars (film_director.gd)

signal view_changed(label: String)

enum Mode { CHASE, CLOSE, FAR, ROOF, BONNET, COCKPIT, CINEMATIC }
const NAMES: Array[String] = ["Chase", "Close", "Far", "Roof", "Bonnet", "Cockpit", "Cinematic"]

@export var target: Car
@export var circuit: Circuit                   ## needed for Cinematic; without it that view is skipped
@export var mode: Mode = Mode.CHASE

@export_group("Chase")
## x = metres behind the car standing still, y = at full speed, z = height
@export var chase := Vector3(4.7, 5.9, 1.55)
@export var close := Vector3(3.5, 4.3, 1.15)
@export var far_back := Vector3(6.8, 8.6, 2.6)
@export var look_height := 0.85
@export var look_ahead := 4.0                 ## metres to look ahead at full speed
@export var heading_speed := 4.2              ## how fast the camera swings behind the car
@export_range(0.0, 1.0) var turn_with := 0.6      ## share of the car's turning the camera makes at once; the rest it catches up
@export var yaw_smooth := 5.0                 ## how quickly that follows a change in the car's turning (1/s)
@export_range(0.0, 1.0) var drift_follow := 0.5   ## in a slide: 0 = follows car nose, 1 = follows travel direction
@export var slide_from := 6.0                 ## degrees between nose and travel where a slide starts to count
@export var slide_full := 20.0                ## and where it counts fully
@export var height_smooth := 7.0

@export_group("Weight")
@export var g_distance := 0.035               ## metres the camera falls back per m/s² of acceleration
@export var corner_look := 0.45               ## metres the view shifts into a corner, per g
@export var corner_lean := 0.8                ## degrees of roll per g
@export var shake := 0.010                    ## metres of trembling at full speed (0 = off)

@export_group("FOV")
@export var fov_min := 60.0
@export var fov_max := 82.0
@export var fov_full_speed := 75.0            ## m/s

@export_group("On the car")
## Where these cameras sit belongs to the car: see car_spec.gd.
@export var cockpit_fov := 64.0
var fov_scale := 1.0                           ## the view upwards is this much wider (split screen sets it for its halves)

var travel := Vector3.ZERO        ## how fast the camera itself moves, for what is heard from it (hearing.gd)
var cuts := 0                     ## goes up whenever the picture jumps to another place

var _heading := Vector3.FORWARD
var _snap := true
var _speed_was := Vector3.ZERO
var _g := Vector3.ZERO            # smoothed acceleration: x right, z forward (m/s²)
var _side_g := 0.0                # the sideways part smoothed again, as keys steer in jerks
var _yaw_rate := 0.0              # the car's turning, smoothed, so the camera does not copy every twitch of a key
var _time := 0.0
var _film := FilmDirector.new(self)
var _was := Vector3.ZERO


func _ready() -> void:
	_ensure_input()
	near = 0.05
	fov = fov_min
	if target:
		_heading = _flat_forward()


## The director went to another camera.
func jump() -> void:
	_snap = true


func set_mode(m: int) -> void:
	mode = clampi(m, 0, Mode.size() - 1) as Mode
	if mode == Mode.CINEMATIC and circuit == null:
		mode = Mode.CHASE
	_film.cut()
	_snap = true


func _physics_process(delta: float) -> void:
	if target == null:
		return
	if Input.is_action_just_pressed(GameSettings.action("change_camera", target.player)):
		set_mode((mode + 1) % Mode.size())
		view_changed.emit(NAMES[mode])
	if Input.is_action_just_pressed(_look_back()) or Input.is_action_just_released(_look_back()):
		_snap = true
		if mode == Mode.CINEMATIC and Input.is_action_just_pressed(_look_back()):
			_film.cut()                  # there is no looking back here: the key asks for another shot
	_time += delta
	_feel_weight(delta)

	var back := Input.is_action_pressed(_look_back())
	match mode:
		Mode.CINEMATIC:
			_film.film(delta)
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
	_land(delta)
	target.set_cabin_detail(mode in [Mode.ROOF, Mode.BONNET, Mode.COCKPIT])


## What the driver would feel. Moves the chase views, so the car seems to have weight.
func _feel_weight(delta: float) -> void:
	var v := target.linear_velocity
	if _snap or delta <= 0.0:
		_g = Vector3.ZERO
		_side_g = 0.0
		_yaw_rate = 0.0
	else:
		var a := ((v - _speed_was) / delta) * target.global_basis
		a = a.clamp(Vector3.ONE * -30.0, Vector3.ONE * 30.0)      # a crash must not throw the camera
		_g = _g.lerp(a, 1.0 - exp(-4.0 * delta))
		_side_g = lerpf(_side_g, _g.x, 1.0 - exp(-1.5 * delta))
		_yaw_rate = lerpf(_yaw_rate, target.angular_velocity.y, 1.0 - exp(-yaw_smooth * delta))
	_speed_was = v


func _chase(view: Vector3, back: bool, delta: float) -> void:
	var v := target.linear_velocity
	var t := clampf(v.length() / fov_full_speed, 0.0, 1.0)
	var want_fov := lerpf(fov_min, fov_max, t)
	want_fov = _scaled(want_fov)
	fov = want_fov if _snap else lerpf(fov, want_fov, 1.0 - exp(-4.0 * delta))

	# Behind the nose; toward the direction of travel only in a slide, not in every bend
	var fwd := _flat_forward()
	var want := fwd
	v.y = 0.0
	if v.length() > 6.0 and v.normalized().dot(fwd) > 0.3:
		var slide := smoothstep(deg_to_rad(slide_from), deg_to_rad(slide_full), fwd.angle_to(v.normalized()))
		want = fwd.slerp(v.normalized(), drift_follow * slide)
	if not _snap and target.tumbling <= 0.0:
		# Turns with the car at once, so a bend at speed does not show its side; the rest follows smoothly.
		# Not while it rolls over: then the camera stays calm and lets it tumble
		_heading = _heading.rotated(Vector3.UP, _yaw_rate * turn_with * delta)
	_heading = want if _snap else _heading.slerp(want, 1.0 - exp(-heading_speed * delta))
	_heading = _heading.normalized()
	var dir := -_heading if back else _heading
	var right := dir.cross(Vector3.UP)

	var dist := lerpf(view.x, view.y, t) - _g.z * g_distance + target.spec.chase_back
	var pos := target.global_position - dir * dist + Vector3.UP * (view.z + target.spec.chase_lift)
	if not _snap:
		pos.y = lerpf(global_position.y, pos.y, 1.0 - exp(-height_smooth * delta))
	pos = keep_clear(target.global_position + Vector3.UP * 0.9, pos)
	var tremble := shake * t * t
	pos += right * sin(_time * 47.0) * tremble * 0.6 + Vector3.UP * sin(_time * 61.0 + sin(_time * 23.0)) * tremble
	global_position = pos

	var corner := 0.0 if back else clampf(_side_g / 9.8, -2.0, 2.0)
	look_at(target.global_position + Vector3.UP * (look_height + target.spec.chase_lift) + dir * look_ahead * t + right * corner * corner_look * t)
	rotate_object_local(Vector3.FORWARD, deg_to_rad(corner * corner_lean))


## A wall between car and camera would fill the screen, so the camera moves in front of it.
func keep_clear(from: Vector3, to: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [target.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return to if hit.is_empty() else (hit.position as Vector3).lerp(from, 0.12)


## Fixed to the car body.
## A field of view (degrees, upwards) for the shape of picture this camera fills.
func _scaled(f: float) -> float:
	return f if fov_scale == 1.0 else rad_to_deg(2.0 * atan(tan(deg_to_rad(f) * 0.5) * fov_scale))


func _ride(offset: Vector3, tilt: float, view_fov: float, back: bool) -> void:
	fov = _scaled(view_fov)
	var turn := Basis(Vector3.UP, PI if back else 0.0) * Basis(Vector3.RIGHT, deg_to_rad(tilt))
	global_transform = target.global_transform * target.motion.lean * Transform3D(turn, offset)     # fixed to the body, which leans


func sees(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [target.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## After a jump (new view, car put back) the engine must not glide the camera to the new place.
func _land(delta: float) -> void:
	if _snap or delta <= 0.0:
		reset_physics_interpolation()
		cuts += 1
		travel = Vector3.ZERO
		# Off and on again makes it forget where it was, or the jump would count as speed
		doppler_tracking = Camera3D.DOPPLER_TRACKING_DISABLED
		doppler_tracking = Camera3D.DOPPLER_TRACKING_PHYSICS_STEP
	else:
		travel = (global_position - _was) / delta
	_was = global_position
	_snap = false


## Jumps straight to the right place behind the car. Needed at load: the menu pauses the game
## before the first physics frame, which would leave the camera at the world origin, under the road.
func snap_to_target() -> void:
	_snap = true
	_film.cut()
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
