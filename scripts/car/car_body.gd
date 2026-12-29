class_name CarBody
extends Node3D
## What a car looks like: its model, paint and livery, lamps, the dark patch under it and how much detail is drawn.
## car.gd makes a new one whenever it becomes another car. The colour itself is kept in car.gd (paint_color, design).

@export_group("Paint")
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
@export var tail_glow_dark := 1.6             ## tail lights with the headlights on
@export_range(0.0, 1.0) var headlight_on_snow := 0.35   ## the beams there, or the white ground in front is one blob
@export var headlight_glow := 6.0             ## how bright the lamps themselves look

const WRAPS := "res://liveries/wraps/"        ## designs that are laid around the car, see car_wrap.gdshader
const LIVERY_OFFSET := Vector3(0.001, -0.002, 0.0)    ## from the model file (KHR_texture_transform), with CarSpec.livery_scale

var _car: Car
var _spec: CarSpec
var _tail_mat: StandardMaterial3D
var _tail_picture_mat: StandardMaterial3D
var _head_mat: StandardMaterial3D
var _paint_mat: StandardMaterial3D
var _livery_tex: Texture2D
var _painted := {}                     # painted part -> where it sits on the car, for a wrapped livery
var _beams: Array[SpotLight3D] = []
var _cabin: Array[MeshInstance3D] = []
var _tail_light: OmniLight3D           # red light on the road behind the car, only used in the dark
var _popup: Node3D                     # lamps that swing up with the lights, if the model has them
var _lights_on := false
var _glowing := -1.0                   # the tail lamps now


## Builds everything. The car's wheels have to be there already; returns the model, for car_motion.gd.
func setup(car: Car) -> Node3D:
	_car = car
	_spec = car.spec
	var m := (load(_spec.model_path) as PackedScene).instantiate() as Node3D
	m.rotation_degrees.y = _spec.model_yaw_degrees
	add_child(m)
	_popup = m.find_child("Popup_Lamps", true, false) as Node3D
	CarParts.split_at_both_ends(car, m)
	_apply_finishes(m)
	_trim_shadows(m)
	CarParts.hang_wheels(car, m)
	if car.light:
		CarParts.join(car, m, _popup)
		_apply_finishes(m)
		_trim_shadows(m)
	_setup_paint(m)
	_setup_tail_lights(m)
	_setup_headlights(m)
	return m


## The last touches, once car_motion.gd has added its parts too.
func finish(model: Node3D) -> void:
	_add_under_shadow()
	if _car.light:
		_slim_down(model)
	else:
		_simplify_cabin(model)


## Called every step while the car drives.
func show_brakes(braking: bool) -> void:
	if _tail_mat == null:
		return
	_glow_tail(_spec.brake_glow if braking else (tail_glow_dark if _lights_on else tail_glow))
	_tail_light.light_energy = 2.0 if braking else 0.25


## On the grid the foot is on the brake.
func hold_brakes() -> void:
	_glow_tail(_spec.brake_glow)


## The cabin is a third of the car's triangles. From behind it is only seen through dark glass.
func _simplify_cabin(model: Node3D) -> void:
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mat := (node as MeshInstance3D).get_active_material(0)
		if mat and _is_cabin(mat.resource_name):
			_cabin.append(node as MeshInstance3D)
	set_cabin_detail(false)


func _is_cabin(mname: String) -> bool:
	return _spec.cabin_materials.any(func(start: String) -> bool: return mname.begins_with(start))


