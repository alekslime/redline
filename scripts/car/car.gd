class_name Car
extends VehicleBody3D
## Sim-lite car controller for Godot 4.x (GDScript).
## Suspension + sideways grip come from VehicleBody3D; acceleration, braking and
## coasting are applied as real forces (newtons) at the wheels, so no guessing units.
## Forward is -Z (Godot convention). Positive steering = left.

signal hit(strength: float, towards: Vector3)  ## something stopped or pushed the car: m/s lost at once, and which way it lay
signal rebuilt                                ## another car was chosen; the old parts are gone

@export var spec: CarSpec                     ## which car this is (cars/*.tres); to change it later call set_spec()

@export_group("Paint")
@export var paint_color := Color(0.01, 0.01, 0.012)
@export var design := ""                      ## a race livery instead of the colour; see GameSettings.design
@export_range(0.0, 1.0) var paint_metallic := 0.35
@export_range(0.0, 1.0) var paint_roughness := 0.38   ## of the colour layer; the lacquer on top is smooth
@export_range(0.0, 1.0) var clearcoat := 1.0
@export_range(0.0, 1.0) var clearcoat_roughness := 0.04

@export_group("Shadow under the car")
## A soft dark patch on the road. Real light hardly reaches under a car this low, and the sun's shadow
## alone leaves it looking as if it floats, most of all when there is no sun.
@export_range(0.0, 1.0) var under_shadow := 0.92

@export_group("Detail")
@export_range(0.1, 1.0) var cabin_detail := 0.35     ## of the cabin, seen from behind the car. 1 = every triangle

@export_group("Lights")
@export var tail_glow := 0.15                 ## tail lights when not braking
@export var brake_glow := 10.0                 ## tail lights when braking
@export var tail_glow_dark := 1.6             ## tail lights with the headlights on
@export_range(0.0, 1.0) var headlight_on_snow := 0.35   ## the beams there, or the white ground in front is one blob
@export var headlight_glow := 6.0             ## how bright the lamps themselves look

@export_group("Drive")
@export var coast_decel := 1.5                ## m/s^2 slowdown when no pedals pressed
@export var manual := false                   ## press M in-game to toggle; E = up, Q = down

@export_group("Steering")
@export var steer_speed := 1.7
@export var steer_return_speed := 3.0

@export_group("Surface")
## What each surface does is in Circuit.FEEL. Ground without an entry counts as dry asphalt.
@export_range(0.0, 1.0) var spin_loss := 0.85    ## traction left once the driven wheels spin on a slippery surface; TC avoids it
@export_range(0.0, 1.0) var lock_loss := 0.8     ## braking left once wheels lock on a slippery surface; ABS avoids it
@export var surface_blend := 10.0             ## how fast grip follows the ground (1/s); lower = softer over kerb edges

@export_group("Crashes")
@export var hit_from := 1.6                  ## m/s lost in one step that counts as a hit
@export_range(0.0, 1.0) var shaken_grip := 0.5     ## rear grip lost for a moment after a crash with another car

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

# The car's own numbers. _read_spec() fills them from `spec`; what each one does is written in car_spec.gd.
var model_yaw_degrees: float
var body_lift: float
var paint_material: String
var tyre_material: String
var wheel_materials: Array[String]
var shadow_materials: Array[String]
var tail_material: String
var tail_picture_material: String
var head_material: String
var split_ends: Array[String]
var finishes: Dictionary
var under_shadow_size: Vector2
var headlight_position: Vector3
var headlight_energy: float
var headlight_range: float
var headlight_spread: float
var headlight_color: Color
var tail_light_position: Vector3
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
var held := false                             ## waiting on the grid: the engine revs, the car stays put
var driver: RacingDriver                     ## a computer driver; null = a player's controls
var player := 0                               ## whose controls drive it: 0 = player one, 1 = player two (GameSettings.action)
var hands_off := false                        ## a menu is open while the world runs on (online)
var throttle_in := 0.0
var brake_in := 0.0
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

