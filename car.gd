class_name Car
extends VehicleBody3D
## Sim-lite car controller for Godot 4.x (GDScript).
## Suspension + sideways grip come from VehicleBody3D; acceleration, braking and
## coasting are applied as real forces (newtons) at the wheels, so no guessing units.
## Forward is -Z (Godot convention). Positive steering = left.

@export var model_scene: PackedScene          ## drag maserati_gt3.glb here
@export var model_yaw_degrees := 180.0        ## keep 180: GLB nose faces +Z, physics forward is -Z
@export var body_lift := 0.10                 ## raises the body over the wheels; lower = lower stance

@export_group("Paint")
@export var paint_color := Color(0.01, 0.01, 0.012)
@export var livery := false                   ## the race livery that comes with the model, instead of the colour
@export_range(0.0, 1.0) var paint_metallic := 0.35
@export_range(0.0, 1.0) var paint_roughness := 0.38   ## of the colour layer; the lacquer on top is smooth
@export_range(0.0, 1.0) var clearcoat := 1.0
@export_range(0.0, 1.0) var clearcoat_roughness := 0.04

@export_group("Shadow under the car")
## A soft dark patch on the road. Real light hardly reaches under a car this low, and the sun's shadow
## alone leaves it looking as if it floats, most of all when there is no sun.
@export_range(0.0, 1.0) var under_shadow := 0.92
@export var under_shadow_size := Vector2(2.75, 5.6)

@export_group("Lights")
@export var tail_glow := 0.15                 ## tail lights when not braking
@export var brake_glow := 10.0                 ## tail lights when braking
@export var tail_glow_dark := 1.6             ## tail lights with the headlights on
@export var headlight_glow := 6.0             ## how bright the lamps themselves look
@export var headlight_energy := 50.0          ## how much they light the road
@export var headlight_range := 130.0
@export var headlight_spread := 34.0          ## soft extra light on the road just ahead of the car
@export var headlight_color := Color(0.93, 0.96, 1.0)

@export_group("Layout")
@export var wheelbase := 2.75
@export var track := 1.8
@export var wheel_radius := 0.34
@export var axle_height := 0.55               ## raise/lower to change ride height
@export var car_mass := 1800.0
@export var center_of_mass_offset := Vector3(0.0, 0.25, -0.1)

@export_group("Drive (real newtons)")
@export var reverse_power_n := 4500.0        ## total push when reversing
@export var brake_force_n := 15000.0          ## total over 4 wheels (~1.2 g)
@export var brake_bias_front := 0.6
@export var handbrake_n := 6000.0
@export var coast_decel := 1.5                ## m/s^2 slowdown when no pedals pressed

@export_group("Engine & Gearbox")
@export var peak_torque := 1200.0              ## Nm
@export var idle_rpm := 1000.0
@export var redline_rpm := 7500.0
@export var upshift_rpm := 7000.0             ## auto mode
@export var launch_rpm := 3500.0              ## clutch slip in 1st gear for strong launches
@export var gear_ratios: Array[float] = [3.6, 2.4, 1.75, 1.35, 1.08, 0.88]
@export var final_drive := 3.4
@export var drivetrain_efficiency := 0.9
@export var shift_time := 0.15                ## seconds of torque cut per shift
@export var manual := false                   ## press M in-game to toggle; E = up, Q = down

@export_group("Steering")
@export var max_steer := 0.5
@export var min_steer := 0.09
@export var steer_fade_speed := 60.0
@export var steer_speed := 1.7
@export var steer_return_speed := 3.0

@export_group("Grip & Suspension")
@export var front_grip := 2.4              ## keep grip BELOW the tip-over limit; front > rear = understeer
@export var rear_grip := 2.3
@export var suspension_stiffness := 60.0
@export var suspension_max_force := 20000.0    ## newtons per wheel; too low and the outer side sinks in fast corners
@export var damping_compression := 3.0
@export var damping_relaxation := 3.6
@export var roll_influence := 0.2

@export_group("Handbrake drift")
@export var drift_grip_loss := 0.5           ## rear grip lost while the handbrake is held (higher = slidier)
@export var drift_recovery := 1.5             ## how fast rear grip returns after releasing the handbrake
@export var spin_guard := 8.0                 ## resists spinning past drift_max_angle (0 = off)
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

@export_group("Aero")
@export var downforce := 0.90
@export var downforce_rear := 0.3            ## metres behind the middle where it pushes; more = calmer tail at speed
@export var drag := 0.34

var throttle_in := 0.0
var contacts := 0
var gear := 1
var rpm := 1000.0
var in_reverse := false
var tc_active := false                        ## true while an aid is stepping in (the HUD reads these)
var abs_active := false
var esp_active := false
var _shift_timer := 0.0

