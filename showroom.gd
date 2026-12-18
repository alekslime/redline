class_name Showroom
extends Node3D
## The dark stage of the garage: a black curtain all round and a polished tile floor. It is set up around the car where it stands, and the world outside is
## hidden, so the car never moves and nothing has to load. test_track.gd opens and closes it.

@export_group("Stage")
@export var radius := 9.5                        ## metres from the car to the curtain
@export var wall_height := 6.5
@export var floor_color := Color(0.16, 0.16, 0.17)
@export_range(0.0, 1.0) var floor_roughness := 0.10      ## lower = a clearer mirror image of the car
@export_range(0.0, 1.0) var floor_wear := 0.5            ## how uneven the shine is
@export var tile_size := 1.15                    ## metres
@export var curtain_color := Color(0.62, 0.63, 0.66)
@export var curtain_light := 0.42
@export var curtain_folds := 5.5                 ## per metre

@export_group("Light on the car")
@export var key_light := 19.0                    ## from the front left
@export var fill_light := 11.0
@export var rim_light := 22.0                    ## from behind, along the roof line
@export var strip_light := 2.6                   ## long lamps, only seen as reflections in the paint
@export var air_light := 0.35                     ## in the shadows

const SEGMENTS := 72
const HIDDEN_LAYER := 1 << 10    ## the long lamps: the mirror sees them, the camera does not

var environment := Environment.new()
var _built := false
var _probe: ReflectionProbe


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.004, 0.004, 0.005)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.8, 0.85, 1.0)
	environment.ambient_light_energy = air_light
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.tonemap_exposure = 1.15
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.08
	environment.glow_enabled = true
	environment.glow_bloom = 0.0
	environment.glow_intensity = 0.25
	environment.glow_hdr_threshold = 1.4
	environment.ssr_enabled = true
	environment.ssr_max_steps = 64
	environment.ssr_fade_in = 0.1
	environment.ssr_fade_out = 1.2
	environment.ssao_enabled = true
	environment.ssao_radius = 1.2


## Puts the stage under the car.
func open(car: Car) -> void:
	if not _built:
		_build()
	var ground := INF
	for w in car.wheels():
		ground = minf(ground, (car.global_transform * w.position).y - w.wheel_radius)
	global_transform = Transform3D(car.global_basis.orthonormalized(), Vector3(car.global_position.x, ground, car.global_position.z))
	visible = true
	_probe.update_mode = ReflectionProbe.UPDATE_ALWAYS       # for a moment, then it keeps the picture
	await get_tree().create_timer(0.4).timeout
	_probe.update_mode = ReflectionProbe.UPDATE_ONCE


func close() -> void:
	visible = false


func _build() -> void:
	_built = true
	var ground := ShaderMaterial.new()
	ground.shader = preload("res://stage_floor.gdshader")
	ground.set_shader_parameter("color", floor_color)
	ground.set_shader_parameter("roughness", floor_roughness)
	ground.set_shader_parameter("wear", floor_wear)
	ground.set_shader_parameter("tile", tile_size)
	_add(_disc(radius + 0.2), ground)
	var cloth := ShaderMaterial.new()
	cloth.shader = preload("res://curtain.gdshader")
	cloth.set_shader_parameter("cloth", curtain_color)
	cloth.set_shader_parameter("light", curtain_light)
	cloth.set_shader_parameter("folds", curtain_folds)
	cloth.set_shader_parameter("length_m", TAU * radius)
	_add(_curtain(), cloth)

	_spot(Vector3(-4.2, 4.4, -4.6), key_light, 34.0, true)
	_spot(Vector3(5.2, 3.2, -2.6), fill_light, 40.0, false)
	_spot(Vector3(3.4, 4.2, 5.6), rim_light, 34.0, false)
	_spot(Vector3(-4.6, 3.8, 4.8), rim_light * 0.7, 34.0, false)

	# What makes paint look like paint is what it mirrors: long soft lamps above and beside the car
	for strip: Array in [[Vector3(0, 4.3, 0), Vector2(1.1, 7.5), Vector3(90, 0, 0)],
			[Vector3(-5.6, 2.7, 0.0), Vector2(8.5, 0.5), Vector3(0, 90, 0)],
			[Vector3(5.6, 2.7, 0.0), Vector2(8.5, 0.5), Vector3(0, -90, 0)]]:
		var q := QuadMesh.new()
		q.size = strip[1]
		var m := _lamp(Color.WHITE, strip_light)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		var mi := _add(q, m)
		mi.position = strip[0]
		mi.rotation_degrees = strip[2]
		mi.layers = HIDDEN_LAYER
	_probe = ReflectionProbe.new()
	_probe.size = Vector3(radius * 2.0, wall_height * 2.0, radius * 2.0)
	_probe.position.y = 0.9
	_probe.interior = true
	_probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	_probe.cull_mask = 1 | HIDDEN_LAYER             # not the car itself (layer 2)
	_probe.reflection_mask = 2                      # only the car mirrors it: the floor has the real mirror image
	_probe.max_distance = 30.0
	add_child(_probe)


func _add(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _lamp(c: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(c.r * energy, c.g * energy, c.b * energy)
	return m


func _spot(at: Vector3, energy: float, angle: float, shadow: bool) -> void:
	var l := SpotLight3D.new()
	l.transform = Transform3D(Basis.IDENTITY, at).looking_at(Vector3(0, 0.4, 0), Vector3.UP)
	l.light_energy = energy
	l.light_color = Color(1.0, 0.98, 0.95)
	l.spot_range = 13.0
	l.spot_angle = angle
	l.spot_angle_attenuation = 1.6
	l.spot_attenuation = 1.2
	l.light_size = 0.4
	l.light_specular = 0.25          # the long lamps make the highlights; these would be small glaring dots
	l.shadow_enabled = shadow
	l.shadow_blur = 2.0
	add_child(l)


func _disc(size: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SEGMENTS:
		for p: Vector3 in [Vector3.ZERO, _round(i + 1) * size, _round(i) * size]:
			st.set_normal(Vector3.UP)
			st.add_vertex(p)
	return st.commit()


func _curtain() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SEGMENTS:
		for c: Array in [[i, 0.0], [i + 1, 0.0], [i + 1, 1.0], [i, 0.0], [i + 1, 1.0], [i, 1.0]]:
			st.set_normal(-_round(c[0]))
			st.set_uv(Vector2(TAU * radius * c[0] / SEGMENTS, c[1]))
			st.add_vertex(_round(c[0]) * radius + Vector3.UP * wall_height * c[1])
	return st.commit()


func _round(i: int) -> Vector3:
	return Vector3.BACK.rotated(Vector3.UP, TAU * i / SEGMENTS)