const WRAPS := "res://liveries/wraps/"        ## designs that are laid around the car, see car_wrap.gdshader
const LIVERY_OFFSET := Vector3(0.001, -0.002, 0.0)    ## from the model file (KHR_texture_transform), with CarSpec.livery_scale
const SUSPENSION_REST := 0.15
const BODY := 4                                ## "corner" of parts that are not on a wheel
var _front: Array[VehicleWheel3D] = []
var _rear: Array[VehicleWheel3D] = []
var _handbrake_amount := 0.0
var snow := 0.0                               ## 1 = the ground is covered in it
var wetness := 0.0                            ## 0 dry, 1 wet road (test_track.gd sets it with the weather)
var road_share := 1.0                         ## how many of the wheels are on asphalt or kerb, 0 to 1
var _grip := PackedFloat32Array([1.0, 1.0, 1.0, 1.0])     # share of the normal grip per wheel, front pair first
var _feel: Array[Dictionary] = [{}, {}, {}, {}]           # the surface under each wheel
var _tail_mat: StandardMaterial3D
var _tail_picture_mat: StandardMaterial3D
var _head_mat: StandardMaterial3D
var _paint_mat: StandardMaterial3D
var _livery_tex: Texture2D
var _painted := {}                            # painted part -> where it sits on the car, for a wrapped livery
var _beams: Array[SpotLight3D] = []
var _cabin: Array[MeshInstance3D] = []
var _tail_light: OmniLight3D           ## red light on the road behind the car, only used in the dark
var _lights_on := false
var _popup: Node3D                     ## lamps that swing up with the lights, if the model has them
var _last_velocity := Vector3.ZERO
var _moved := 2                        ## steps in which a jump in speed means it was put somewhere, not hit


func _ready() -> void:
	_ensure_inputs()
	add_to_group(&"cars")
	can_sleep = false
	var slick := PhysicsMaterial.new()
	slick.friction = body_friction
	physics_material_override = slick
	_build()


## Turns this into another car, on the spot. Everything that points at the car keeps working.
func set_spec(new_spec: CarSpec) -> void:
	spec = new_spec
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_front.clear()
	_rear.clear()
	_beams.clear()
	_cabin.clear()
	_painted.clear()
	_tail_mat = null
	_tail_picture_mat = null
	_head_mat = null
	_paint_mat = null
	_livery_tex = null
	_popup = null
	_build()
	reset_state()
	set_headlights(_lights_on)
	rebuilt.emit()


func _read_spec() -> void:
	for p in spec.get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and p.name in self:
			set(p.name, spec.get(p.name))


func _build() -> void:
	_read_spec()
	mass = car_mass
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

	var m := (load(spec.model_path) as PackedScene).instantiate() as Node3D
	m.rotation_degrees.y = model_yaw_degrees
	add_child(m)
	_popup = m.find_child("Popup_Lamps", true, false) as Node3D
	_split_ends(m)
	_apply_finishes(m)
	_trim_shadows(m)
	_attach_wheel_meshes(m)
	_setup_paint(m)
	_setup_tail_lights(m)
	_setup_headlights(m)
	motion = CarMotion.new()
	add_child(motion)
	motion.setup(self, m)
	_add_under_shadow()
	if light:
		_slim_down(m)
	else:
		_simplify_cabin(m)
	# The garage shows the car while time stands still, so it can't sink onto its springs by itself
	for w in _front + _rear:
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


## The cabin is a third of the car's triangles. From behind it is only seen through dark glass.
func _simplify_cabin(model: Node3D) -> void:
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mat := (node as MeshInstance3D).get_active_material(0)
		if mat and _is_cabin(mat.resource_name):
			_cabin.append(node as MeshInstance3D)
	set_cabin_detail(false)


func _is_cabin(mname: String) -> bool:
	return spec.cabin_materials.any(func(start: String) -> bool: return mname.begins_with(start))


## The garage and the cockpit camera want every detail.
func set_cabin_detail(full: bool) -> void:
	for mi in _cabin:
		mi.lod_bias = 1.0 if full else cabin_detail


