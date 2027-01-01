class_name Car
extends VehicleBody3D
## Sim-lite car controller for Godot 4.x (GDScript).
## Suspension + sideways grip come from VehicleBody3D; acceleration, braking and
## coasting are applied as real forces (newtons) at the wheels, so no guessing units.
## Forward is -Z (Godot convention). Positive steering = left.

signal hit(strength: float, towards: Vector3)  ## something stopped or pushed the car: m/s lost at once, and which way it lay
signal rebuilt                                ## another car was chosen; the old parts are gone

@export var spec: CarSpec                     ## which car this is (cars/*.tres); to change it later call set_spec()
## The car as GameSettings.CARS lists it. It differs from `spec` only while a livery is a version of the car with a
## model of its own (the police F40): `spec` is then that version's file, which drives the same.
var base_spec: CarSpec

@export_group("Paint")
@export var paint_color := Color(0.01, 0.01, 0.012)
@export var design := ""                      ## a race livery instead of the colour; see GameSettings.design

@export_group("Drive")
@export var coast_decel := 1.5                ## m/s^2 slowdown when no pedals pressed
@export var manual := false                   ## press M in-game to toggle; E = up, Q = down

@export_group("Steering")
@export var steer_speed := 1.7
@export var steer_return_speed := 3.0
## Your steering at full speed turns this much slower: keys steer all or nothing, and at 250 km/h a tap would jerk the car
@export_range(0.0, 1.0) var steer_calm := 0.55

@export_group("Surface")
## What each surface does is in Circuit.FEEL. Ground without an entry counts as dry asphalt.
@export_range(0.0, 1.0) var spin_loss := 0.85    ## traction left once the driven wheels spin; TC avoids it
@export_range(0.0, 1.0) var spin_side := 0.4     ## sideways grip left on a wheel that spins: too much power slides the tail out
## Share of its cornering grip (corner_accel) a tyre also gives when it pushes the car forward
@export_range(0.3, 1.2) var traction_share := 1.0
@export_range(0.0, 1.0) var lock_loss := 0.8     ## braking left once wheels lock on a slippery surface; ABS avoids it
@export var surface_blend := 10.0             ## how fast grip follows the ground (1/s); lower = softer over kerb edges

@export_group("Crashes")
@export var hit_from := 1.6                  ## m/s lost in one step that counts as a hit
@export_range(0.0, 1.0) var shaken_grip := 0.5     ## rear grip lost for a moment after a crash with another car

@export_group("Handbrake drift")
@export var drift_grip_loss := 0.5           ## rear grip lost while the handbrake is held (higher = slidier)
@export var drift_recovery := 1.5             ## how fast rear grip returns after releasing the handbrake
@export var spin_guard := 8.0                 ## resists spinning past drift_max_angle (0 = off)
@export_range(0.0, 1.0) var spin_guard_you := 0.2   ## share of it left when you drive: you can spin, as in a real car
@export var drift_max_angle := 40.0           ## degrees

@export_group("Driver aids (1 = TC, 2 = ABS, 3 = ESP)")
@export var tc_on := false                    ## cuts power when the rear tyres spin
@export var abs_on := false                   ## stops the wheels locking under braking
@export var esp_on := false                   ## catches slides that did not come from the handbrake
@export var esp_angle := 0.10                 ## radians of slip angle ESP allows (~6 degrees)
@export var esp_strength := 6.0               ## how hard ESP pulls the car straight

@export_group("Stay upright")
## Only acts once the body leans further than it ever does in normal driving (5 degrees at most).
@export var upright_free := 7.0               ## degrees of lean that are left alone
@export var upright_free_pitch := 14.0        ## the same for nose up / down; banks and dips need more room
@export var upright_push := 110.0              ## how hard it is pushed back (1/s² per radian beyond that)
@export var upright_damping := 16.0            ## how fast a roll is slowed down (1/s)
@export var body_friction := 0.15             ## bodywork against barriers; high values make the car climb them
## A barrier is no ramp: while the body touches one, it may lift the car this fast at most (m/s), and turn it over
## no faster than this (rad/s). Armco's sloped face would otherwise throw a car 20 m in the air at 300 km/h.
@export var wall_lift_most := 2.5
@export var wall_roll_most := 2.0
@export var body_kick_most := 3.0          ## m/s gained upward in one step from the body hitting hard ground
@export var soft_lift_most := 4.0          ## the same off the road: a grass bank or a gravel trap is no ski jump either

