class_name GhostCar
extends Node3D
## A see-through car that drives your best lap again, and the recorder that saves it.
## Set `car` and `clock` (its LapClock), then call use_record() (test_track.gd does).

@export var car: Car
var clock: LapClock

@export_group("Look")
@export_range(0.0, 1.0) var body := 0.22     ## how solid the ghost is
@export_range(0.0, 1.0) var edge := 0.8      ## the same along its outline
@export var near_hidden := 3.0               ## metres from your car where it is gone, so it never hides the road
@export var near_full := 11.0                ## metres from where it is fully there

@export_group("Recording")
@export var interval := 0.05                 ## seconds between two saved positions

const FRAME := 9                ## numbers per saved position: time, x y z, turn as quaternion (4), steering
const JUMP := 12.0              ## metres between two positions that mean the car was put back on the track

var gap := 0.0                  ## seconds behind the ghost; negative = ahead of it
var gap_known := false

var _record := ""
var _frames := PackedFloat32Array()     # the lap on screen
var _taking := PackedFloat32Array()     # the lap being driven
var _at := 0                            # position in _frames that was passed last
var _last_lap_time := 0.0
var _passed := 0                        # position in _frames nearest to where you are now
var _shell: Node3D
var _wheels: Array[Node3D] = []
var _turned := 0.0                      # how far the wheels have rolled, radians
var _mat: ShaderMaterial


func _ready() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/ghost.gdshader")
	_mat.render_priority = 1
	clock.lap_completed.connect(_on_lap)
	clock.sector_completed.connect(_on_sector)
	car.rebuilt.connect(_drop_shell)
	visible = false


## Switches to the best lap of another car or other weather.
func use_record(record: String) -> void:
	if record == _record:
		return
	_record = record
	var saved := LapRecords.read(record)
	clock.best_time = saved.get("time", -1.0)
	clock.best_sectors = LapRecords.read_sectors(record)
	clock.lap_counts = not clock.running      # a lap that began in other weather is no record
	_frames = saved.get("frames", PackedFloat32Array())
	_at = 0
	visible = false


var silent := false               ## true in a race against opponents: one more car would only confuse


## How bright the ghost is against the scene; at night it would glow otherwise.
func set_brightness(b: float) -> void:
	_mat.set_shader_parameter("brightness", b)


func has_lap() -> bool:
	return _frames.size() >= FRAME * 2


func _on_sector(s: int, time: float, _best: float) -> void:
	if _record != "" and is_equal_approx(clock.best_sectors[s], time):     # it just became the best
		LapRecords.write_sectors(_record, clock.best_sectors)


func _on_lap(_number: int, time: float, is_best: bool) -> void:
	if is_best:
		_take(time)
		_frames = _taking
		LapRecords.write(_record, time, _frames)
	_taking = PackedFloat32Array()


func _physics_process(_delta: float) -> void:
	if not clock.running:
		_taking.clear()
		_last_lap_time = 0.0
		_at = 0
		_passed = 0
		gap_known = false
		visible = false
		return
	var t := clock.lap_time
	if t < _last_lap_time:          # a new lap
		_at = 0
		_passed = 0
	_last_lap_time = t
	if _taking.is_empty() or t - _taking[_taking.size() - FRAME] >= interval - 0.001:
		_take(t)
	_replay(t)
	_measure_gap(t)


func _take(t: float) -> void:
	var p := car.global_position
	var q := car.global_basis.get_rotation_quaternion()
	_taking.append_array([t, p.x, p.y, p.z, q.x, q.y, q.z, q.w, car.steering])