## The parts that dent in a crash (car_damage.gd), and where they sit on the car: all but the cabin and the lamps
## that swing up. The wheels and what turns with them hang under the physics wheels, not here.
func outside_parts() -> Dictionary:
	var out := {}
	for node in find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var mat := mi.get_active_material(0)
		if (mat and _is_cabin(mat.resource_name)) or (_popup and (mi == _popup or _popup.is_ancestor_of(mi))):
			continue
		out[mi] = CarParts.to_car(mi, _car)
	return out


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
		if not CarParts.any_in([_spec.paint_material], mname):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _add_under_shadow() -> void:
	const N := 64
	var core := _spec.under_shadow_size * 0.5 - Vector2(0.755, 0.85)
	var img := Image.create(N, N * 2, false, Image.FORMAT_RGBA8)
	for y in N * 2:
		for x in N:
			# Distance from a rounded box, in metres: solid under the floor, soft past the edge of the body
			var p := Vector2(x + 0.5, y + 0.5) / Vector2(N, N * 2) - Vector2(0.5, 0.5)
			p = (p * _spec.under_shadow_size).abs()
			var d := (p - core).max(Vector2.ZERO).length()
			var a := 1.0 - smoothstep(0.0, 0.72, d)
			img.set_pixel(x, y, Color(0, 0, 0, a * a * (3.0 - 2.0 * a)))
	var patch := Decal.new()
	patch.texture_albedo = ImageTexture.create_from_image(img)
	patch.size = Vector3(_spec.under_shadow_size.x, 1.1, _spec.under_shadow_size.y)
	patch.position.y = -0.15
	patch.modulate = Color(1, 1, 1, under_shadow)
	patch.upper_fade = 0.02
	patch.lower_fade = 0.9                # gone when the car is in the air
	patch.cull_mask = 1                   # the road, not the car itself
	add_child(patch)
	for mi in _car.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).layers = 2


## Some models come with flat or black materials where there should be chrome, glass or red plastic.
func _apply_finishes(model: Node3D) -> void:
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var mat := mi.get_active_material(0) as StandardMaterial3D
		if mat == null or not _spec.finishes.has(mat.resource_name):
			continue
		var f: Array = _spec.finishes[mat.resource_name]
		mat = mat.duplicate()
		mat.albedo_color = f[0]
		if not CarParts.matches(_spec.tyre_material, mat.resource_name):      # the tread keeps its picture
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
		if _spec.tail_picture_material != "" and CarParts.matches(_spec.tail_picture_material, mat.resource_name):
			_tail_picture_mat = mat.duplicate()
			_tail_picture_mat.emission_enabled = true
			_tail_picture_mat.emission = Color(1.0, 0.04, 0.02)
			_tail_picture_mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
			_tail_picture_mat.emission_texture = mat.albedo_texture
			mi.set_surface_override_material(0, _tail_picture_mat)
			_tail_picture_mat.emission_energy_multiplier = tail_glow
			continue
		if not CarParts.matches(_spec.tail_material, mat.resource_name):
			continue
		_tail_mat = mat.duplicate()
		_tail_mat.emission_enabled = true
		_tail_mat.emission = Color(1.0, 0.0, 0.0)
		_tail_mat.emission_energy_multiplier = tail_glow
		mi.set_surface_override_material(0, _tail_mat)


func _glow_tail(energy: float) -> void:
	if energy == _glowing:
		return
	_glowing = energy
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
		if not CarParts.any_in(_spec.shadow_materials, n):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _setup_paint(model: Node3D) -> void:
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var mat := mi.get_active_material(0) as StandardMaterial3D
		if mat == null or not CarParts.matches(_spec.paint_material, mat.resource_name):
			continue
		if _paint_mat == null:
			_paint_mat = _make_paint(mat)
		mi.set_surface_override_material(0, _paint_mat)
		_painted[mi] = CarParts.to_car(mi, _car)
	set_paint(_car.paint_color, _car.design)


func _make_paint(mat: StandardMaterial3D) -> StandardMaterial3D:
	var p := mat.duplicate() as StandardMaterial3D
	p.metallic = paint_metallic
	p.roughness = paint_roughness
	p.metallic_specular = maxf(p.metallic_specular, 0.5)     # some models switch the shine off
	p.clearcoat_enabled = true
	p.clearcoat = clearcoat
	p.clearcoat_roughness = clearcoat_roughness
	p.emission_enabled = false
	if _spec.has_livery:
		_livery_tex = mat.albedo_texture
		if _spec.livery_scale != 1.0:
			p.uv1_scale = Vector3(_spec.livery_scale, _spec.livery_scale, 1.0)
			p.uv1_offset = LIVERY_OFFSET
		p.texture_repeat = true       # the coordinates count from -2 to -1
		p.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return p