@export_group("Crashes")
## After a hard crash the car is left to the physics: it can spin, roll over and tumble, until it lies still.
@export var tumble_from := 11.0               ## m/s lost in one hit from which the car is left to roll and tumble
@export var spin_from := 6.0                  ## m/s lost against a wall from which the car is out of control for a moment
@export var trip_from := 9.0                  ## m/s sideways in sand or gravel from which the tyres dig in and roll the car; on grass 1.8 times that
@export var trip_pull := 2.2                  ## g of sideways pull at the ground while they dig in
@export var trip_low := 0.7                   ## metres below the ground it pulls at: the rim catches and the car is set low
@export_range(0.0, 1.0) var crumple := 0.7   ## share of the end-over-end turn of a hard hit that the bodywork takes
@export var lie_still := 2.5                  ## seconds on its side or roof, nearly still, before it is put back on its wheels

# The car's own numbers. _read_spec() fills them from `spec`; what each one does is written in car_spec.gd.
var wheelbase: float
var track: float
var wheel_radius: float
var axle_height: float
var car_mass: float
var center_of_mass_offset: Vector3
var body_rings: Array[Vector3]
var front_wheel_drive: bool
var four_wheel_drive: bool
var reverse_power_n: float
var brake_strength: float
var brake_bias_front: float
var peak_torque: float
var torque_rpm: Array[float]
var torque_share: Array[float]
var idle_rpm: float
var redline_rpm: float
var upshift_rpm: float
var downshift_rpm: float
var kickdown_rpm: float
var launch_rpm: float
var gear_ratios: Array[float]
var final_drive: float
var drivetrain_efficiency: float
var shift_time: float
var max_steer: float
var min_steer: float
var steer_fade_speed: float
var front_grip: float
var rear_grip: float
var suspension_stiffness: float
var suspension_max_force: float
var damping_compression: float
var damping_relaxation: float
var roll_influence: float
var downforce: float
var downforce_rear: float
var drag: float
var air_damping: float

var light := false                            ## an opponent: less detail, so a full grid can be drawn. Set before it enters the tree
var shaken := 0.0                            ## seconds it is still out of control after a crash (crashes.gd sets it)
var tumbling := 0.0                          ## seconds it is still left to roll and tumble, nothing holding it upright
var _lying := 0.0                            # seconds it has lain on its side or roof
var _digging := 0.0                          # while it slides sideways faster than this (m/s) its wheels dig in
var held := false                             ## waiting on the grid: the engine revs, the car stays put
var driver: RacingDriver                     ## a computer driver; null = a player's controls
var player := 0                               ## whose controls drive it: 0 = player one, 1 = player two (GameSettings.action)
var hands_off := false                        ## a menu is open while the world runs on (online)
var throttle_in := 0.0
var brake_in := 0.0
var tow := 0.0                                ## how deep it is in the slipstream of a car in front, 0 to 1 (slipstream.gd)
var hand_in := 0.0                            ## the handbrake, 0 to 1
var contacts := 0
var gear := 1
var rpm := 1000.0
var in_reverse := false
var tc_active := false                        ## true while an aid is stepping in (the HUD reads these)
var abs_active := false
var esp_active := false
var motion: CarMotion                         ## the body on its springs, hot discs, blurred wheels
var _shift_timer := 0.0

const SUSPENSION_REST := 0.15
var _front: Array[VehicleWheel3D] = []
var _rear: Array[VehicleWheel3D] = []
var _wheels: Array[VehicleWheel3D] = []       # both pairs, front first, left before right
var _handbrake_amount := 0.0
var snow := 0.0                               ## 1 = the ground is covered in it
var wetness := 0.0                            ## 0 dry, 1 wet road (game.gd sets it with the weather)
var road_share := 1.0                         ## how many of the wheels are on asphalt or kerb, 0 to 1
var _grip := PackedFloat32Array([1.0, 1.0, 1.0, 1.0])     # share of the normal grip per wheel, front pair first
var _last_rise := 0.0                      # upward speed at the last physics step (_integrate_forces)
var _feel: Array[Dictionary] = [{}, {}, {}, {}]           # the surface under each wheel
var _ground := PackedInt64Array([-1, -1, -1, -1])          # which body that is, so it is only looked up when it changes
var _want := PackedFloat32Array([1.0, 1.0, 1.0, 1.0])     # the grip it gives in this weather
var _read_for := Vector2(-1.0, -1.0)                      # wetness and snow _want was made for
var _body: CarBody                            # what it looks like
var _lights_on := false
var _last_velocity := Vector3.ZERO
var damage: CarDamage                  ## dents, and what they do to the engine and steering
var _accel := 0.0                      # forward acceleration, smoothed (m/s²): it moves weight onto the rear wheels
var _side_grip := PackedFloat32Array([1.0, 1.0, 1.0, 1.0])     # sideways grip left beside the push of the engine
var spinning := false                  ## a driven wheel spins (the HUD and sounds may use it)
var _moved := 2                        ## steps in which a jump in speed means it was put somewhere, not hit