func _replay(t: float) -> void:
	if silent or not GameSettings.ghost or not has_lap() or t > _frames[_frames.size() - FRAME]:
		visible = false          # the ghost has finished
		return
	while _frames[_at + FRAME] < t:
		_at += FRAME
	if _shell == null:
		_build_shell()
	var a := _place(_at)
	var b := _place(_at + FRAME)
	var k := clampf(inverse_lerp(_frames[_at], _frames[_at + FRAME], t), 0.0, 1.0)
	var step := a.origin.distance_to(b.origin)
	if step > JUMP:
		k = roundf(k)
	var was := global_position
	var fresh := not visible
	global_transform = a.interpolate_with(b, k)
	visible = true
	if fresh or was.distance_to(global_position) > JUMP:
		reset_physics_interpolation()
	elif step <= JUMP:
		_turned = fposmod(_turned + was.distance_to(global_position) / car.wheel_radius, TAU)
	for i in 4:
		var steer := lerpf(_frames[_at + 8], _frames[_at + FRAME + 8], k) if i < 2 else 0.0
		_wheels[i].basis = Basis(Vector3.UP, steer) * Basis(Vector3.RIGHT, -_turned)
	_mat.set_shader_parameter("fade", smoothstep(near_hidden, near_full, global_position.distance_to(car.global_position)))


## Compares with the moment the ghost was at this very place. Looks only a little ahead of the last match,
## as the track passes close to itself in places.
func _measure_gap(t: float) -> void:
	gap_known = false
	if not has_lap():
		return
	var here := car.global_position
	var best := _passed
	var best_d := INF
	for i in range(_passed, mini(_passed + 60 * FRAME, _frames.size()), FRAME):
		var d := here.distance_squared_to(Vector3(_frames[i + 1], _frames[i + 2], _frames[i + 3]))
		if d < best_d:
			best_d = d
			best = i
	_passed = best
	if best_d > 40.0 * 40.0:          # far off the track
		return
	# Between two saved positions: how far along the ghost's way you are
	var at := _frames[best]
	var other := best + FRAME if best + FRAME < _frames.size() else best - FRAME
	var p := Vector3(_frames[best + 1], _frames[best + 2], _frames[best + 3])
	var way := Vector3(_frames[other + 1], _frames[other + 2], _frames[other + 3]) - p
	if way.length_squared() > 0.01:
		at += clampf((here - p).dot(way) / way.length_squared(), -1.0, 1.0) * (_frames[other] - _frames[best])
	gap = t - at
	gap_known = true


func _place(i: int) -> Transform3D:
	return Transform3D(Basis(Quaternion(_frames[i + 4], _frames[i + 5], _frames[i + 6], _frames[i + 7]).normalized()),
			Vector3(_frames[i + 1], _frames[i + 2], _frames[i + 3]))


## Copies the outside of the player's car: the parts that cast a shadow, and the wheels.
func _build_shell() -> void:
	var hidden_first := ShaderMaterial.new()
	hidden_first.shader = load("res://shaders/ghost_depth.gdshader")
	hidden_first.render_priority = 0
	hidden_first.next_pass = _mat
	_mat.set_shader_parameter("body", body)
	_mat.set_shader_parameter("edge", edge)
	_shell = Node3D.new()
	add_child(_shell)
	_wheels.clear()
	for w in car.wheels():
		var hub := Node3D.new()
		hub.position = w.position
		_shell.add_child(hub)
		_wheels.append(hub)
		for piece in w.get_children():
			if piece is MeshInstance3D and piece.name != &"Smear":
				_copy(piece, hub, piece.transform, hidden_first)
	for node in car.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.visible and mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and not mi.get_parent() is VehicleWheel3D:
			_copy(mi, _shell, car.global_transform.affine_inverse() * mi.global_transform, hidden_first)


func _copy(from: MeshInstance3D, to: Node3D, xf: Transform3D, mat: Material) -> void:
	var m := MeshInstance3D.new()
	m.mesh = from.mesh
	m.transform = xf
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.layers = 2                  # the dark patch under your own car is not for the ghost
	to.add_child(m)


func _drop_shell() -> void:
	if _shell:
		remove_child(_shell)
		_shell.queue_free()
	_shell = null
