class_name FilmDirector
extends RefCounted
## Films the car like a television broadcast, for the Cinematic camera (chase_camera.gd). It cuts between cameras
## beside the road, which the car rushes past, and cameras that travel with it, never twice the same in a row.
## Which ones it picks depends on the road ahead: long lenses and cranes for corners, low and fast ones for straights.

enum Shot { TRIPOD, KERB, CRANE, RAIL, HELICOPTER, CAR_TO_CAR, ORBIT, WHEEL }

const BESIDE_ROAD := [Shot.TRIPOD, Shot.KERB, Shot.CRANE, Shot.RAIL]
## How often each is chosen, on a straight and in a corner
const LIKES := {
	Shot.TRIPOD: Vector2(1.0, 2.0), Shot.KERB: Vector2(2.0, 1.0), Shot.CRANE: Vector2(0.8, 1.6), Shot.RAIL: Vector2(1.5, 0.8),
	Shot.HELICOPTER: Vector2(1.0, 1.3), Shot.CAR_TO_CAR: Vector2(1.6, 1.0), Shot.ORBIT: Vector2(0.6, 0.7), Shot.WHEEL: Vector2(0.9, 1.0),
}
## Metres past a camera beside the road before it cuts to the next
const LEAVE := {Shot.TRIPOD: 110.0, Shot.KERB: 65.0, Shot.CRANE: 95.0, Shot.RAIL: 75.0}
## How far ahead of the car it stands
const AHEAD := {Shot.TRIPOD: 130.0, Shot.KERB: 95.0, Shot.CRANE: 100.0, Shot.RAIL: 60.0}
const LONGEST := 14.0                 ## seconds a camera beside the road waits for a slow car
const STANDING := 4.0                 ## m/s; slower than this only the cameras around the car are of use
const CORNER := 0.006                 ## 1 / radius from which a bend counts as a corner

var shot := Shot.TRIPOD

var _cam: ChaseCamera
var _car: Car
var _ready := false
var _filmed := false                  # there was a shot already
var _age := 0.0
var _length := 7.0
var _hidden := 0.0                    # seconds the car has been out of sight
var _side := 1.0
var _before := -1                     # the shot before this one
var _crowded := false                 # another car or a wall is where a travelling camera should be
var _pos := Vector3.ZERO              # of a camera beside the road
var _height := 0.0                    # above the ground there
var _way := Vector3.FORWARD           # the road's direction there, for the rail
var _heading := Vector3.FORWARD       # the car's, smoothed, for the cameras that travel with it
var _turn := 0.0                      # start angle of the orbit
var _backwards := false               # a travelling shot seen the other way round


func _init(cam: ChaseCamera) -> void:
	_cam = cam


## The next picture is a new shot.
func cut() -> void:
	_ready = false


## Places the camera for this step.
func film(delta: float) -> void:
	_car = _cam.target
	_age += delta
	var aim := _car.global_position + Vector3.UP * 0.6
	if not _ready or _is_over(aim, delta):
		_next(aim)
	var flat := _flat_forward()
	_heading = flat if _age == 0.0 else _heading.slerp(flat, 1.0 - exp(-3.5 * delta)).normalized()
	match shot:
		Shot.TRIPOD: _from_the_road(aim, 6.5, 7.0, 55.0, delta)
		Shot.KERB: _from_the_road(aim, 9.0, 16.0, 62.0, delta)
		Shot.CRANE:
			_height = lerpf(1.4, 10.0, smoothstep(0.0, 5.0, _age))
			_from_the_road(aim, 9.0, 9.0, 60.0, delta)
		Shot.RAIL:
			_pos += _way * _car.linear_velocity.dot(_way) * 0.35 * delta
			var ground := _cam.circuit.ground_y(_pos, _pos.y)
			_pos.y = maxf(lerpf(_pos.y, ground, 1.0 - exp(-6.0 * delta)), ground - 0.4)
			_from_the_road(aim, 8.0, 12.0, 58.0, delta)
		Shot.HELICOPTER: _helicopter(aim, delta)
		Shot.CAR_TO_CAR: _car_to_car(aim)
		Shot.ORBIT: _orbit(aim)
		Shot.WHEEL: _on_the_body()