func _ready() -> void:
	_ensure_inputs()
	add_to_group(&"cars")
	can_sleep = false
	var slick := PhysicsMaterial.new()
	slick.friction = body_friction
	physics_material_override = slick
	contact_monitor = true          # _integrate_forces looks at what the body touches
	max_contacts_reported = 4
	_build()


## Godot reads where a wheel sits and which way it points as it enters the tree, and turns, rolls and springs the same
## node while driving. A car that comes back (the opponents, for every race) must have its wheels straight by then, or
## its springs and axles point anywhere and it drives off the road. The car enters before its wheels do.
func _enter_tree() -> void:
	for w in _wheels:
		w.transform = Transform3D(Basis.IDENTITY, Vector3(w.position.x, axle_height, w.position.z))


## Turns this into another car, on the spot. Everything that points at the car keeps working.
func set_spec(new_spec: CarSpec) -> void:
	base_spec = new_spec
	spec = new_spec
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_front.clear()
	_rear.clear()
	_wheels.clear()
	_build()
	reset_state()
	set_headlights(_lights_on)
	rebuilt.emit()


func set_paint(c: Color, new_design := design) -> void:
	if _version(new_design) != spec:
		# Another model: the car is built again around it
		paint_color = c
		design = new_design
		set_spec(base_spec)
		return
	_body.set_paint(c, new_design)


## The car file a design asks for: a version of its own, or the car itself.
func _version(d: String) -> CarSpec:
	return load(d) as CarSpec if d.ends_with(".tres") else base_spec


func set_headlights(on: bool) -> void:
	_lights_on = on
	_body.set_headlights(on)


## The garage and the cockpit camera want every detail.
func set_cabin_detail(full: bool) -> void:
	_body.set_cabin_detail(full)


func _read_spec() -> void:
	for p in spec.get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and p.name in self:
			set(p.name, spec.get(p.name))


func _build() -> void:
	if base_spec == null:
		base_spec = spec
	spec = _version(design)
	_read_spec()
	mass = car_mass
	continuous_cd = true          # a fast car must not pass through a thin barrier between two physics steps
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = air_damping
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = center_of_mass_offset

	var col := CollisionShape3D.new()
	col.shape = _body_shape()
	add_child(col)

	var hx := track * 0.5
	var hz := wheelbase * 0.5
	_front.append(_make_wheel(Vector3(-hx, axle_height, -hz), true))
	_front.append(_make_wheel(Vector3(hx, axle_height, -hz), true))
	_rear.append(_make_wheel(Vector3(-hx, axle_height, hz), false))
	_rear.append(_make_wheel(Vector3(hx, axle_height, hz), false))

	_wheels = _front + _rear

	_body = CarBody.new()
	add_child(_body)
	var model := _body.setup(self)
	motion = CarMotion.new()
	add_child(motion)
	motion.setup(self, model)
	_body.finish(model)
	damage = CarDamage.new()
	add_child(damage)
	damage.setup(self, _body.outside_parts())
	# The garage shows the car while time stands still, so it can't sink onto its springs by itself
	for w in _wheels:
		w.position.y = axle_height - SUSPENSION_REST + 9.8 / (4.0 * suspension_stiffness)


## A box with its edges cut away, most of all under the nose and tail, so it slides over kerbs and along
## walls. The floor stays wide: in the hardest corners it is what the car leans on.
func _body_shape() -> ConvexPolygonShape3D:
	var pts := PackedVector3Array()
	for ring in body_rings:     # height, half width, half length
		for x in [-1.0, 1.0]:
			for z in [-1.0, 1.0]:
				pts.append(Vector3(x * ring.y, ring.x, z * ring.z))
	var s := ConvexPolygonShape3D.new()
	s.points = pts
	return s


func _make_wheel(pos: Vector3, is_front: bool) -> VehicleWheel3D:
	var w := VehicleWheel3D.new()
	w.position = pos
	w.wheel_radius = wheel_radius
	w.wheel_rest_length = SUSPENSION_REST
	w.suspension_travel = 0.22
	w.suspension_stiffness = suspension_stiffness
	w.suspension_max_force = suspension_max_force
	w.damping_compression = damping_compression
	w.damping_relaxation = damping_relaxation
	w.wheel_roll_influence = roll_influence
	w.wheel_friction_slip = front_grip if is_front else rear_grip
	w.use_as_steering = is_front
	w.use_as_traction = false      # we drive the car with our own forces below
	add_child(w)
	return w