## What an opponent can do without: the cabin from further away, fine shadows, and detail you can't see in a race.
func _slim_down(model: Node3D) -> void:
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var mat := mi.get_active_material(0)
		var mname := mat.resource_name if mat else ""
		mi.lod_bias = 0.35
		if _is_cabin(mname):
			mi.visibility_range_end = 14.0
		if not _any_in([paint_material], mname):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _add_under_shadow() -> void:
	const N := 64
	var core := under_shadow_size * 0.5 - Vector2(0.755, 0.85)
	var img := Image.create(N, N * 2, false, Image.FORMAT_RGBA8)
	for y in N * 2:
		for x in N:
			# Distance from a rounded box, in metres: solid under the floor, soft past the edge of the body
			var p := Vector2(x + 0.5, y + 0.5) / Vector2(N, N * 2) - Vector2(0.5, 0.5)
			p = (p * under_shadow_size).abs()
			var d := (p - core).max(Vector2.ZERO).length()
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


func _split_ends(model: Node3D) -> void:
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var mat := mi.get_active_material(0)
		if mat == null or not mat.resource_name in split_ends:
			continue
		var xf := _to_car(mi)
		var arrays := mi.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var halves := {"_Front": PackedInt32Array(), "_Rear": PackedInt32Array()}
		for i in range(0, indices.size(), 3):
			var end := "_Front" if (xf * verts[indices[i]]).z < 0.0 else "_Rear"
			for k in 3:
				halves[end].append(indices[i + k])
		for end in halves:
			if halves[end].is_empty():
				continue
			var half := MeshInstance3D.new()
			var named := mat.duplicate()
			named.resource_name = mat.resource_name + end
			half.mesh = _sub_mesh(arrays, halves[end], named)
			half.transform = mi.transform
			mi.add_sibling(half)
		mi.get_parent().remove_child(mi)
		mi.queue_free()


static var _cut := {}          # name -> finished mesh, so ten cars of one kind share their wheels


## A new mesh from some of the triangles of another. With a name it is made once, with simpler versions for further away.
func _sub_mesh(arrays: Array, indices: PackedInt32Array, mat: Material, called := "") -> ArrayMesh:
	if _cut.has(called):
		return _cut[called]
	arrays[Mesh.ARRAY_INDEX] = indices
	arrays[Mesh.ARRAY_CUSTOM0] = null    # unused extra UVs on the Maserati's rim
	var tmp := ArrayMesh.new()
	tmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var st := SurfaceTool.new()
	st.create_from(tmp, 0)
	st.deindex()     # deindex + index drops the vertices of the other triangles
	st.index()
	if called == "":
		var mesh := st.commit()
		mesh.surface_set_material(0, mat)
		return mesh
	var detailed := ImporterMesh.new()
	detailed.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays(), [], {}, mat, mat.resource_name)
	detailed.generate_lods(60.0, 0.0, [])
	_cut[called] = detailed.get_mesh()
	return _cut[called]


## Some models come with flat or black materials where there should be chrome, glass or red plastic.
func _apply_finishes(model: Node3D) -> void:
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var mat := mi.get_active_material(0) as StandardMaterial3D
		if mat == null or not finishes.has(mat.resource_name):
			continue
		var f: Array = finishes[mat.resource_name]
		mat = mat.duplicate()
		mat.albedo_color = f[0]
		if not _is(tyre_material, mat.resource_name):      # the tread keeps its picture
			mat.albedo_texture = null
		mat.metallic = f[1]
		mat.roughness = f[2]
		mi.set_surface_override_material(0, mat)