func _is_over(aim: Vector3, delta: float) -> bool:
	var stands := _car.linear_velocity.length() < STANDING
	if shot == Shot.WHEEL:
		return _age > _length
	if _crowded:
		return true
	_hidden = 0.0 if _sees(_cam.global_position, aim) else _hidden + delta
	if _hidden > 0.5:
		return true
	if not shot in BESIDE_ROAD:
		return _age > _length
	var away := aim - _pos
	var leaving: bool = away.dot(_car.linear_velocity) > 0.0 and away.length() > LEAVE[shot]
	return leaving or _age > LONGEST or away.length() > 220.0 or (stands and _age > 3.0)


# ------------------------------------------------------------------ choosing

func _next(aim: Vector3) -> void:
	_before = shot if _filmed else -1
	_filmed = true
	_ready = true
	_age = 0.0
	_hidden = 0.0
	_side = -_side
	_backwards = randf() < 0.5
	_turn = randf() * TAU
	_length = randf_range(5.0, 8.5)
	_cam.jump()
	if _car.linear_velocity.length() < STANDING:
		shot = Shot.HELICOPTER if _crowded else Shot.ORBIT
		_crowded = false
		return
	var corner := 1.0 if _corner_ahead() else 0.0
	var left := LIKES.duplicate()
	left.erase(_before)
	if _crowded:                      # no room around the car: from further away or on the car itself
		left.erase(Shot.CAR_TO_CAR)
		left.erase(Shot.ORBIT)
	_crowded = false
	while not left.is_empty():
		var all := 0.0
		for s: int in left:
			all += lerpf(left[s].x, left[s].y, corner)
		var pick := randf() * all
		for s: int in left:
			shot = s as Shot
			pick -= lerpf(left[s].x, left[s].y, corner)
			if pick <= 0.0:
				break
		if not shot in BESIDE_ROAD or _place(aim):
			return
		left.erase(shot)              # nowhere to stand here
	shot = Shot.HELICOPTER


func _corner_ahead() -> bool:
	if _cam.circuit == null:
		return false
	var i := _cam.circuit.nearest_index(_car.global_position)
	for k in range(4, 26, 3):
		if absf(_cam.circuit.bend(i + k)) > CORNER:
			return true
	return false


## Looks for a spot beside the road ahead that can see the car, on either side.
func _place(aim: Vector3) -> bool:
	var road := _cam.circuit
	if road == null:
		return false
	var here := road.nearest_index(_car.global_position)
	for share: float in [1.0, 0.65, 0.4]:
		var i := posmod(here + roundi(AHEAD[shot] * share / Circuit.LINE_STEP), road.line_points().size())
		var room := road.room(i)
		for side: float in [_side, -_side]:
			var edge := room.y if side > 0.0 else room.x        # from the racing line to the white line
			for out: float in ([1.0] if shot == Shot.KERB else [6.0, 3.0]):
				_way = road.direction(i)
				_pos = road.line_points()[i] + _way.cross(Vector3.UP) * side * (edge + out)
				_pos.y = road.ground_y(_pos, _pos.y)
				_height = {Shot.TRIPOD: randf_range(1.7, 6.0), Shot.KERB: 0.4, Shot.CRANE: 1.4, Shot.RAIL: 1.1}[shot]
				if _sees(_pos + Vector3.UP * _height, aim):
					_side = side
					return true
	return false


# ------------------------------------------------------------------ the shots

## Turns with the car as it comes, passes and goes. The lens closes with distance, so the car keeps its size:
## `framing` is how many metres are seen around it; `least` and `most` are the limits of the lens in degrees.
func _from_the_road(aim: Vector3, framing: float, least: float, most: float, delta: float) -> void:
	_cam.global_position = _pos + Vector3.UP * _height
	var gap := _cam.global_position.distance_to(aim)
	_look(aim + _car.linear_velocity * 0.04)
	var want := clampf(rad_to_deg(2.0 * atan(framing * 0.5 / maxf(gap, 1.0))), least, most)
	_cam.fov = want if _age == 0.0 else lerpf(_cam.fov, want, 1.0 - exp(-5.0 * delta))
	_tremble(1.0)
	if shot == Shot.KERB:
		_cam.rotate_object_local(Vector3.FORWARD, deg_to_rad(4.0 * _side))


