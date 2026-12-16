class_name Car
extends VehicleBody3D
## Sim-lite car controller for Godot 4.x (GDScript).
## Builds its own collision + 4 wheels in code, so you only need to
## attach this to a bare VehicleBody3D (or use Car.new()) and assign the GLB.
## Forward is -Z (Godot VehicleBody3D convention). Positive steering = left.

@export var model_scene: PackedScene          ## drag maserati_gt3.glb here
@export var model_yaw_degrees := 180.0        ## keep at 180: GLB nose faces +Z, physics forward is -Z

@export_group("Layout")
@export var wheelbase := 2.75                 ## front-to-rear axle distance (m)
@export var track := 1.65                     ## left-to-right wheel distance (m)
@export var wheel_radius := 0.34
@export var axle_height := 0.55               ## raise/lower to change ride height
@export var car_mass := 1300.0
@export var center_of_mass_offset := Vector3(0.0, 0.42, -0.1)  ## low + slightly forward

@export_group("Engine & Brakes")
@export var max_engine_force := 9999999999999999999999.0          ## per driven wheel. Godot units: ~25-50 suits a 1000 kg car
@export var top_speed := 80.0                 ## m/s (~290 km/h)
@export var brake_force := 35.0               ## per wheel. Godot units: ~25-30 is hard braking at 1000 kg
@export var brake_bias_front := 0.6
@export var handbrake_force := 35.0
@export_range(0.0, 1.0) var traction_control := 0.6

@export_group("Steering")
@export var max_steer := 0.5                  ## radians at low speed
@export var min_steer := 0.09                 ## radians at high speed
@export var steer_fade_speed := 60.0          ## m/s where steering reaches min_steer
@export var steer_speed := 3.5                ## rad/s turn-in
@export var steer_return_speed := 6.0         ## rad/s self-centering

@export_group("Grip & Suspension")
@export var front_grip := 3.1                 ## front > rear = stable understeer
@export var rear_grip := 2.8
@export var suspension_stiffness := 42.0
@export var damping_compression := 2.4
@export var damping_relaxation := 2.9
@export var roll_influence := 0.15            ## lower = less body roll / harder to flip

@export_group("Aero")
@export var downforce := 0.55                 ## N per (m/s)^2, pushes car into the road
@export var drag := 0.38

var _front: Array[VehicleWheel3D] = []
var _rear: Array[VehicleWheel3D] = []
var _handbrake_amount := 0.0


func _ready() -> void:
	_ensure_inputs()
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
	w.use_as_traction = not is_front   # RWD
	add_child(w)
	return w


func _physics_process(delta: float) -> void:
	var fwd_speed := -global_transform.basis.z.dot(linear_velocity)  # signed, m/s
	var speed := absf(fwd_speed)

	var throttle := Input.get_action_strength("accelerate")
	var brake_in := Input.get_action_strength("brake")
	var steer_in := Input.get_axis("steer_right", "steer_left")
	var hand := Input.get_action_strength("handbrake")

	# --- Engine / brake / reverse logic ---
	var engine := 0.0
	var brake := 0.0
	if throttle > 0.0:
		if fwd_speed < -1.0:
			brake = throttle * brake_force
		else:
			engine = throttle * max_engine_force * _power_curve(speed)
	if brake_in > 0.0:
		if fwd_speed > 1.0:
			brake = maxf(brake, brake_in * brake_force)
		else:
			engine = -brake_in * max_engine_force * 0.4 * clampf(1.0 - speed / 25.0, 0.0, 1.0)

	# --- Simple traction control (cuts power when rear wheels out-spin the car) ---
	if engine > 0.0 and traction_control > 0.0:
		var rear_speed := 0.0
		for w in _rear:
			rear_speed += w.get_rpm() * TAU / 60.0 * wheel_radius
		rear_speed /= _rear.size()
		var slip := rear_speed - speed
		if slip > 2.5:
			engine *= lerpf(1.0, clampf(1.0 - (slip - 2.5) / 6.0, 0.15, 1.0), traction_control)

	for w in _rear:
		w.engine_force = engine

	# --- Brakes (front-biased) + handbrake on rear ---
	for w in _front:
		w.brake = brake * 2.0 * brake_bias_front
	for w in _rear:
		w.brake = brake * 2.0 * (1.0 - brake_bias_front) + hand * handbrake_force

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


func _power_curve(speed: float) -> float:
	return clampf(1.0 - pow(speed / top_speed, 2.0), 0.0, 1.0)


func speed_kmh() -> float:
	return linear_velocity.length() * 3.6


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