const LIVERY_SCALE := 0.00111                  ## from the model file (KHR_texture_transform)
const LIVERY_OFFSET := Vector3(0.001, -0.002, 0.0)
const _TQ_RPM: Array[float] = [1000.0, 2500.0, 4000.0, 5500.0, 6500.0, 7300.0, 7800.0]
const _TQ_VAL: Array[float] = [0.6, 0.85, 1.0, 1.0, 0.93, 0.75, 0.0]
var _front: Array[VehicleWheel3D] = []
var _rear: Array[VehicleWheel3D] = []
var _handbrake_amount := 0.0
var _tail_mat: StandardMaterial3D
var _head_mat: StandardMaterial3D
var _paint_mat: StandardMaterial3D
var _livery_tex: Texture2D
var _beams: Array[SpotLight3D] = []
var _tail_light: OmniLight3D           ## red light on the road behind the car, only used in the dark
var _lights_on := false


func _ready() -> void:
	_ensure_inputs()
	can_sleep = false
	mass = car_mass
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = center_of_mass_offset

	var col := CollisionShape3D.new()
	col.shape = _body_shape()
	add_child(col)
	var slick := PhysicsMaterial.new()
	slick.friction = body_friction
	physics_material_override = slick

	var hx := track * 0.5
	var hz := wheelbase * 0.5
	_front.append(_make_wheel(Vector3(-hx, axle_height, -hz), true))
	_front.append(_make_wheel(Vector3(hx, axle_height, -hz), true))
	_rear.append(_make_wheel(Vector3(-hx, axle_height, hz), false))
	_rear.append(_make_wheel(Vector3(hx, axle_height, hz), false))

	if model_scene:
		var m := model_scene.instantiate() as Node3D
		m.rotation_degrees.y = model_yaw_degrees
		add_child(m)
		_trim_shadows(m)
		_attach_wheel_meshes(m)
		_setup_paint(m)
		_setup_tail_lights(m)
		_setup_headlights(m)
	_add_under_shadow()


## A box with its edges cut away, most of all under the nose and tail, so it slides over kerbs and along
## walls. The floor stays wide: in the hardest corners it is what the car leans on.
func _body_shape() -> ConvexPolygonShape3D:
	var pts := PackedVector3Array()
	for ring in [[0.25, 0.96, 2.05], [0.42, 1.0, 2.3], [0.80, 1.0, 2.3], [1.0, 0.8, 1.7]]:     # height, half width, half length
		for x in [-1.0, 1.0]:
			for z in [-1.0, 1.0]:
				pts.append(Vector3(x * ring[1], ring[0], z * ring[2]))
	var s := ConvexPolygonShape3D.new()
	s.points = pts
	return s


func _add_under_shadow() -> void:
	const N := 64
	var img := Image.create(N, N * 2, false, Image.FORMAT_RGBA8)
	for y in N * 2:
		for x in N:
			# Distance from a rounded box, in metres: solid under the floor, soft past the edge of the body
			var p := Vector2(x + 0.5, y + 0.5) / Vector2(N, N * 2) - Vector2(0.5, 0.5)
			p = (p * under_shadow_size).abs()
			var d := (p - Vector2(0.62, 1.95)).max(Vector2.ZERO).length()
			var a := 1.0 - smoothstep(0.0, 0.72, d)
			img.set_pixel(x, y, Color(0, 0, 0, a * a * (3.0 - 2.0 * a)))
	var patch := Decal.new()
	patch.texture_albedo = ImageTexture.create_from_image(img)
	patch.size = Vector3(under_shadow_size.x, 1.1, under_shadow_size.y)
	patch.position.y = -0.15
	patch.modulate = Color(1, 1, 1, under_shadow)
	patch.upper_fade = 0.02
	patch.lower_fade = 0.9                # gone when the car is in the air
	patch.cull_mask = 1                   # the road, not the car itself
	add_child(patch)
	for mi in find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).layers = 2



func _make_wheel(pos: Vector3, is_front: bool) -> VehicleWheel3D:
	var w := VehicleWheel3D.new()
	w.position = pos
	w.wheel_radius = wheel_radius
	w.wheel_rest_length = 0.15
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


## Gives the rear light mesh its own glowing material so it can brighten under braking.
func _setup_tail_lights(model: Node3D) -> void:
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var mat := mi.get_active_material(0) as StandardMaterial3D
		if mat == null or not "Emissive_Light_Rear" in mat.resource_name:
			continue
		_tail_mat = mat.duplicate()
		_tail_mat.emission_enabled = true
		_tail_mat.emission = Color(1.0, 0.0, 0.0)
		_tail_mat.emission_energy_multiplier = tail_glow
		mi.set_surface_override_material(0, _tail_mat)


