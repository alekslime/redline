class_name Car
extends VehicleBody3D
## Sim-lite car controller for Godot 4.x (GDScript).
## Suspension + sideways grip come from VehicleBody3D; acceleration, braking and
## coasting are applied as real forces (newtons) at the wheels, so no guessing units.
## Forward is -Z (Godot convention). Positive steering = left.

@export var model_scene: PackedScene          ## drag maserati_gt3.glb here
@export var model_yaw_degrees := 180.0        ## keep 180: GLB nose faces +Z, physics forward is -Z

@export_group("Layout")
@export var wheelbase := 2.75
@export var track := 1.8
@export var wheel_radius := 0.34
@export var axle_height := 0.55               ## raise/lower to change ride height
@export var car_mass := 1300.0
@export var center_of_mass_offset := Vector3(0.0, 0.25, -0.1)

@export_group("Drive (real newtons)")
@export var engine_power_n := 11000.0         ## total rear push at launch (~8 m/s^2 for 1300 kg)
@export var top_speed := 80.0                 ## m/s (~290 km/h)
@export var brake_force_n := 15000.0          ## total over 4 wheels (~1.2 g)
@export var brake_bias_front := 0.6
@export var handbrake_n := 6000.0
@export var coast_decel := 1.5                ## m/s^2 slowdown when no pedals pressed

@export_group("Steering")
@export var max_steer := 0.5
@export var min_steer := 0.09
@export var steer_fade_speed := 60.0
@export var steer_speed := 3.5
@export var steer_return_speed := 6.0

@export_group("Grip & Suspension")
@export var front_grip := 2.2                 ## keep grip BELOW the tip-over limit; front > rear = understeer
@export var rear_grip := 2.0
@export var suspension_stiffness := 60.0
@export var damping_compression := 3.0
@export var damping_relaxation := 3.6
@export var roll_influence := 0.05

@export_group("Aero")
@export var downforce := 0.55
@export var drag := 0.38

var throttle_in := 0.0
var contacts := 0
var _front: Array[VehicleWheel3D] = []
var _rear: Array[VehicleWheel3D] = []
var _handbrake_amount := 0.0


func _ready() -> void:
	_ensure_inputs()
	can_sleep = false
	mass = car_mass
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = center_of_mass_offset

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 0.75, 4.6)
	col.shape = box
	col.position = Vector3(0.0, 0.62, 0.0)
	add_child(col)

	if model_scene:
		var m := model_scene.instantiate() as Node3D
		m.rotation_degrees.y = model_yaw_degrees
		add_child(m)

	var hx := track * 0.5
	var hz := wheelbase * 0.5
	_front.append(_make_wheel(Vector3(-hx, axle_height, -hz), true))
	_front.append(_make_wheel(Vector3(hx, axle_height, -hz), true))
	_rear.append(_make_wheel(Vector3(-hx, axle_height, hz), false))
	_rear.append(_make_wheel(Vector3(hx, axle_height, hz), false))


func _make_wheel(pos: Vector3, is_front: bool) -> VehicleWheel3D:
	var w := VehicleWheel3D.new()
	w.position = pos
	w.wheel_radius = wheel_radius
	w.wheel_rest_length = 0.15
	w.suspension_travel = 0.22
	w.suspension_stiffness = suspension_stiffness
	w.suspension_max_force = 9000.0
	w.damping_compression = damping_compression
	w.damping_relaxation = damping_relaxation
	w.wheel_roll_influence = roll_influence
	w.wheel_friction_slip = front_grip if is_front else rear_grip
	w.use_as_steering = is_front
	w.use_as_traction = false      # we drive the car with our own forces below
	add_child(w)
	return w


func _physics_process(delta: float) -> void:
	var fwd := -global_transform.basis.z
	var fwd_speed := fwd.dot(linear_velocity)   # signed, m/s
	var speed := absf(fwd_speed)

	throttle_in = Input.get_action_strength("accelerate")
	var brake_in := Input.get_action_strength("brake")
	var steer_in := Input.get_axis("steer_right", "steer_left")
	var hand := Input.get_action_strength("handbrake")

	# --- Decide drive force (+forward) and total brake force ---
	var drive := 0.0
	var brake_total := 0.0
	if throttle_in > 0.0:
		if fwd_speed < -1.0:
			brake_total = throttle_in * brake_force_n
		else:
			drive = throttle_in * engine_power_n * _power_curve(speed)
	if brake_in > 0.0:
		if fwd_speed > 1.0:
			brake_total = maxf(brake_total, brake_in * brake_force_n)
		else:
			drive = -brake_in * engine_power_n * 0.4 * clampf(1.0 - speed / 25.0, 0.0, 1.0)
	if throttle_in == 0.0 and brake_in == 0.0:
		brake_total = mass * coast_decel

	# Brakes always oppose current motion (fades to zero near standstill)
	var motion := clampf(fwd_speed / 1.5, -1.0, 1.0)

	contacts = 0
	for w in _front:
		if w.is_in_contact():
			contacts += 1
			_push(w, fwd * (-motion * brake_total * brake_bias_front * 0.5))
	for w in _rear:
		if w.is_in_contact():
			contacts += 1
			var f := drive * 0.5
			f -= motion * brake_total * (1.0 - brake_bias_front) * 0.5
			f -= motion * hand * handbrake_n * 0.5
			_push(w, fwd * f)

	# Handbrake breaks rear grip loose for rotation
	_handbrake_amount = move_toward(_handbrake_amount, hand, delta * 8.0)
	for w in _rear:
		w.wheel_friction_slip = rear_grip * (1.0 - 0.55 * _handbrake_amount)

	# --- Speed-sensitive steering ---
	var limit := lerpf(max_steer, min_steer, clampf(speed / steer_fade_speed, 0.0, 1.0))
	var target := steer_in * limit
	var rate := steer_speed if absf(target) > absf(steering) else steer_return_speed
	steering = move_toward(steering, target, rate * delta)

	# --- Aero ---
	apply_central_force(-global_transform.basis.y * downforce * speed * speed)
	apply_central_force(-linear_velocity * linear_velocity.length() * drag)

	if Input.is_action_just_pressed("reset_car"):
		reset_upright()


func _push(w: VehicleWheel3D, force: Vector3) -> void:
	# Apply near ground level at the wheel so squat / dive (weight transfer) happens.
	var offset := w.global_position - global_position - global_transform.basis.y * 0.45
	apply_force(force, offset)


func _power_curve(speed: float) -> float:
	return clampf(1.0 - pow(speed / top_speed, 2.0), 0.0, 1.0)


func speed_kmh() -> float:
	return linear_velocity.length() * 3.6


func debug_text() -> String:
	return "%d km/h   throttle %.1f   wheels on ground %d/4" % [roundi(speed_kmh()), throttle_in, contacts]


func reset_upright() -> void:
	var yaw := global_rotation.y
	global_transform = Transform3D(Basis.from_euler(Vector3(0.0, yaw, 0.0)), global_position + Vector3.UP * 1.0)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO


func _ensure_inputs() -> void:
	var bindings := {
		"accelerate": [KEY_W, KEY_UP],
		"brake": [KEY_S, KEY_DOWN],
		"steer_left": [KEY_A, KEY_LEFT],
		"steer_right": [KEY_D, KEY_RIGHT],
		"handbrake": [KEY_SPACE],
		"reset_car": [KEY_R],
	}
	for action in bindings:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for k in bindings[action]:
			var e := InputEventKey.new()
			e.physical_keycode = k as Key
			InputMap.action_add_event(action, e)