func set_paint(c: Color, new_design: String) -> void:
	var wrapped := new_design.begins_with(WRAPS)
	var version := new_design.ends_with(".tres")       # a version of the car: its model wears its own design
	_car.design = new_design if _spec.has_livery or wrapped or version else ""
	for mi: MeshInstance3D in _painted:
		mi.set_surface_override_material(0, _wrap_for(mi) if wrapped else _paint_mat)
	if wrapped:
		_car.paint_color = c
		return
	var livery := _car.design != ""
	_car.paint_color = c
	if _paint_mat:
		_paint_mat.albedo_texture = (_livery_tex if _car.design == "model" or version else load(_car.design)) if livery else null
		_paint_mat.albedo_color = Color.WHITE if livery else c
		_paint_mat.metallic = 0.0 if livery else paint_metallic      # metal would dull the printed colours


## Every part needs its own material, as each has its own place on the car.
func _wrap_for(part: MeshInstance3D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.resource_name = _paint_mat.resource_name
	m.shader = load("res://shaders/car_wrap.gdshader")
	m.set_shader_parameter("to_car", _painted[part])
	m.set_shader_parameter("size", _spec.wrap_scale)
	m.set_shader_parameter("wrap", load(_car.design))
	m.set_shader_parameter("coat", clearcoat)
	m.set_shader_parameter("coat_roughness", clearcoat_roughness)
	return m


func _setup_headlights(model: Node3D) -> void:
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var mat := mi.get_active_material(0) as StandardMaterial3D
		if mat == null or not CarParts.matches(_spec.head_material, mat.resource_name):
			continue
		if _head_mat == null:
			_head_mat = mat.duplicate()
			_head_mat.emission_enabled = true
			_head_mat.emission = _spec.headlight_color
			_head_mat.emission_energy_multiplier = 0.0
			if _spec.head_picture:
				_head_mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
				_head_mat.emission_texture = mat.albedo_texture
		mi.set_surface_override_material(0, _head_mat)
	for x in [-_spec.headlight_position.x, _spec.headlight_position.x]:
		var l := SpotLight3D.new()
		l.position = Vector3(x, _spec.headlight_position.y, _spec.headlight_position.z)
		l.rotation_degrees = Vector3(-3.0, -signf(x) * 1.5, 0.0)     # dipped, and spread slightly outwards
		l.light_color = _spec.headlight_color
		l.light_energy = _spec.headlight_energy
		l.spot_range = _spec.headlight_range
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
	near.light_color = _spec.headlight_color
	near.light_energy = _spec.headlight_spread
	near.light_specular = 0.0
	near.spot_range = 70.0
	near.spot_angle = 40.0
	near.spot_attenuation = 0.8
	near.spot_angle_attenuation = 2.6
	near.visible = false
	add_child(near)
	_beams.append(near)
	_tail_light = OmniLight3D.new()
	_tail_light.position = _spec.tail_light_position
	_tail_light.light_color = Color(1.0, 0.08, 0.04)
	_tail_light.omni_range = 7.0
	_tail_light.light_specular = 0.0      # the lamps themselves reflect; this one would add a false spot
	_tail_light.visible = false
	add_child(_tail_light)


func set_headlights(on: bool) -> void:
	_lights_on = on
	for l in _beams:
		l.light_energy = (_spec.headlight_spread if l == _beams.back() else _spec.headlight_energy) * lerpf(1.0, headlight_on_snow, _car.snow)
		l.visible = on and not _car.light      # an opponent's lamps glow, but lighting the road nine times over costs 6 ms
	if _tail_light:
		_tail_light.visible = on and not _car.light
	if _popup:
		_popup.rotation_degrees.x = _spec.popup_degrees if on else 0.0
	if _head_mat:
		_head_mat.emission_energy_multiplier = headlight_glow if on else 0.0