## Only the outer shell casts a shadow (not the glass, so sun falls into the cockpit). The cockpit, engine and stickers are hidden inside it, but
## would be drawn again for every shadow pass (about half of the car's 500 000 triangles).
func _trim_shadows(model: Node3D) -> void:
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var mat := mi.get_active_material(0)
		var n := mat.resource_name if mat else ""
		if not ("Carpaint" in n or "baked_EXT" in n):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _setup_paint(model: Node3D) -> void:
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var mat := mi.get_active_material(0) as StandardMaterial3D
		if mat == null or not "Carpaint" in mat.resource_name:
			continue
		_livery_tex = mat.albedo_texture
		_paint_mat = mat.duplicate()
		_paint_mat.metallic = paint_metallic
		_paint_mat.roughness = paint_roughness
		_paint_mat.clearcoat_enabled = true
		_paint_mat.clearcoat = clearcoat
		_paint_mat.clearcoat_roughness = clearcoat_roughness
		_paint_mat.emission_enabled = false
		# The model stores the livery's coordinates about 900 times too large, with a correction that
		# the import drops. Without it the whole livery repeats on every few millimetres of the car.
		_paint_mat.uv1_scale = Vector3(LIVERY_SCALE, LIVERY_SCALE, 1.0)
		_paint_mat.uv1_offset = LIVERY_OFFSET
		_paint_mat.texture_repeat = true       # the coordinates count from -2 to -1
		_paint_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mi.set_surface_override_material(0, _paint_mat)
	set_paint(paint_color)


func set_paint(c: Color, use_livery := livery) -> void:
	livery = use_livery
	paint_color = c
	if _paint_mat:
		_paint_mat.albedo_texture = _livery_tex if livery else null
		_paint_mat.albedo_color = Color.WHITE if livery else c
		_paint_mat.metallic = 0.0 if livery else paint_metallic      # metal would dull the printed colours


func _setup_headlights(model: Node3D) -> void:
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var mat := mi.get_active_material(0) as StandardMaterial3D
		if mat == null or not "Emissive_Light_Front" in mat.resource_name:
			continue
		_head_mat = mat.duplicate()
		_head_mat.emission_enabled = true
		_head_mat.emission = headlight_color
		_head_mat.emission_energy_multiplier = 0.0
		mi.set_surface_override_material(0, _head_mat)
	for x in [-0.68, 0.68]:
		var l := SpotLight3D.new()
		l.position = Vector3(x, 0.72, -2.3)
		l.rotation_degrees = Vector3(-3.0, -signf(x) * 1.5, 0.0)     # dipped, and spread slightly outwards
		l.light_color = headlight_color
		l.light_energy = headlight_energy
		l.spot_range = headlight_range
		l.spot_angle = 30.0
		l.spot_attenuation = 1.0
		l.spot_angle_attenuation = 2.6       # higher = softer edge, so no hard pool of light on the road
		l.visible = false
		add_child(l)
		_beams.append(l)
	# Real lamps graze the road, and grazing light hardly shows on flat ground. This one shines down
	# from above the bonnet, so the driver can see the surface.
	var near := SpotLight3D.new()
	near.position = Vector3(0.0, 4.0, -2.0)
	near.rotation_degrees.x = -16.0
	near.light_color = headlight_color
	near.light_energy = headlight_spread
	near.light_specular = 0.0
	near.spot_range = 70.0
	near.spot_angle = 40.0
	near.spot_attenuation = 0.8
	near.spot_angle_attenuation = 2.6
	near.visible = false
	add_child(near)
	_beams.append(near)
	_tail_light = OmniLight3D.new()
	_tail_light.position = Vector3(0.0, 0.7, 2.9)
	_tail_light.light_color = Color(1.0, 0.08, 0.04)
	_tail_light.omni_range = 7.0
	_tail_light.light_specular = 0.0      # the lamps themselves reflect; this one would add a false spot
	_tail_light.visible = false
	add_child(_tail_light)


func set_headlights(on: bool) -> void:
	_lights_on = on
	for l in _beams:
		l.visible = on
	if _tail_light:
		_tail_light.visible = on
	if _head_mat:
		_head_mat.emission_energy_multiplier = headlight_glow if on else 0.0