## Keeps a hit on a barrier from launching or flipping the car (see wall_lift_most). Barriers and the circuit's fence
## have no "feel"; the ground has one, and counts too where it is soft or as steep as a wall. The road is left alone:
## a crest on the asphalt may still lift the car as it should.
func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var lift := INF
	var was := _last_rise
	_last_rise = state.linear_velocity.y
	for i in state.get_contact_count():
		var other := state.get_contact_collider_object(i)
		if not other is StaticBody3D:
			continue
		var feel: Dictionary = (other as Node).get_meta(&"feel", {})
		if feel.is_empty() or absf(state.get_contact_local_normal(i).y) < 0.7:
			lift = minf(lift, wall_lift_most)
			break
		if not feel.get("hard", true):
			lift = minf(lift, soft_lift_most)
		elif state.linear_velocity.y - was > body_kick_most:
			# The body itself struck the road hard enough to be thrown up: an edge or a ramp met side on, never
			# what driving over a crest does (the springs take that). Let it bounce no faster than it fell.
			lift = minf(lift, maxf(absf(was), soft_lift_most))
	if lift == INF and not _wheels.is_empty():
		for k in _wheels.size():
			if _wheels[k].is_in_contact() and not _feel[k].get("hard", true):
				lift = soft_lift_most
				break
	if lift == INF:
		return
	var v := state.linear_velocity
	if v.y > lift:
		v.y = lift
		state.linear_velocity = v
	if lift > wall_lift_most:
		return
	# Roll and pitch only: spinning round flat along the wall is what a real car does
	var w := state.angular_velocity
	var up := state.transform.basis.y.normalized()
	var flat := up * w.dot(up)
	var tip := w - flat
	if tip.length() > wall_roll_most:
		state.angular_velocity = flat + tip.normalized() * wall_roll_most