## High beside the car, slowly drawing level.
func _helicopter(aim: Vector3, delta: float) -> void:
	var t := _age / _length
	var right := _heading.cross(Vector3.UP)
	var want := aim - _heading * lerpf(34.0, 4.0, t) + right * _side * lerpf(12.0, 24.0, t) + Vector3.UP * lerpf(20.0, 28.0, t)
	_cam.global_position = want if _age == 0.0 else _cam.global_position.lerp(want, 1.0 - exp(-5.0 * delta))
	_look(aim + _heading * 3.0)
	_cam.fov = 26.0
	_tremble(1.5)


## Another car alongside: from the front corner to the rear one, or back.
func _car_to_car(aim: Vector3) -> void:
	var t := smoothstep(0.0, 1.0, _age / _length)
	if _backwards:
		t = 1.0 - t
	var half := _car.spec.half_size()
	var right := _heading.cross(Vector3.UP)
	var along := lerpf(half.y + 3.4, -half.y - 2.8, t)
	var out := half.x + 1.9 + 1.2 * sin(t * PI)
	var tall := _car.spec.chase_lift
	_ride_along(aim, aim + _heading * along + right * _side * out + Vector3.UP * (lerpf(-0.05, 0.4, t) + tall * 0.5))
	_look(aim + Vector3.UP * (tall * 0.5 - 0.1))
	_cam.fov = 46.0
	_tremble(1.2)


## A drone that circles the car.
func _orbit(aim: Vector3) -> void:
	var a := _turn + _side * _age * 0.32
	var far := _car.spec.half_size().y + 4.6
	var out := (_heading * cos(a) + _heading.cross(Vector3.UP) * sin(a)) * far
	_ride_along(aim, aim + out + Vector3.UP * lerpf(0.4, 2.4, smoothstep(0.0, _length, _age)) + Vector3.UP * _car.spec.chase_lift)
	_look(aim)
	_cam.fov = 45.0
	_tremble(0.8)


## Bolted to the body behind a front wheel or ahead of a rear one, so the wheels work in the picture.
func _on_the_body() -> void:
	var half := _car.spec.half_size()
	var z := half.y * (-0.95 if _backwards else 0.95)
	var at := Vector3(_side * (half.x + 0.55), 0.85, z)
	var to := Vector3(_side * (half.x - 0.1), 0.45, -z * 0.6)
	_cam.global_transform = _car.global_transform * _car.motion.lean * Transform3D(Basis.looking_at(to - at, Vector3.UP), at)
	_cam.fov = 66.0


# ------------------------------------------------------------------ helpers

## Takes the travelling camera to `to`, but not into the ground or behind a wall.
func _ride_along(aim: Vector3, to: Vector3) -> void:
	_cam.global_position = _cam.keep_clear(aim, to)
	_crowded = _cam.global_position.distance_to(aim) < to.distance_to(aim) * 0.65


func _look(at: Vector3) -> void:
	_cam.look_at(at)


## Nobody holds a long lens perfectly still.
func _tremble(much: float) -> void:
	var a := deg_to_rad(0.0022 * _cam.fov) * much
	_cam.rotate_object_local(Vector3.UP, a * (sin(_age * 2.3) + 0.5 * sin(_age * 5.9 + 1.0)))
	_cam.rotate_object_local(Vector3.RIGHT, a * (sin(_age * 2.9 + 2.0) + 0.5 * sin(_age * 7.1)))


func _sees(from: Vector3, to: Vector3) -> bool:
	return _cam.sees(from, to)


func _flat_forward() -> Vector3:
	var f := -_car.global_basis.z
	f.y = 0.0
	return f.normalized() if f.length() > 0.01 else _heading