## The model has all four wheels merged into one mesh each (tyre, rim, disc).
## Split them by corner and move each piece under its physics wheel, so it rolls,
## steers and follows the suspension.
func _attach_wheel_meshes(model: Node3D) -> void:
	var parts: Array = []        # [source node, surface, corner, mesh, transform]
	var tyres: Array[AABB] = [AABB(), AABB(), AABB(), AABB()]
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var mat := mi.get_active_material(0)
		if mat == null:
			continue
		var n := mat.resource_name
		if not ("Tyre" in n or "EXT_RIM" in n or "EXT_Disc" in n):
			continue
		var xf := mi.transform
		var p := mi.get_parent() as Node3D
		while p != self:
			xf = p.transform * xf
			p = p.get_parent() as Node3D
		var arrays := mi.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var split: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
		for i in range(0, indices.size(), 3):
			var c := xf * ((verts[indices[i]] + verts[indices[i + 1]] + verts[indices[i + 2]]) / 3.0)
			var corner := (1 if c.x > 0.0 else 0) + (2 if c.z > 0.0 else 0)
			for k in 3:
				split[corner].append(indices[i + k])
		for corner in 4:
			arrays[Mesh.ARRAY_INDEX] = split[corner]
			arrays[Mesh.ARRAY_CUSTOM0] = null    # unused extra UVs on the rim
			var tmp := ArrayMesh.new()
			tmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var st := SurfaceTool.new()
			st.create_from(tmp, 0)
			st.deindex()     # deindex + index drops the other wheels' vertices
			st.index()
			var mesh := st.commit()
			mesh.surface_set_material(0, mat)
			parts.append([mi, corner, mesh, xf])
			if "Tyre" in n:
				tyres[corner] = xf * mesh.get_aabb()

	var wheels := _front + _rear
	var mid_z := 0.0
	for box in tyres:
		mid_z += box.get_center().z * 0.25
	var shift := Vector3(0.0, body_lift, -mid_z)    # centre the body over the physics wheels
	model.position += shift
	for part in parts:
		var piece := MeshInstance3D.new()
		piece.mesh = part[2]
		var xf: Transform3D = part[3]
		var hub := tyres[part[1]].get_center()
		var wheel: VehicleWheel3D = wheels[part[1]]
		# centre each wheel on its axle so it rolls true; only the model's width is kept
		xf.origin += Vector3(shift.x - wheel.position.x, -hub.y, -hub.z)
		piece.transform = xf
		# of each wheel, the tyre alone gives the right shadow
		if not "Tyre" in (part[2] as Mesh).surface_get_material(0).resource_name:
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wheels[part[1]].add_child(piece)
	for part in parts:
		(part[0] as MeshInstance3D).visible = false