func _physics_process(delta: float) -> void:
	var fwd := -global_transform.basis.z
	var fwd_speed := fwd.dot(linear_velocity)
	var speed := absf(fwd_speed)

	var steer_in := 0.0
	var hand := 0.0
	if driver:
		driver.drive(delta)
		throttle_in = driver.throttle
		brake_in = driver.brake
		steer_in = driver.steer
	elif hands_off:
		throttle_in = 0.0
		brake_in = 0.0
	else:
		throttle_in = Input.get_action_strength(GameSettings.action("accelerate", player))
		brake_in = Input.get_action_strength(GameSettings.action("brake", player))
		steer_in = Input.get_axis(GameSettings.action("steer_right", player), GameSettings.action("steer_left", player))
		hand = Input.get_action_strength(GameSettings.action("handbrake", player))
	hand_in = hand

	for key in ["toggle_tc", "toggle_abs", "toggle_esp"]:
		if just_pressed(key):
			match key:
				"toggle_tc": tc_on = not tc_on
				"toggle_abs": abs_on = not abs_on
				"toggle_esp": esp_on = not esp_on

	_feel_hits(delta)
	_read_ground(delta)
	_tumble(delta)
	if held:
		_wait_on_grid(delta)
		return

	# --- Wheel Brakes (ABS eases off any wheel that starts to lock) ---
	# Held at a standstill or rolling back, the brake pedal is reverse: then it must not brake as well. The
	# accelerator stops a car that rolls backwards.
	var reversing := brake_in > 0.0 and fwd_speed <= 1.0
	var braking := 0.0 if reversing else brake_in * brake_strength
	if throttle_in > 0.0 and fwd_speed < -1.0:
		braking = throttle_in * brake_strength
	abs_active = false

	for i in 4:
		var w := _wheels[i]
		var share := brake_bias_front if i < 2 else 1.0 - brake_bias_front
		# the handbrake is not run through ABS, so it can still lock the rears
		w.brake = braking * share * _abs_factor(w, brake_in) * _brake_grip(i) + (hand * 30.0 if i > 1 else 0.0)

	_body.show_brakes(brake_in > 0.0 and fwd_speed > -1.0)

	# --- Gearbox ---
	in_reverse = reversing
	rpm = maxf(speed / wheel_radius * _total_ratio(gear) * 60.0 / TAU, idle_rpm)
	_shift_timer = maxf(_shift_timer - delta, 0.0)

	if just_pressed("toggle_manual"):
		manual = not manual

	if _shift_timer <= 0.0 and not in_reverse:
		if manual:
			if just_pressed("shift_up") and gear < gear_ratios.size():
				_shift_to(gear + 1)
			elif just_pressed("shift_down") and gear > 1:
				if rpm * gear_ratios[gear - 2] / gear_ratios[gear - 1] < redline_rpm:
					_shift_to(gear - 1)
		else:
			var down_rpm := downshift_rpm + kickdown_rpm * throttle_in

			if rpm > upshift_rpm and gear < gear_ratios.size():
				_shift_to(gear + 1)
			# Down only if the lower gear keeps the engine under the upshift point: with a wide gap between two gears
			# (the 930's four speeds) it would go straight back up, and back down, and never pull away
			elif rpm < down_rpm and gear > 1 and rpm * gear_ratios[gear - 2] / gear_ratios[gear - 1] < upshift_rpm * 0.97:
				_shift_to(gear - 1)

	# --- Engine / Reverse ---
	var drive := 0.0

	if throttle_in > 0.0:
		if fwd_speed >= -1.0:
			drive = _engine_force() * _tc_factor(hand)

	if brake_in > 0.0 and fwd_speed <= 1.0:
		drive = -brake_in * reverse_power_n * clampf(1.0 - speed / 10.0, 0.0, 1.0)     # reverse is short: about 30 km/h at most

	# --- Wheel Contacts + Drive Force ---
	contacts = 0
	_side_grip.fill(1.0)
	spinning = false

	var driven := _driven()
	# Front wheels pull where they point, so the nose runs wide when there is too much power
	var front_pull := fwd.rotated(global_basis.y, steering)

	for i in 4:
		var w := _wheels[i]
		if w.is_in_contact():
			contacts += 1
			if w in driven:
				_push(w, (front_pull if i < 2 else fwd) * _traction(i, drive / driven.size(), hand))

	_plough()

	# --- Drift: only the handbrake loosens the rear end ---
	var side := global_transform.basis.x.dot(linear_velocity)
	# Reversing, the aids keep out: they are made for a car sliding forwards (a spin backwards they still catch)
	var angle := atan2(side, maxf(fwd_speed, 0.0)) if speed > 8.0 and not reversing else 0.0
	var sliding := absf(angle) > 0.2

	var loose := hand
	var loose_rate := 8.0 if loose > _handbrake_amount else drift_recovery
	_handbrake_amount = move_toward(_handbrake_amount, loose, delta * loose_rate)

	for i in 2:
		_front[i].wheel_friction_slip = front_grip * _grip[i] * _side_grip[i]
		_rear[i].wheel_friction_slip = rear_grip * (1.0 - drift_grip_loss * _handbrake_amount) * _grip[i + 2] * (1.0 - shaken_grip * minf(shaken, 1.0)) * _side_grip[i + 2]

	# --- ESP: catches any slide that is not a handbrake drift ---
	esp_active = false
	if esp_on and contacts >= 2 and speed > 6.0 and hand == 0.0 and _handbrake_amount < 0.05:
		var esp_excess := absf(angle) - esp_angle
		if esp_excess > 0.0:
			esp_active = esp_excess > 0.02
			var b := global_transform.basis
			var allowed := signf(side) * esp_angle * maxf(fwd_speed, 0.0)
			var f := clampf((side - allowed) * mass * esp_strength, -mass * 9.0, mass * 9.0)
			apply_central_force(-b.x * f)
			var spin := angular_velocity.y
			if spin * angle < 0.0:
				spin = 0.0
			var fix := spin + signf(angle) * esp_excess * 6.0
			apply_torque(Vector3.UP * -fix * spin_guard * mass)

	# --- Spin Guard ---
	var excess := absf(angle) - deg_to_rad(drift_max_angle)

	if excess > -0.25:
		var turn := angular_velocity.y

		if turn * angle < 0.0:
			turn = 0.0

		var push := turn + signf(angle) * maxf(excess, 0.0) * 4.0
		var guard := spin_guard * (1.0 if driver else spin_guard_you)
		apply_torque(Vector3.UP * -push * guard * mass * (1.0 - minf(shaken, 1.0)))

	# --- Speed-Sensitive Steering ---
	var limit := steer_limit(speed)

	if sliding:
		limit = max_steer

	var target := steer_in * limit + damage.steer_pull()     # a knocked front wheel points off line
	var rate := steer_speed if absf(target) > absf(steering) else steer_return_speed
	if driver == null:
		rate *= lerpf(1.0, 1.0 - steer_calm, clampf(speed / steer_fade_speed, 0.0, 1.0))
	steering = move_toward(steering, target, rate * delta)

	_stay_upright()

	# --- Aero ---
	apply_force(-global_basis.y * downforce * speed * speed, global_basis * (center_of_mass + Vector3(0.0, 0.0, downforce_rear)))
	apply_central_force(-linear_velocity * linear_velocity.length() * drag * (1.0 - tow * Slipstream.strength))
	if tow > 0.0:                # the Maserati's air resistance is mostly damping (air_damping), so some of that goes too
		apply_central_force(linear_velocity * mass * air_damping * tow * Slipstream.strength * Slipstream.DAMPING_SHARE)

	# --- Reset ---
	if just_pressed("reset_car"):
		reset_upright()


## How far the front wheels turn at full lock, in radians; less the faster you go.
func steer_limit(speed: float) -> float:
	return lerpf(max_steer, min_steer, clampf(speed / steer_fade_speed, 0.0, 1.0))


