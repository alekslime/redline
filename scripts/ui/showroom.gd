class_name Showroom
extends Node3D
## The studio of the car selection: a black room with no walls to see. Two red stripes, leaning like the slashes of
## the logo, glow on the backdrop behind the car, and a dark, slightly glossy floor melts into the black. There is
## little light everywhere and a soft light from above with a soft shadow; long bright strip lamps that are never seen
## draw white streaks along the paint. It is set up around the car where it stands, and the world outside is hidden,
## so the car never moves and nothing has to load. game.gd opens and closes it.

@export var radius := 9.5                        ## metres from the car to where the camera may stand (make_pictures.gd)
@export var grey := 0.035                        ## the floor around the car, 0 = black, 1 = white
@export var horizon_grey := 0.035                ## the background just above the floor
@export var top_grey := 0.006                    ## the background high up
@export var low_grey := 0.02                     ## the floor far away
@export var stripe_light := 1.6                  ## the red stripes on the backdrop
@export var top_light := 0.75                    ## from above, with the shadow
@export var side_light := 0.3                    ## from the front right, for the shape of the body
@export var air_light := 0.09                    ## everywhere, so the shadows are not quite black
@export var strip_light := 9.0                   ## long bright lamps, only seen as reflections in the paint
@export var fade_from := 3.5                     ## metres; from here the floor fades into the background
@export var fade_to := 16.0

var environment := Environment.new()
var _built := false
var _floor: MeshInstance3D
var _floor_mat := ShaderMaterial.new()
var _top: DirectionalLight3D
var _side: DirectionalLight3D
var _lamps: ShaderMaterial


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
		m.set_shader_parameter("stripe_light", stripe_light)
	_lamps = lamps
	environment.sky = Sky.new()
	environment.sky.sky_material = lamps
	environment.sky.process_mode = Sky.PROCESS_MODE_QUALITY
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR      # so the black stays black and the red stays the red asked for
	environment.ssao_enabled = true
	environment.ssao_radius = 1.2
	environment.ssr_enabled = false                                # the car in the glossy floor
	environment.ssr_max_steps = 48
	environment.ssr_fade_out = 1.5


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
	_fit_screen()
	visible = true
	environment.sky_rotation = global_basis.get_euler()      # the lamps stand along the car


## The red stripes on or off (off for the small pictures of the cars, tools/make_pictures.gd).
func show_stripes(on: bool) -> void:
	for m: ShaderMaterial in [_lamps, _floor_mat]:
		m.set_shader_parameter("stripe_light", stripe_light if on else 0.0)


## Moves the stripes on the screen, in screen heights (tools/make_icon.gd puts them top left).
func move_stripes(by: Vector2) -> void:
	for m: ShaderMaterial in [_lamps, _floor_mat]:
		m.set_shader_parameter("stripe_move", by)


## The stripes are drawn on the screen, so they need its shape.
func _fit_screen() -> void:
	var size := get_viewport().get_visible_rect().size
	for m: ShaderMaterial in [_lamps, _floor_mat]:
		m.set_shader_parameter("aspect", size.x / maxf(size.y, 1.0))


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
	get_viewport().size_changed.connect(_fit_screen)
