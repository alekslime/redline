class_name RemoteDriver
extends RacingDriver
## Drives the car of another online player. Its pedals and wheel come from their computer, so engine, lights,
## smoke and wheels behave by themselves; on top of that the car is pulled to where they say it is.

const PULL := 8.0                 ## 1/s: how quickly a difference is made good; higher = exact but jerky
const JUMP := 8.0                 ## metres: further off than this it is put there at once
const GUESS := 0.3                ## seconds its way is carried on without news (a lost packet, a slow line)

var _s := PackedFloat32Array()
var _delay := INF                 # the shortest time between their clock and ours; the rest is a late packet
var _steer_angle := 0.0


func take(s: PackedFloat32Array) -> void:
	var d := _now() - s[0]
	# Creeps up, so a clock that runs slower than ours is followed as well
	_delay = d if absf(d - _delay) > 5.0 else minf(_delay + 0.0002, d)
	_s = s


func _now() -> float:
	return Time.get_ticks_msec() * 0.001


func drive(_delta: float) -> void:
	lost = 0.0
	if _s.is_empty():
		throttle = 0.0
		brake = 0.0
		return
	throttle = clampf(_s[14], 0.0, 1.0)
	brake = clampf(_s[15], 0.0, 1.0)
	steer = clampf(_s[16] / maxf(_car.steer_limit(_car.linear_velocity.length()), 0.01), -1.0, 1.0)
	if _car.held:
		return
	var late := maxf(_now() - _s[0] - _delay, 0.0)
	var age := minf(late, GUESS)
	var speed := Vector3(_s[8], _s[9], _s[10]).limit_length(150.0)
	var spin := Vector3(_s[11], _s[12], _s[13]).limit_length(20.0)
	var at := Vector3(_s[1], _s[2], _s[3]) + speed * age
	var turn := Quaternion(_s[4], _s[5], _s[6], _s[7])
	turn = turn.normalized() if turn.length_squared() > 0.01 else Quaternion.IDENTITY
	if spin.length() * age > 0.0001:
		turn = Quaternion(spin.normalized(), spin.length() * age) * turn
	if late > 1.0:                     # gone quiet: it stands where it was last seen
		speed = Vector3.ZERO
		spin = Vector3.ZERO
	var off := at - _car.global_position
	if off.length() > JUMP:
		_car.global_transform = Transform3D(Basis(turn), at)
		_car.was_moved()
		_car.reset_physics_interpolation()
		off = Vector3.ZERO
	_car.linear_velocity = speed + off * PULL
	var rest := turn * _car.global_basis.get_rotation_quaternion().inverse()
	if rest.w < 0.0:
		rest = -rest
	_car.angular_velocity = spin + (rest.get_axis() * rest.get_angle() * PULL if rest.get_angle() > 0.0005 else Vector3.ZERO)
