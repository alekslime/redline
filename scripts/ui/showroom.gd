class_name Showroom
extends Node3D
## The studio of the car selection: an empty grey room with no walls to see. The background is a soft gradient,
## lightest just above the floor and darker high up, and the floor melts into it, so the car stands in endless grey
## under a soft light from above, with a soft shadow below it; long lamps that are never seen give the paint its reflections. It is set up around the car where it
## stands, and the world outside is hidden, so the car never moves and nothing has to load. game.gd opens and closes it.

@export var radius := 9.5                        ## metres from the car to where the camera may stand (make_pictures.gd)
@export var grey := 0.47                         ## the floor around the car, 0 = black, 1 = white
@export var horizon_grey := 0.52                 ## the background just above the floor
@export var top_grey := 0.26                     ## the background high up
@export var low_grey := 0.44                     ## the floor far away
@export var top_light := 0.6                     ## from above, with the shadow
@export var side_light := 0.35                   ## from the front right, for the shape of the body
@export var air_light := 0.55                    ## everywhere, so nothing is black
@export var strip_light := 8.0                   ## long soft lamps, only seen as reflections in the paint
@export var fade_from := 3.5                     ## metres; from here the floor fades into the background
@export var fade_to := 16.0

var environment := Environment.new()
var _built := false
var _floor: MeshInstance3D
var _floor_mat := ShaderMaterial.new()
var _top: DirectionalLight3D
var _side: DirectionalLight3D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	environment.background_mode = Environment.BG_SKY       # the gradient; the same sky gives the paint its lamps
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.WHITE
	environment.ambient_light_energy = air_light
	var lamps := ShaderMaterial.new()
	lamps.shader = preload("res://shaders/stage_lamps.gdshader")
	lamps.set_shader_parameter("light", strip_light)
	_floor_mat.shader = preload("res://shaders/stage_floor_fade.gdshader")
	for m: ShaderMaterial in [lamps, _floor_mat]:
		m.set_shader_parameter("horizon", Color(horizon_grey, horizon_grey, horizon_grey))
		m.set_shader_parameter("top", Color(top_grey, top_grey, top_grey))
		m.set_shader_parameter("low", Color(low_grey, low_grey, low_grey))
	environment.sky = Sky.new()
	environment.sky.sky_material = lamps
	environment.sky.process_mode = Sky.PROCESS_MODE_QUALITY
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR      # so the grey stays the grey asked for
	environment.ssao_enabled = true
	environment.ssao_radius = 1.2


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
	_floor_mat.set_shader_parameter("fade_from", fade_from * room)
	_floor_mat.set_shader_parameter("fade_to", fade_to * room)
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
	# Lit by the three lights, the floor comes out as `grey`
	var lit := top_light * 0.98 + air_light + side_light * 0.5
	var g := Color(grey, grey, grey).srgb_to_linear()
	_floor_mat.set_shader_parameter("albedo", Color(g.r / lit, g.g / lit, g.b / lit).linear_to_srgb())
	_floor.material_override = _floor_mat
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