## Notices crashes by the speed that is gone from one step to the next. Up and down is only landing.
func _feel_hits(delta: float) -> void:
	shaken = maxf(shaken - delta, 0.0)
	var change := linear_velocity - _last_velocity
	var jolt := change.slide(Vector3.UP)
	if _moved <= 0 and damage:
		damage.take(global_basis.inverse() * (change - Vector3.DOWN * 9.8 * delta))      # roofs dent on landing too
	_accel = lerpf(_accel, clampf(-global_basis.z.dot(linear_velocity - _last_velocity) / maxf(delta, 0.001), -20.0, 20.0), 1.0 - exp(-8.0 * delta))
	_last_velocity = linear_velocity
	if _moved > 0:
		_moved -= 1
	elif jolt.length() > hit_from:
		var strength := jolt.length()
		hit.emit(strength, -jolt.normalized())
		if strength > spin_from:              # a hard knock spins the car instead of the aids holding it straight
			shaken = maxf(shaken, clampf((strength - spin_from) * 0.12 + 0.4, 0.0, 1.6))
		if strength > tumble_from:
			tumbling = maxf(tumbling, 1.2 + (strength - tumble_from) * 0.08)
		if strength > spin_from:
			# A crumpling nose or tail takes most of a hit, so a car seldom goes end over end; rolls and spins stay
			var nose_over := global_basis.x
			angular_velocity -= nose_over * angular_velocity.dot(nose_over) * crumple


## Rolls and tumbles: digging in sideways off the road, what happens while it is left to the physics, and getting
## back on its wheels once it lies still.
func _tumble(delta: float) -> void:
	var b := global_basis
	if tumbling <= 0.0 and contacts >= 2 and road_share < 0.5 and snow < 0.5:
		var sideways := linear_velocity.dot(b.x)
		var dig := 0.0
		for i in 4:
			dig = maxf(dig, _feel[i].get("plough", 0.0) if _wheels[i].is_in_contact() else 0.0)
		var from := trip_from * (1.0 if dig >= 0.1 else 1.8)
		if dig > 0.0 and absf(sideways) > from:
			tumbling = 2.0
			shaken = maxf(shaken, 1.6)
			_digging = from * 0.5
	if _digging > 0.0 and tumbling > 0.0:
		# The wheels on the side it slides toward stop in the soft ground: they pull at ground level, below the centre
		# of mass, and the body goes on over them
		var sideways := linear_velocity.dot(b.x)
		if absf(sideways) < _digging:
			_digging = 0.0
		for i in 4:
			var w := _wheels[i]
			if w.is_in_contact() and signf(w.position.x) == signf(sideways) and not _feel[i].get("hard", true):
				var at := w.get_contact_point() - global_position - b.y * trip_low
				apply_force(-b.x * signf(sideways) * mass * 9.8 * trip_pull * 0.5, at)
	var upset := b.y.y < 0.6
	if tumbling > 0.0:
		# Still flying, rolling or sliding along on its side: not over yet
		if contacts < 2 or (upset and (linear_velocity.length() > 2.0 or angular_velocity.length() > 1.0)):
			tumbling = maxf(tumbling, 0.4)
		tumbling = maxf(tumbling - delta, 0.0)
		shaken = maxf(shaken, minf(tumbling, 1.0))
	# Tyres pull at the ground, not at the centre of mass, so a car that is already going over keeps going
	var roll := 1.0 if tumbling > 0.0 else roll_influence
	if _wheels[0].wheel_roll_influence != roll:
		for w in _wheels:
			w.wheel_roll_influence = roll
	if upset and linear_velocity.length() < 1.5 and angular_velocity.length() < 1.0:
		_lying += delta
		if _lying > lie_still:
			reset_upright()
	else:
		_lying = 0.0


## Call after putting the car somewhere else, so the change of speed is not taken for a crash.
func was_moved() -> void:
	_moved = 2
	shaken = 0.0
	tumbling = 0.0
	_digging = 0.0


## A control of this car's player that was just pressed; never when the computer drives it.
func just_pressed(action: String) -> bool:
	if driver or hands_off or (player != 0 and not action in GameSettings.P2_ACTIONS):     # player two has no keys for the aids
		return false
	return Input.is_action_just_pressed(GameSettings.action(action, player))


## Looks up the surface under each wheel. A wheel in the air keeps what it had.
func _read_ground(delta: float) -> void:
	var hard := 0
	var weather := Vector2(wetness, snow)
	var changed := weather != _read_for
	_read_for = weather
	for i in 4:
		var fresh := changed
		if _wheels[i].is_in_contact():
			var ground := _wheels[i].get_contact_body()
			var id := ground.get_instance_id() if ground else 0
			if id != _ground[i]:
				_ground[i] = id
				_feel[i] = ground.get_meta(&"feel", {}) if ground else {}
				fresh = true
		if fresh:
			_want[i] = Circuit.grip_on(_feel[i], wetness, snow)
		_grip[i] = move_toward(_grip[i], _want[i], surface_blend * delta)
		if _feel[i].get("hard", true):
			hard += 1
	road_share = hard / 4.0


