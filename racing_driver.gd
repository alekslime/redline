class_name RacingDriver
extends RefCounted
## Drives one car around the circuit. It uses the same pedals and steering as you do: no extra grip or power.
## Make one with the car and the circuit, then set `car.driver`.

var skill := 1.0              ## 1 = uses all the grip there is; 0.9 = brakes earlier and corners slower
var throttle := 0.0
var brake := 0.0
var steer := 0.0
var index := 0                ## the point of the racing line it is at
var offset := 0.0             ## metres it drives beside the line, right is positive

var _car: Car
var _circuit: Circuit
var _line: PackedVector3Array
var _speeds := PackedFloat32Array()      # m/s allowed at every point
var _made_for := Vector2(-1.0, -1.0)     # skill and wetness the speeds were made for


func _init(car: Car, circuit: Circuit) -> void:
	_car = car
	_circuit = circuit
	_line = circuit.line_points()
	index = circuit.nearest_index(car.global_position)


## Sets the pedals and the wheel. Called by the car on every physics step.
func drive(_delta: float) -> void:
	if _made_for != Vector2(skill, _car.wetness):
		_plan_speeds()
	_follow()
	var v := _car.linear_velocity.length()
	_steer_to(_ahead(5.0 + v * 0.28), v)
	# Looks a moment ahead, because pedals and tyres need time to work
	var want := minf(_speed_at(v * 0.05), _speed_at(v * 0.25))
	var over := v - want
	brake = clampf(over * 0.5, 0.0, 1.0) if over > 0.4 else 0.0
	throttle = clampf(-over * 0.6, 0.0, 1.0) if brake == 0.0 else 0.0


## Moves `index` along with the car. Only looks nearby, because parts of the circuit run close to each other.
func _follow() -> void:
	var n := _line.size()
	var best := INF
	var found := index
	for i in range(index - 3, index + 12):
		var d := _line[posmod(i, n)].distance_squared_to(_car.global_position)
		if d < best:
			best = d
			found = posmod(i, n)
	index = found


## The point to steer at, so many metres further along the line.
func _ahead(metres: float) -> Vector3:
	var n := _line.size()
	var i := index
	var left := metres + (_car.global_position - _line[index]).dot(_circuit.direction(index))
	while left > _line[i].distance_to(_line[(i + 1) % n]):
		left -= _line[i].distance_to(_line[(i + 1) % n])
		i = (i + 1) % n
	var p := _line[i].move_toward(_line[(i + 1) % n], maxf(left, 0.0))
	return p + _circuit.direction(i).cross(Vector3.UP) * offset


func _steer_to(target: Vector3, v: float) -> void:
	var to := _car.global_transform.affine_inverse() * target
	var flat := Vector2(to.x, to.z)
	# The circle through the car that touches its direction and passes through the target
	var bend := -2.0 * flat.x / maxf(flat.length_squared(), 1.0)
	steer = clampf(atan(bend * _car.wheelbase) / _car.steer_limit(v), -1.0, 1.0)


func _speed_at(metres: float) -> float:
	return _speeds[(index + int(metres / Circuit.LINE_STEP)) % _speeds.size()]


## How fast every point can be taken: first from the bend alone, then backwards, so there is room to brake.
func _plan_speeds() -> void:
	_made_for = Vector2(skill, _car.wetness)
	var n := _line.size()
	var grip := lerpf(1.0, Circuit.FEEL["asph"].wet, _car.wetness) * skill
	var corner := _car.spec.corner_accel * grip
	var slow := _car.spec.brake_accel * grip
	_speeds.resize(n)
	for i in n:
		_speeds[i] = minf(sqrt(corner / maxf(_bend(i), 0.0005)), 120.0)
	for k in 2 * n:              # twice around, as the braking for turn one starts on the lap before
		var i := posmod(-k, n)
		var next := _speeds[(i + 1) % n]
		_speeds[i] = minf(_speeds[i], sqrt(next * next + 2.0 * slow * _line[i].distance_to(_line[(i + 1) % n])))


## How sharp the line turns at a point: 1 / radius.
func _bend(i: int) -> float:
	var n := _line.size()
	var a := _line[posmod(i - 2, n)]
	var b := _line[i]
	var c := _line[(i + 2) % n]
	var p := Vector2(b.x - a.x, b.z - a.z)
	var q := Vector2(c.x - b.x, c.z - b.z)
	return absf(p.angle_to(q)) / ((p.length() + q.length()) * 0.5)