## Gives the rear light mesh its own glowing material so it can brighten under braking.
func _setup_tail_lights(model: Node3D) -> void:
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var mat := mi.get_active_material(0) as StandardMaterial3D
		if mat == null:
			continue
		if tail_picture_material != "" and _is(tail_picture_material, mat.resource_name):
			_tail_picture_mat = mat.duplicate()
			_tail_picture_mat.emission_enabled = true
			_tail_picture_mat.emission = Color(1.0, 0.04, 0.02)
			_tail_picture_mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
			_tail_picture_mat.emission_texture = mat.albedo_texture
			mi.set_surface_override_material(0, _tail_picture_mat)
			_glow_tail(tail_glow)
			continue
		if not _is(tail_material, mat.resource_name):
			continue
		_tail_mat = mat.duplicate()
		_tail_mat.emission_enabled = true
		_tail_mat.emission = Color(1.0, 0.0, 0.0)
		_tail_mat.emission_energy_multiplier = tail_glow
		mi.set_surface_override_material(0, _tail_mat)


func _glow_tail(energy: float) -> void:
	if _tail_mat:
		_tail_mat.emission_energy_multiplier = energy
	if _tail_picture_mat:
		_tail_picture_mat.emission_energy_multiplier = energy


## Only the outer shell casts a shadow (not the glass, so sun falls into the cockpit). The cockpit, engine and stickers are hidden inside it, but
## would be drawn again for every shadow pass (about half of the car's 500 000 triangles).
func _trim_shadows(model: Node3D) -> void:
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var mat := mi.get_active_material(0)
		var n := mat.resource_name if mat else ""
		if not _any_in(shadow_materials, n):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _any_in(parts: Array[String], text: String) -> bool:
	for p in parts:
		if _is(p, text):
			return true
	return false


## Whether a material name from the car's file means this material.
func _is(part: String, text: String) -> bool:
	return text == part.trim_suffix("$") if part.ends_with("$") else part in text


func _setup_paint(model: Node3D) -> void:
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var mat := mi.get_active_material(0) as StandardMaterial3D
		if mat == null or not _is(paint_material, mat.resource_name):
			continue
		if _paint_mat == null:
			_paint_mat = _make_paint(mat)
		mi.set_surface_override_material(0, _paint_mat)
		_painted[mi] = _to_car(mi)
	set_paint(paint_color)


func _make_paint(mat: StandardMaterial3D) -> StandardMaterial3D:
	var p := mat.duplicate() as StandardMaterial3D
	p.metallic = paint_metallic
	p.roughness = paint_roughness
	p.metallic_specular = maxf(p.metallic_specular, 0.5)     # some models switch the shine off
	p.clearcoat_enabled = true
	p.clearcoat = clearcoat
	p.clearcoat_roughness = clearcoat_roughness
	p.emission_enabled = false
	if spec.has_livery:
		_livery_tex = mat.albedo_texture
		if spec.livery_scale != 1.0:
			p.uv1_scale = Vector3(spec.livery_scale, spec.livery_scale, 1.0)
			p.uv1_offset = LIVERY_OFFSET
		p.texture_repeat = true       # the coordinates count from -2 to -1
		p.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return p


func set_paint(c: Color, new_design := design) -> void:
	var wrapped := new_design.begins_with(WRAPS)
	design = new_design if spec.has_livery or wrapped else ""
	for mi: MeshInstance3D in _painted:
		mi.set_surface_override_material(0, _wrap_for(mi) if wrapped else _paint_mat)
	if wrapped:
		paint_color = c
		return
	var livery := design != ""
	paint_color = c
	if _paint_mat:
		_paint_mat.albedo_texture = (_livery_tex if design == "model" else load(design)) if livery else null
		_paint_mat.albedo_color = Color.WHITE if livery else c
		_paint_mat.metallic = 0.0 if livery else paint_metallic      # metal would dull the printed colours