## Front pair first, left before right.
func wheels() -> Array[VehicleWheel3D]:
	return _wheels


func is_on_road(w: VehicleWheel3D) -> bool:
	return _feel[_wheels.find(w)].get("hard", true)


func is_on_kerb(w: VehicleWheel3D) -> bool:
	return _feel[_wheels.find(w)].get("kerb", false)


## "grass", "sand", or "" on anything hard.
func ground_under(w: VehicleWheel3D) -> String:
	return _feel[_wheels.find(w)].get("kind", "")


func _wait_on_grid(delta: float) -> void:
	for w in _wheels:
		w.brake = brake_strength
	gear = 1
	in_reverse = false
	contacts = 4
	# The needle follows the pedal, quicker up than down. Below the shift point, so nothing changes gear at the start.
	var want := lerpf(idle_rpm, upshift_rpm * 0.8, throttle_in)
	rpm = lerpf(rpm, want, 1.0 - exp(-(7.0 if want > rpm else 3.5) * delta))
	_body.hold_brakes()
	_stay_upright()


## Pushes the car back when a kerb, a wall or a landing tips it further than tyres and springs ever would.
## After a hard crash only nose up and down: then it may roll over (_tumble), as cars do, but seldom goes end over end.
func _stay_upright() -> void:
	var b := global_basis
	var lean := atan2(b.x.y, b.y.y)                  # sideways; works past 90 degrees too
	var pitch := asin(clampf(-b.z.y, -1.0, 1.0))     # nose up or down
	var turn := Vector3.ZERO if tumbling > 0.0 else b.z * _level(lean, angular_velocity.dot(b.z), upright_free)
	if b.y.y > 0.0:                                  # on its roof only the roll back matters
		turn += b.x * _level(pitch, angular_velocity.dot(b.x), upright_free_pitch) * 0.6
	if turn != Vector3.ZERO:
		apply_torque(get_inverse_inertia_tensor().inverse() * turn)


## Turning speed to add per second, for a tilt of `angle` that changes at `rate`.
func _level(angle: float, rate: float, free_degrees: float) -> float:
	var over := absf(angle) - deg_to_rad(free_degrees)
	if over <= 0.0:
		return 0.0
	return -signf(angle) * over * upright_push - rate * upright_damping


## ABS: 1 = full brake. Lower when this wheel is slipping (skidinfo below 1 means it lost grip).
func _abs_factor(w: VehicleWheel3D, brake_in: float) -> float:
	if not abs_on or brake_in <= 0.0 or not w.is_in_contact():
		return 1.0 
	var grip := w.get_skidinfo() 
	if grip >= 0.85:
		return 1.0
	abs_active = true 
	return clampf((grip - 0.3) / 0.55, 0.2, 1.0)


## Grass and sand slow the car down. Pushes at the height of the centre of mass, so sand never trips the car over.
func _plough() -> void:
	var all := _wheels
	for i in 4:
		if not all[i].is_in_contact() or _feel[i].get("hard", true):
			continue
		var v := linear_velocity.slide(global_basis.y)
		var speed := v.length()
		if speed < 0.05:
			continue
		var slow: float = (_feel[i].roll + _feel[i].plough * speed) * minf(speed, 1.0)      # nothing left to brake at a standstill
		var arm := (all[i].global_position - global_position).slide(global_basis.y) + global_basis * Vector3(0.0, center_of_mass.y, 0.0)
		apply_force(-v / speed * slow * mass * 0.25, arm)


## Brakes are set for dry asphalt. With less grip they can do less, and a wheel that locks does worse still: ABS prevents that.
func _brake_grip(i: int) -> float:
	var g := _grip[i]
	if abs_on and g < 0.99 and brake_in > 0.5 and linear_velocity.length() > 3.0:
		abs_active = true
	return g if abs_on else g * lerpf(1.0, lock_loss, clampf((1.0 - g) * 2.0, 0.0, 1.0))


func _driven() -> Array[VehicleWheel3D]:
	if four_wheel_drive:
		return _wheels
	return _front if front_wheel_drive else _rear


## The push one driven wheel can put down: its grip times the weight on it, and under power weight moves onto the
## rear wheels. Near the limit it has less grip left sideways, and a wheel that spins has little. Traction control,
## and a computer driver's foot, keep it at the limit instead.
func _traction(i: int, force: float, hand: float) -> float:
	var front := i < 2
	var shift := clampf(_accel * (center_of_mass.y + axle_height + 0.25) / (9.8 * wheelbase), -0.25, 0.25)
	# +z is backwards: a centre of mass further back puts more weight on the rear wheels
	var rear := clampf(0.5 + center_of_mass.z / wheelbase + shift, 0.2, 0.8)
	var share := 1.0 - rear if front else rear
	var load := mass * 9.8 + downforce * linear_velocity.length_squared()        # the wings press it down too
	var most := spec.corner_accel / 9.8 * traction_share * _grip[i] * load * share * 0.5
	var used := absf(force) / maxf(most, 1.0)
	if used <= 1.0:
		_side_grip[i] = 1.0 - 0.25 * smoothstep(0.75, 1.0, used)
		return force
	if (tc_on and hand == 0.0) or driver:
		tc_active = tc_active or driver == null
		_side_grip[i] = 0.75
		return signf(force) * most
	spinning = true
	_side_grip[i] = spin_side
	return signf(force) * most * spin_loss


