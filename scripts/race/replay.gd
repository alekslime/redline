class_name Replay
extends Node
## Records a race and plays it back. While recording, every car's state (where, which way, how fast, pedals and
## wheel: the same 17 numbers online play sends, see net.gd) is kept 30 times a second. Playing it back, each car
## is driven by a ReplayDriver that follows those states on the replay's own clock, so engines, lights, smoke and
## wheels behave as they did. Cars don't touch each other meanwhile. game.gd starts and stops both.

signal ended                     ## played to the end, or stopped

const EVERY := 2                 ## physics steps between two states (30 a second)
@export var longest := 20.0 * 60.0   ## seconds kept; a longer race keeps its end

var cars: Array[Car] = []        ## recorded, in the order of `frames`
var circuit: Circuit             ## game.gd sets it
var recording := false
var playing := false
var clock := 0.0                 ## seconds into the replay while playing
var paused := false              ## the cars stand still, the camera goes on
var speed := 1.0                 ## 0.25 to 2; time itself runs at this speed while playing (Engine.time_scale)

const SPEEDS: Array[float] = [0.25, 0.5, 1.0, 2.0]

var _times := PackedFloat32Array()     # seconds since recording began, one per frame
var _frames: Array = []                # one Array[PackedFloat32Array] per frame: a state per car
var _step := 0
var _rec_clock := 0.0
var _next := 0                         # the next frame to hand out while playing
var _kept := {}                        # car -> [driver, collision layer, collision mask] from before playing


func start_time() -> float:
	return _times[0] if has_any() else 0.0


func end_time() -> float:
	return _times[-1] if has_any() else 0.0


## Jumps to `t` seconds (the replay's own clock): every car is put where it was then.
func seek(t: float) -> void:
	if not playing:
		return
	clock = clampf(t, _times[0], _times[-1])
	_next = _times.bsearch(clock)
	var at := clampi(_next - 1, 0, _frames.size() - 1)
	var states: Array = _frames[at]
	for i in mini(states.size(), cars.size()):
		var c := cars[i]
		var s: PackedFloat32Array = states[i]
		if is_instance_valid(c) and not s.is_empty() and c.driver is ReplayDriver:
			(c.driver as ReplayDriver).take(s)
			# Put there at once, not pulled across the track
			c.global_transform = Transform3D(Basis(Quaternion(s[4], s[5], s[6], s[7]).normalized()), Vector3(s[1], s[2], s[3]))
			c.linear_velocity = Vector3(s[8], s[9], s[10])
			c.reset_physics_interpolation()


func set_paused(on: bool) -> void:
	paused = on
	for c in _kept:
		if is_instance_valid(c):
			c.freeze = on


## One step faster (+1) or slower (-1) along SPEEDS.
func change_speed(step: int) -> void:
	var i := clampi(SPEEDS.find(speed) + step, 0, SPEEDS.size() - 1)
	speed = SPEEDS[i]
	Engine.time_scale = speed


## The car's recorded states just before and after `t`: [before, after], either may be empty.
func around(car_index: int, t: float) -> Array:
	var k := _times.bsearch(t, false)       # the first state after t
	var a := PackedFloat32Array()
	var b := PackedFloat32Array()
	if k > 0 and car_index < _frames[k - 1].size():
		a = _frames[k - 1][car_index]
	if k < _frames.size() and car_index < _frames[k].size():
		b = _frames[k][car_index]
	return [a, b]


func has_any() -> bool:
	return _times.size() > 30


func length() -> float:
	return (_times[-1] - _times[0]) if has_any() else 0.0


func start_recording(which: Array[Car]) -> void:
	stop()
	cars = which.duplicate()
	_times = PackedFloat32Array()
	_frames = []
	_step = 0
	_rec_clock = 0.0
	recording = true


func stop_recording() -> void:
	recording = false


func play() -> void:
	if not has_any() or playing:
		return
	recording = false
	playing = true
	clock = _times[0]
	_next = 0
	for c in cars:
		if not is_instance_valid(c):
			continue
		_kept[c] = [c.driver, c.collision_layer, c.collision_mask]
		var d := ReplayDriver.new(c, circuit)
		d.replay = self
		d.slot = cars.find(c)
		c.driver = d
		c.held = false
		c.collision_layer = 0              # a replay that drifts a little must not make crashes of its own
		c.collision_mask = 1


func stop() -> void:
	if not playing:
		return
	playing = false
	set_paused(false)
	speed = 1.0
	Engine.time_scale = 1.0
	for c: Car in _kept:
		if is_instance_valid(c):
			c.driver = _kept[c][0]
			c.collision_layer = _kept[c][1]
			c.collision_mask = _kept[c][2]
	_kept.clear()
	ended.emit()


func _ready() -> void:
	process_physics_priority = -100     # the clock moves on before any car is placed (replay_driver.gd)


func _physics_process(delta: float) -> void:
	if recording:
		_record(delta)
	elif playing:
		_play(delta)


func _record(delta: float) -> void:
	_rec_clock += delta
	_step += 1
	if _step % EVERY != 0:
		return
	var states: Array[PackedFloat32Array] = []
	for c in cars:
		if not is_instance_valid(c) or not c.is_inside_tree():
			states.append(PackedFloat32Array())
			continue
		var p := c.global_position
		var q := c.global_basis.get_rotation_quaternion()
		var v := c.linear_velocity
		var w := c.angular_velocity
		states.append(PackedFloat32Array([_rec_clock, p.x, p.y, p.z, q.x, q.y, q.z, q.w, v.x, v.y, v.z, w.x, w.y, w.z,
				c.throttle_in, c.brake_in, c.steering]))
	_times.append(_rec_clock)
	_frames.append(states)
	# Too long: the start goes
	while _times.size() > 2 and _times[-1] - _times[0] > longest:
		_times.remove_at(0)
		_frames.pop_front()


func _play(delta: float) -> void:
	if paused:
		return
	clock += delta
	while _next < _times.size() and _times[_next] <= clock:
		var states: Array = _frames[_next]
		for i in mini(states.size(), cars.size()):
			var c := cars[i]
			var s: PackedFloat32Array = states[i]
			if is_instance_valid(c) and not s.is_empty() and c.driver is ReplayDriver:
				(c.driver as ReplayDriver).take(s)
		_next += 1
	if _next >= _times.size():
		stop()
