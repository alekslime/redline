class_name Showroom
extends Node3D
## The studio of the car selection: an empty grey room with no walls to see. The floor has the grey of the
## background and fades into it, so the car stands in endless grey under a soft light from above, with a soft shadow
## below it; long lamps that are never seen give the paint its reflections. It is set up around the car where it
## stands, and the world outside is hidden, so the car never moves and nothing has to load. game.gd opens and closes it.

@export var radius := 9.5                        ## metres from the car to where the camera may stand (make_pictures.gd)
@export var grey := 0.48                         ## the background, 0 = black, 1 = white
@export var top_light := 0.6                     ## from above, with the shadow
@export var side_light := 0.35                   ## from the front right, for the shape of the body
@export var air_light := 0.55                    ## everywhere, so nothing is black
@export var strip_light := 8.0                   ## long soft lamps, only seen as reflections in the paint
@export var fog_from := 16.0                     ## metres; from here the floor fades into the background
@export var fog_to := 40.0

var environment := Environment.new()
var _built := false
var _floor: MeshInstance3D
var _top: DirectionalLight3D
var _side: DirectionalLight3D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var back := Color(grey, grey, grey)
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = back
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.WHITE
	environment.ambient_light_energy = air_light
	var lamps := ShaderMaterial.new()
	lamps.shader = preload("res://shaders/stage_lamps.gdshader")
	lamps.set_shader_parameter("light", strip_light)
	environment.sky = Sky.new()
	environment.sky.sky_material = lamps
	environment.sky.process_mode = Sky.PROCESS_MODE_QUALITY
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR      # so the grey stays the grey asked for
	environment.ssao_enabled = true
	environment.ssao_radius = 1.2
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_light_color = back
	environment.fog_sun_scatter = 0.0
	environment.fog_density = 1.0
	environment.fog_sky_affect = 0.0
	environment.fog_depth_begin = fog_from
	environment.fog_depth_end = fog_to


## Puts the studio under the car.
func open(car: Car) -> void:
	if not _built:
		_build()
	var ground := INF
	for w in car.wheels():
		for vi in (w as Node).find_children("*", "VisualInstance3D", true, false):
			var bb: AABB = (vi as VisualInstance3D).global_transform * (vi as VisualInstance3D).get_aabb()
			ground = minf(ground, bb.position.y)
	if ground == INF:
		ground = car.global_position.y
	# A bus needs more room, or the camera would stand outside the lamps
	var room := maxf(1.0, (car.spec.garage_distance + 7.4) / radius)
	global_transform = Transform3D(car.global_basis.orthonormalized().scaled_local(Vector3.ONE * room), Vector3(car.global_position.x, ground, car.global_position.z))
	_floor.global_position = Vector3(car.global_position.x, ground + 0.002, car.global_position.z)
	var at := car.global_position
	_top.global_transform = Transform3D(Basis.IDENTITY, at).looking_at(at + Vector3(0.15, -1.0, 0.1), Vector3.FORWARD)
	_side.global_transform = Transform3D(Basis.IDENTITY, at).looking_at(at + car.global_basis * Vector3(0.6, -0.5, 1.0), Vector3.UP)
	environment.fog_depth_begin = fog_from * room
	environment.fog_depth_end = fog_to * room
	visible = true
	environment.sky_rotation = global_basis.get_euler()      # the lamps stand along the car


func close() -> void:
	visible = false


func _build() -> void:
	_built = true
	_floor = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(400, 400)
	_floor.mesh = plane
	var m := StandardMaterial3D.new()
	m.roughness = 1.0
	m.metallic_specular = 0.0
	# Lit by the three lights, the floor comes out as the grey of the background
	var lit := top_light * 0.98 + air_light + side_light * 0.5 + 0.22       # 0.22: the lamps, measured
	var g := Color(grey, grey, grey).srgb_to_linear()
	m.albedo_color = Color(g.r / lit, g.g / lit, g.b / lit).linear_to_srgb()
	_floor.material_override = m
	_floor.top_level = true
	add_child(_floor)
	_top = DirectionalLight3D.new()
	_top.light_energy = top_light
	_top.shadow_enabled = true
	_top.light_angular_distance = 14.0             # a soft shadow, as under a large lamp
	_top.directional_shadow_max_distance = 25.0
	_top.light_specular = 0.0
	_top.top_level = true
	add_child(_top)
	_side = DirectionalLight3D.new()
	_side.light_energy = side_light
	_side.light_specular = 0.3
	_side.top_level = true
	add_child(_side)