func _physics_process(delta: float) -> void:
	var fwd := -global_transform.basis.z
	var fwd_speed := fwd.dot(linear_velocity)
	var speed := absf(fwd_speed)

	throttle_in = Input.get_action_strength("accelerate")
	var brake_in := Input.get_action_strength("brake")
	var steer_in := Input.get_axis("steer_right", "steer_left")
	var hand := Input.get_action_strength("handbrake")

	for key in ["toggle_tc", "toggle_abs", "toggle_esp"]:
		if Input.is_action_just_pressed(key):
			match key:
				"toggle_tc": tc_on = not tc_on
				"toggle_abs": abs_on = not abs_on
				"toggle_esp": esp_on = not esp_on

	# --- Wheel Brakes (ABS eases off any wheel that starts to lock) ---
	var braking := brake_in * 35.0
	abs_active = false

	for w in _front:
		w.brake = braking * brake_bias_front * _abs_factor(w, brake_in)

	for w in _rear:
		# the handbrake is not run through ABS, so it can still lock the rears
		w.brake = braking * (1.0 - brake_bias_front) * _abs_factor(w, brake_in) + hand * 30.0

	# --- Brake Lights ---
	if _tail_mat:
		var is_braking := brake_in > 0.0 and fwd_speed > -1.0
		_tail_mat.emission_energy_multiplier = brake_glow if is_braking else (tail_glow_dark if _lights_on else tail_glow)
		_tail_light.light_energy = 2.0 if is_braking else 0.25

	# --- Gearbox ---
	in_reverse = brake_in > 0.0 and fwd_speed <= 1.0
	rpm = maxf(speed / wheel_radius * _total_ratio(gear) * 60.0 / TAU, idle_rpm)
	_shift_timer = maxf(_shift_timer - delta, 0.0)

	if Input.is_action_just_pressed("toggle_manual"):
		manual = not manual

	if _shift_timer <= 0.0 and not in_reverse:
		if manual:
			if Input.is_action_just_pressed("shift_up") and gear < gear_ratios.size():
				_shift_to(gear + 1)
			elif Input.is_action_just_pressed("shift_down") and gear > 1:
				if rpm * gear_ratios[gear - 2] / gear_ratios[gear - 1] < redline_rpm:
					_shift_to(gear - 1)
		else:
			var down_rpm := 3000.0 + 1500.0 * throttle_in

			if rpm > upshift_rpm and gear < gear_ratios.size():
				_shift_to(gear + 1)
			elif rpm < down_rpm and gear > 1:
				_shift_to(gear - 1)

	# --- Engine / Reverse ---
	var drive := 0.0

	if throttle_in > 0.0:
		if fwd_speed >= -1.0:
			drive = _engine_force() * _tc_factor(hand)

	if brake_in > 0.0 and fwd_speed <= 1.0:
		drive = -brake_in * reverse_power_n * clampf(1.0 - speed / 25.0, 0.0, 1.0)

	# --- Wheel Contacts + Drive Force ---
	contacts = 0

	for w in _front:
		if w.is_in_contact():
			contacts += 1

	for w in _rear:
		if w.is_in_contact():
			contacts += 1
			_push(w, fwd * drive * 0.5)

	# --- Drift: only the handbrake loosens the rear end ---
	var side := global_transform.basis.x.dot(linear_velocity)
	var angle := atan2(side, maxf(fwd_speed, 0.0)) if speed > 8.0 else 0.0
	var sliding := absf(angle) > 0.2

	var loose := hand
	var loose_rate := 8.0 if loose > _handbrake_amount else drift_recovery
	_handbrake_amount = move_toward(_handbrake_amount, loose, delta * loose_rate)

	for w in _rear:
		w.wheel_friction_slip = rear_grip * (1.0 - drift_grip_loss * _handbrake_amount)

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
		apply_torque(Vector3.UP * -push * spin_guard * mass)

	# --- Speed-Sensitive Steering ---
	var limit := lerpf(max_steer, min_steer, clampf(speed / steer_fade_speed, 0.0, 1.0))

	if sliding:
		limit = max_steer

	var target := steer_in * limit
	var rate := steer_speed if absf(target) > absf(steering) else steer_return_speed
	steering = move_toward(steering, target, rate * delta)

	_stay_upright()

	# --- Aero ---
	apply_force(-global_basis.y * downforce * speed * speed, global_basis * (center_of_mass + Vector3(0.0, 0.0, downforce_rear)))
	apply_central_force(-linear_velocity * linear_velocity.length() * drag)

	# --- Reset ---
	if Input.is_action_just_pressed("reset_car"):
		reset_upright()


## Pushes the car back when a kerb, a wall or a landing tips it further than tyres and springs ever would.
func _stay_upright() -> void:
	var b := global_basis
	var lean := atan2(b.x.y, b.y.y)                  # sideways; works past 90 degrees too
	var pitch := asin(clampf(-b.z.y, -1.0, 1.0))     # nose up or down
	var turn := b.z * _level(lean, angular_velocity.dot(b.z), upright_free)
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


## TC: 1 = full power. Lower when the rear tyres spin or the car is sliding sideways.
func _tc_factor(hand: float) -> float:
	tc_active = false
	if not tc_on or hand > 0.0:
		return 1.0
	var grip := 1.0
	for w in _rear:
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
	return throttle_in * torque * _total_ratio(gear) / wheel_radius * drivetrain_efficiency


func _torque_factor(r: float) -> float:
	if r <= _TQ_RPM[0]:
		return _TQ_VAL[0]
	for i in range(1, _TQ_RPM.size()):
		if r <= _TQ_RPM[i]:
			var t: float = (r - _TQ_RPM[i - 1]) / (_TQ_RPM[i] - _TQ_RPM[i - 1])
			return lerpf(_TQ_VAL[i - 1], _TQ_VAL[i], t)
	return 0.0


func gear_label() -> String:
	return "R" if in_reverse else str(gear)


func speed_kmh() -> float:
	return linear_velocity.length() * 3.6


func debug_text() -> String:
	return "%d km/h   gear %s   %d rpm   %s   wheels %d/4" % [roundi(speed_kmh()), gear_label(), roundi(rpm), "MANUAL" if manual else "AUTO", contacts]


func reset_upright() -> void:
	var yaw := global_rotation.y
	global_transform = Transform3D(Basis.from_euler(Vector3(0.0, yaw, 0.0)), global_position + Vector3.UP * 1.0)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO


## Back to standing still in first gear. Used when the race restarts.
func reset_state() -> void:
	gear = 1
	rpm = idle_rpm
	in_reverse = false
	throttle_in = 0.0
	steering = 0.0
	_shift_timer = 0.0
	_handbrake_amount = 0.0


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