## Every part needs its own material, as each has its own place on the car.
func _wrap_for(part: MeshInstance3D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.resource_name = _paint_mat.resource_name
	m.shader = load("res://shaders/car_wrap.gdshader")
	m.set_shader_parameter("to_car", _painted[part])
	m.set_shader_parameter("size", spec.wrap_scale)
	m.set_shader_parameter("wrap", load(design))
	m.set_shader_parameter("coat", clearcoat)
	m.set_shader_parameter("coat_roughness", clearcoat_roughness)
	return m


func _setup_headlights(model: Node3D) -> void:
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var mat := mi.get_active_material(0) as StandardMaterial3D
		if mat == null or not _is(head_material, mat.resource_name):
			continue
		if _head_mat == null:
			_head_mat = mat.duplicate()
			_head_mat.emission_enabled = true
			_head_mat.emission = headlight_color
			_head_mat.emission_energy_multiplier = 0.0
			if spec.head_picture:
				_head_mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
				_head_mat.emission_texture = mat.albedo_texture
		mi.set_surface_override_material(0, _head_mat)
	for x in [-headlight_position.x, headlight_position.x]:
		var l := SpotLight3D.new()
		l.position = Vector3(x, headlight_position.y, headlight_position.z)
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
	_tail_light.position = tail_light_position
	_tail_light.light_color = Color(1.0, 0.08, 0.04)
	_tail_light.omni_range = 7.0
	_tail_light.light_specular = 0.0      # the lamps themselves reflect; this one would add a false spot
	_tail_light.visible = false
	add_child(_tail_light)


func set_headlights(on: bool) -> void:
	_lights_on = on
	for l in _beams:
		l.light_energy = (headlight_spread if l == _beams.back() else headlight_energy) * lerpf(1.0, headlight_on_snow, snow)
		l.visible = on and not light      # an opponent's lamps glow, but lighting the road nine times over costs 6 ms
	if _tail_light:
		_tail_light.visible = on and not light
	if _popup:
		_popup.rotation_degrees.x = spec.popup_degrees if on else 0.0
	if _head_mat:
		_head_mat.emission_energy_multiplier = headlight_glow if on else 0.0


## The box around each of the four tyres, in car space.
func _tyre_boxes(model: Node3D) -> Array[AABB]:
	var boxes: Array = [null, null, null, null]
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var mat := mi.get_active_material(0)
		if mat == null or not _is(tyre_material, mat.resource_name):
			continue
		var xf := _to_car(mi)
		for v: Vector3 in mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var c := xf * v
			var i := (1 if c.x > 0.0 else 0) + (2 if c.z > 0.0 else 0)
			boxes[i] = AABB(c, Vector3.ZERO) if boxes[i] == null else boxes[i].expand(c)
	var out: Array[AABB] = []
	out.assign(boxes)
	return out


func _to_car(node: Node3D) -> Transform3D:
	var xf := node.transform
	var p := node.get_parent() as Node3D
	while p != self:
		xf = p.transform * xf
		p = p.get_parent() as Node3D
	return xf


## The model has all four wheels merged into one mesh each (tyre, rim, disc).
## Split them by corner and move each piece under its physics wheel, so it rolls,
## steers and follows the suspension.
func _attach_wheel_meshes(model: Node3D) -> void:
	var parts: Array = []        # [source node, corner, mesh, transform]
	var tyres := _tyre_boxes(model)
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var mat := mi.get_active_material(0)
		if mat == null:
			continue
		var n := mat.resource_name
		if not _any_in(wheel_materials, n):
			continue
		var xf := _to_car(mi)
		var arrays := mi.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var split: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
		for i in range(0, indices.size(), 3):
			var c := xf * ((verts[indices[i]] + verts[indices[i + 1]] + verts[indices[i + 2]]) / 3.0)
			var corner := (1 if c.x > 0.0 else 0) + (2 if c.z > 0.0 else 0)
			# A badge or trim that only shares the rims' material stays on the body
			var off := c - tyres[corner].get_center()
			if Vector2(off.y, off.z).length() > tyres[corner].size.y * 0.55:
				corner = BODY
			for k in 3:
				split[corner].append(indices[i + k])
		if split[BODY].size() == indices.size():
			continue          # nothing of it belongs to a wheel
		for corner in 5:
			if split[corner].is_empty():
				continue
			var mesh := _sub_mesh(arrays, split[corner], mat, "%s %s %d" % [spec.model_path, mi.name, corner])
			if corner == BODY:
				var rest := MeshInstance3D.new()
				rest.mesh = mesh
				rest.transform = mi.transform
				rest.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.add_sibling(rest)
			else:
				parts.append([mi, corner, mesh, xf])

	var all := _front + _rear
	var mid := Vector3.ZERO
	for box in tyres:
		mid += box.get_center() * 0.25
	var shift := Vector3(-mid.x, body_lift, -mid.z)    # centre the body over the physics wheels
	model.position += shift
	for part in parts:
		var piece := MeshInstance3D.new()
		piece.mesh = part[2]
		var xf: Transform3D = part[3]
		var hub := tyres[part[1]].get_center()
		var wheel: VehicleWheel3D = all[part[1]]
		# centre each wheel on its axle so it rolls true; only the model's width is kept
		xf.origin += Vector3(shift.x - wheel.position.x, -hub.y, -hub.z)
		piece.transform = xf
		# of each wheel, the tyre alone gives the right shadow
		if not _is(tyre_material, (part[2] as Mesh).surface_get_material(0).resource_name):
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		all[part[1]].add_child(piece)
	for part in parts:
		(part[0] as MeshInstance3D).visible = false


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
	if held:
		_wait_on_grid(delta)
		return

	# --- Wheel Brakes (ABS eases off any wheel that starts to lock) ---
	var braking := brake_in * brake_strength
	abs_active = false

	for w in _front:
		w.brake = braking * brake_bias_front * _abs_factor(w, brake_in) * _brake_grip(w)

	for w in _rear:
		# the handbrake is not run through ABS, so it can still lock the rears
		w.brake = braking * (1.0 - brake_bias_front) * _abs_factor(w, brake_in) * _brake_grip(w) + hand * 30.0

	# --- Brake Lights ---
	if _tail_mat:
		var is_braking := brake_in > 0.0 and fwd_speed > -1.0
		_glow_tail(brake_glow if is_braking else (tail_glow_dark if _lights_on else tail_glow))
		_tail_light.light_energy = 2.0 if is_braking else 0.25

	# --- Gearbox ---
	in_reverse = brake_in > 0.0 and fwd_speed <= 1.0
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

	var driven := _driven()
	# Front wheels pull where they point, so the nose runs wide when there is too much power
	var front_pull := fwd.rotated(global_basis.y, steering)

	for w in _front + _rear:
		if w.is_in_contact():
			contacts += 1
			if w in driven:
				_push(w, (front_pull if w in _front else fwd) * _traction(w, drive / driven.size(), hand))

	_plough()

	# --- Drift: only the handbrake loosens the rear end ---
	var side := global_transform.basis.x.dot(linear_velocity)
	var angle := atan2(side, maxf(fwd_speed, 0.0)) if speed > 8.0 else 0.0
	var sliding := absf(angle) > 0.2

	var loose := hand
	var loose_rate := 8.0 if loose > _handbrake_amount else drift_recovery
	_handbrake_amount = move_toward(_handbrake_amount, loose, delta * loose_rate)

	for i in 2:
		_front[i].wheel_friction_slip = front_grip * _grip[i]
		_rear[i].wheel_friction_slip = rear_grip * (1.0 - drift_grip_loss * _handbrake_amount) * _grip[i + 2] * (1.0 - shaken_grip * minf(shaken, 1.0))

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
		apply_torque(Vector3.UP * -push * spin_guard * mass * (1.0 - minf(shaken, 1.0)))

	# --- Speed-Sensitive Steering ---
	var limit := steer_limit(speed)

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
	if just_pressed("reset_car"):
		reset_upright()


## How far the front wheels turn at full lock, in radians; less the faster you go.
func steer_limit(speed: float) -> float:
	return lerpf(max_steer, min_steer, clampf(speed / steer_fade_speed, 0.0, 1.0))


## Notices crashes by the speed that is gone from one step to the next. Up and down is only landing.
func _feel_hits(delta: float) -> void:
	shaken = maxf(shaken - delta, 0.0)
	var jolt := (linear_velocity - _last_velocity).slide(Vector3.UP)
	_last_velocity = linear_velocity
	if _moved > 0:
		_moved -= 1
	elif jolt.length() > hit_from:
		hit.emit(jolt.length(), -jolt.normalized())


## Call after putting the car somewhere else, so the change of speed is not taken for a crash.
func was_moved() -> void:
	_moved = 2
	shaken = 0.0


## A control of this car's player that was just pressed; never when the computer drives it.
func just_pressed(action: String) -> bool:
	if driver or hands_off or (player != 0 and not action in GameSettings.P2_ACTIONS):     # player two has no keys for the aids
		return false
	return Input.is_action_just_pressed(GameSettings.action(action, player))


## Looks up the surface under each wheel. A wheel in the air keeps what it had.
func _read_ground(delta: float) -> void:
	var hard := 0
	var all := _front + _rear
	for i in 4:
		if all[i].is_in_contact():
			var ground := all[i].get_contact_body()
			_feel[i] = ground.get_meta(&"feel", {}) if ground else {}
		var want := Circuit.grip_on(_feel[i], wetness, snow)
		_grip[i] = move_toward(_grip[i], want, surface_blend * delta)
		if _feel[i].get("hard", true):
			hard += 1
	road_share = hard / 4.0


## Front pair first, left before right.
func wheels() -> Array[VehicleWheel3D]:
	return _front + _rear


func is_on_road(w: VehicleWheel3D) -> bool:
	return _feel[(_front + _rear).find(w)].get("hard", true)


func is_on_kerb(w: VehicleWheel3D) -> bool:
	return _feel[(_front + _rear).find(w)].get("kerb", false)


## "grass", "sand", or "" on anything hard.
func ground_under(w: VehicleWheel3D) -> String:
	return _feel[(_front + _rear).find(w)].get("kind", "")


func _wait_on_grid(delta: float) -> void:
	for w in _front + _rear:
		w.brake = brake_strength
	gear = 1
	in_reverse = false
	contacts = 4
	# The needle follows the pedal, quicker up than down. Below the shift point, so nothing changes gear at the start.
	var want := lerpf(idle_rpm, upshift_rpm * 0.8, throttle_in)
	rpm = lerpf(rpm, want, 1.0 - exp(-(7.0 if want > rpm else 3.5) * delta))
	_glow_tail(brake_glow)
	_stay_upright()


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


## Grass and sand slow the car down. Pushes at the height of the centre of mass, so sand never trips the car over.
func _plough() -> void:
	var all := _front + _rear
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
func _brake_grip(w: VehicleWheel3D) -> float:
	var g := _grip[(_front + _rear).find(w)]
	if abs_on and g < 0.99 and brake_in > 0.5 and linear_velocity.length() > 3.0:
		abs_active = true
	return g if abs_on else g * lerpf(1.0, lock_loss, clampf((1.0 - g) * 2.0, 0.0, 1.0))


func _driven() -> Array[VehicleWheel3D]:
	if four_wheel_drive:
		return _front + _rear
	return _front if front_wheel_drive else _rear


## The push one driven wheel can put down. On dry asphalt that is everything the engine gives, as it always was.
func _traction(w: VehicleWheel3D, force: float, hand: float) -> float:
	var g := _grip[(_front + _rear).find(w)]
	if g > 0.99:
		return force
	var most := (front_grip if w in _front else rear_grip) * g * mass * 9.8 * 0.28
	if absf(force) <= most:
		return force
	if tc_on and hand == 0.0:
		tc_active = true
	else:
		most *= spin_loss
	return signf(force) * most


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
	return throttle_in * torque * _total_ratio(gear) / wheel_radius * drivetrain_efficiency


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
	var yaw := global_rotation.y
	global_transform = Transform3D(Basis.from_euler(Vector3(0.0, yaw, 0.0)), global_position + Vector3.UP * 1.0)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO


## Back to standing still in first gear. Used when the race restarts.
func reset_state() -> void:
	was_moved()
	gear = 1
	rpm = idle_rpm
	in_reverse = false
	throttle_in = 0.0
	steering = 0.0
	_shift_timer = 0.0
	_handbrake_amount = 0.0
	_grip.fill(1.0)
	_feel = [{}, {}, {}, {}]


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
