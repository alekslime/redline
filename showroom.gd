class_name Showroom
extends Node3D
## The dark round stage of the garage. It is set up around the car where it stands, and the world outside is
## hidden, so the car never moves and nothing has to load. test_track.gd opens and closes it.

@export_group("Stage")
@export var radius := 8.5                        ## metres from the car to the wall
@export var wall_height := 5.0
@export var floor_color := Color(0.018, 0.018, 0.02)
@export_range(0.0, 1.0) var floor_roughness := 0.16      ## lower = a clearer mirror image of the car
@export var wall_color := Color(0.34, 0.34, 0.36)
@export var wall_light := 3.5
@export var ring_radius := 4.4                   ## of the light in the floor
@export var ring_width := 0.11
@export var ring_light := 3.2
@export var accent_light := 2.2                  ## the thin red line outside it

@export_group("Light on the car")
@export var key_light := 19.0                    ## from the front left
@export var fill_light := 8.0
@export var rim_light := 22.0                    ## from behind, along the roof line
@export var strip_light := 1.5                   ## long lamps, only seen as reflections in the paint
@export var air_light := 0.35                     ## in the shadows

const SEGMENTS := 72
const PANELS := 18               ## the wall is made of this many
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
	var ground := _paint(floor_color, floor_roughness)
	_add(_ring(0.0, radius + 0.2, 0.0), ground)
	_add(_ring(ring_radius, ring_radius + ring_width, 0.004), _lamp(Color(0.95, 0.97, 1.0), ring_light))
	_add(_ring(ring_radius + 0.34, ring_radius + 0.365, 0.004), _lamp(UiStyle.RED_LIT, accent_light))
	_add(_wall(), _paint(wall_color, 0.5))
	for i in 6:                                     # washes up the wall
		var l := OmniLight3D.new()
		l.position = Vector3.BACK.rotated(Vector3.UP, TAU * i / 6.0) * (radius - 1.3) + Vector3.UP * 0.35
		l.light_energy = wall_light
		l.omni_range = 5.5
		l.light_specular = 0.0                      # or each lamp shows as a spot in the floor
		l.light_cull_mask = 1                       # the wall and floor, not the car
		add_child(l)
	_add(_ring_on_wall(), _lamp(Color(0.95, 0.97, 1.0), ring_light * 0.5))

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


func _paint(c: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic_specular = 0.6
	m.vertex_color_use_as_albedo = true
	return m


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


## A flat ring in the floor; from 0 it is a disc.
func _ring(from: float, to: float, high: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SEGMENTS:
		var a := Vector3.BACK.rotated(Vector3.UP, TAU * i / SEGMENTS)
		var b := Vector3.BACK.rotated(Vector3.UP, TAU * (i + 1) / SEGMENTS)
		var up := Vector3.UP * high
		for p: Vector3 in [a * from + up, b * to + up, a * to + up, a * from + up, b * from + up, b * to + up]:
			st.set_color(Color.WHITE)
			st.set_normal(Vector3.UP)
			st.add_vertex(p)
	return st.commit()


## Flat panels with a dark gap between them, lighter at the bottom where the ring shines on them.
func _wall() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gap := 0.012
	for i in PANELS:
		for piece: Array in [[i + gap, i + 1.0 - gap, 1.0], [i + 1.0 - gap, i + 1.0 + gap, 0.06]]:
			var a := Vector3.BACK.rotated(Vector3.UP, TAU * piece[0] / PANELS) * radius
			var b := Vector3.BACK.rotated(Vector3.UP, TAU * piece[1] / PANELS) * radius
			var top := Vector3.UP * wall_height
			var low := Color.WHITE * float(piece[2])
			var high := low * 0.25
			var corners := [[a, low], [b, low], [b + top, high], [a, low], [b + top, high], [a + top, high]]
			for c: Array in corners:
				st.set_color(Color(c[1].r, c[1].g, c[1].b))
				st.set_normal(-(a + b).normalized())
				st.add_vertex(c[0])
	var mesh := st.commit()
	return mesh


## A thin line of light all round, just above the floor.
func _ring_on_wall() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in PANELS:
		var a := Vector3.BACK.rotated(Vector3.UP, TAU * i / PANELS) * (radius - 0.04)
		var b := Vector3.BACK.rotated(Vector3.UP, TAU * (i + 1) / PANELS) * (radius - 0.04)
		var low := Vector3.UP * 0.05
		var top := Vector3.UP * 0.10
		for p: Vector3 in [a + low, b + low, b + top, a + low, b + top, a + top]:
			st.set_normal(-a.normalized())
			st.add_vertex(p)
	return st.commit()