## TC: 1 = full power. Lower when the driven tyres spin or the car is sliding sideways.
func _tc_factor(hand: float) -> float:
	tc_active = false
	if not tc_on or hand > 0.0:
		return 1.0
	var grip := 1.0
	for w in _driven():
		if w.is_in_contact():
			grip = minf(grip, w.get_skidinfo())
	var k := 1.0
	if grip < 0.85:
		k = clampf((grip - 0.4) / 0.45, 0.2, 1.0)
	var v := linear_velocity
	var fwd_speed := -global_transform.basis.z.dot(v)
	var side_slip := absf(global_transform.basis.x.dot(v)) / maxf(absf(fwd_speed), 8.0)
	k = minf(k, clampf(1.0 - (side_slip - 0.10) * 3.0, 0.3, 1.0))
	tc_active = k < 0.97
	return k


func _push(w: VehicleWheel3D, force: Vector3) -> void:
	# Apply near ground level at the wheel so squat / dive (weight transfer) happens.
	var offset := w.global_position - global_position - global_transform.basis.y * 0.45
	apply_force(force, offset)


func _total_ratio(g: int) -> float:
	return gear_ratios[g - 1] * final_drive


func _shift_to(g: int) -> void:
	gear = g
	_shift_timer = shift_time


func _engine_force() -> float:
	if _shift_timer > 0.0:
		return 0.0   # torque cut while the gearbox changes gear
	var lookup := rpm
	if gear == 1:
		lookup = maxf(rpm, launch_rpm)
	var torque := peak_torque * _torque_factor(lookup)
	return throttle_in * torque * _total_ratio(gear) / wheel_radius * drivetrain_efficiency * damage.power()


func _torque_factor(r: float) -> float:
	if r <= torque_rpm[0]:
		return torque_share[0]
	for i in range(1, torque_rpm.size()):
		if r <= torque_rpm[i]:
			var t: float = (r - torque_rpm[i - 1]) / (torque_rpm[i] - torque_rpm[i - 1])
			return lerpf(torque_share[i - 1], torque_share[i], t)
	return 0.0


func gear_label() -> String:
	return "R" if in_reverse else str(gear)


func speed_kmh() -> float:
	return linear_velocity.length() * 3.6


func debug_text() -> String:
	return "%d km/h   gear %s   %d rpm   %s   wheels %d/4" % [roundi(speed_kmh()), gear_label(), roundi(rpm), "MANUAL" if manual else "AUTO", contacts]


func reset_upright() -> void:
	var f := -global_basis.z
	if Vector2(f.x, f.z).length() < 0.2:          # stood on its nose or tail: the roof shows which way it faced
		f = global_basis.y if global_basis.y.y < 0.0 else -global_basis.y
	var yaw := atan2(-f.x, -f.z)
	global_transform = Transform3D(Basis.from_euler(Vector3(0.0, yaw, 0.0)), global_position + Vector3.UP * 1.0)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	was_moved()
	tumbling = 0.0
	_lying = 0.0


## Back to standing still in first gear, and as new. Used when the race restarts.
func reset_state() -> void:
	was_moved()
	if damage:
		damage.repair()
	gear = 1
	rpm = idle_rpm
	in_reverse = false
	throttle_in = 0.0
	tow = 0.0
	steering = 0.0
	_shift_timer = 0.0
	_handbrake_amount = 0.0
	_grip.fill(1.0)
	_feel = [{}, {}, {}, {}]
	_want.fill(1.0)
	_ground.fill(-1)


func _ensure_inputs() -> void:
	var bindings := {
		"accelerate": [KEY_W, KEY_UP],
		"brake": [KEY_S, KEY_DOWN],
		"steer_left": [KEY_A, KEY_LEFT],
		"steer_right": [KEY_D, KEY_RIGHT],
		"handbrake": [KEY_SPACE],
		"reset_car": [KEY_R],
		"shift_up": [KEY_E],
		"shift_down": [KEY_Q],
		"toggle_manual": [KEY_M],
		"toggle_tc": [KEY_1],
		"toggle_abs": [KEY_2],
		"toggle_esp": [KEY_3],
	}
	for action in bindings:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for k in bindings[action]:
			var e := InputEventKey.new()
			e.physical_keycode = k as Key
			InputMap.action_add_event(action, e)
