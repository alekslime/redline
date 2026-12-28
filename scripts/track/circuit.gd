class_name Circuit
extends Node3D
## A circuit (`spec`, see track_spec.gd): loads the model, makes the road, kerbs, grass, sand and walls solid,
## and holds the timing gates along the racing line. Each player's LapClock (add_clock) times their laps.

@export var spec: TrackSpec = preload("res://tracks/silverstone.tres")
@export var gate_spacing := 400.0         ## metres between timing gates (the lap counts only if all are passed)
@export var gate_half_width := 45.0       ## how far either side of the line a gate counts
@export var fall_limit := 8.0            ## metres below the lowest road point before the car is put back
@export_group("Fence")
## An unseen wall all the way round, so no car ever leaves the circuit, however fast it hits a barrier or wherever
## the model has a hole: just behind the real barriers, or out at the edge of the run-off where there are none.
@export var fence_enabled := true
@export var fence_furthest := 60.0        ## metres from the racing line at most
@export var fence_height := 14.0          ## metres above the ground, or less where a bridge passes over it
@export var fence_thickness := 2.5        ## thick, so a car at 300 km/h cannot pass through between two steps
@export_group("")

## Which surface each material is, and which are solid. Kept in a script that needs nothing else, as
## tools/split_track.gd reads it while the model is imported, when the rest of the game may not load.
const Surfaces := preload("res://scripts/track/track_surfaces.gd")

## The name the tables below know a material by.
static func surface(material_name: String) -> String:
	return Surfaces.surface(material_name)

## How each ground material is drawn by surface.gdshader (matched like Surfaces.SOLID, first hit wins).
## The numbers in `puddles` say how much standing water it can hold in the rain.
const GROUND := {
	"asphalt": {tint = Color(0.8, 0.81, 0.83), saturation = 0.12, grain_size = 1.4, grain = 0.5, bump = 0.5, patches = 0.22, base_roughness = 0.86, puddles = 1.0},
	"asph_pitlane": {tint = Color(0.85, 0.86, 0.88), saturation = 0.12, grain_size = 1.4, grain = 0.5, bump = 0.5, patches = 0.22, base_roughness = 0.86, puddles = 1.0},
	"grass_nm": {tint = Color(0.78, 0.95, 0.62), saturation = 1.15, grain_size = 0.9, grain = 1.3, bump = 1.4, patches = 0.5, base_roughness = 0.95, puddles = 0.0},
	"grass": {metres = 6.0, tint = Color(0.78, 0.95, 0.62), saturation = 1.15, grain_size = 0.9, grain = 1.3, bump = 1.4, patches = 0.5, base_roughness = 0.95, puddles = 0.0},
	"top2_refl": {},
	"top2": {tint = Color(0.31, 0.38, 0.25), saturation = 1.1, grain_size = 0.9, grain = 1.2, bump = 1.2, patches = 0.5, base_roughness = 0.95, puddles = 0.0},
	"sand-bordini": {tint = Color(0.66, 0.66, 0.64), saturation = 0.5, grain_size = 1.1, grain = 0.5, bump = 0.6, patches = 0.35, base_roughness = 0.85, puddles = 0.4},
	"curb_new": {tint = Color(0.9, 0.9, 0.9), saturation = 0.95, grain_size = 0.8, grain = 0.35, bump = 0.4, patches = 0.3, base_roughness = 0.7, puddles = 0.5},
	"sand": {metres = 5.0, tint = Color(1.0, 0.93, 0.8), saturation = 0.9, grain_size = 0.7, grain = 0.6, bump = 1.2, patches = 0.3, base_roughness = 0.95, puddles = 0.15},
}
## How each solid surface feels to a tyre (matched like Surfaces.SOLID, first hit wins; walls have no entry).
## dry / wet / snow: share of the car's own grip. roll / plough: what it costs to roll through it, in m/s² of braking for
## the whole car; `kind` picks the dust and tracks; `roll` is always there, `plough` is added for every m/s of speed.
const FEEL := {
	"asph": {dry = 1.0, wet = 0.74, snow = 0.52, roll = 0.0, plough = 0.0, hard = true},
	"curb": {dry = 1.0, wet = 0.62, snow = 0.42, roll = 0.0, plough = 0.0, hard = true, kerb = true},
	"grass": {kind = "grass", dry = 0.5, wet = 0.36, snow = 0.3, roll = 0.8, plough = 0.05, hard = false},
	"top2": {kind = "grass", dry = 0.5, wet = 0.36, snow = 0.3, roll = 0.8, plough = 0.05, hard = false},
	"sand-bordini": {dry = 1.0, wet = 0.62, snow = 0.42, roll = 0.0, plough = 0.0, hard = true},       # the concrete edge of the road
	"sand": {kind = "sand", dry = 0.45, wet = 0.42, snow = 0.36, roll = 1.5, plough = 0.16, hard = false},
	"paint": {dry = 0.96, wet = 0.6, snow = 0.42, roll = 0.0, plough = 0.0, hard = true},     # painted run-off and lines (Spa)
}
## How much snow stays lying on each drawn ground: 1 = all white, less = the road shows through.
const SNOW_HOLD := {"asphalt": 0.40, "asph_pitlane": 0.5, "curb_new": 0.35, "sand-bordini": 0.8}


## The share of its grip a tyre has on a surface (an entry of FEEL) in this weather.
static func grip_on(feel: Dictionary, wetness: float, snow: float) -> float:
	var g := lerpf(feel.get("dry", 1.0), feel.get("wet", 1.0), wetness)
	return lerpf(g, feel.get("snow", g), snow)


## Painted or rubbered surfaces that keep their own material but turn shiny when wet.
const WET := ["groove", "curb", "walls", "jersey", "barriers", "paint"]
## Flat on the ground or too small to matter: casting a shadow would only cost time.
const NO_SHADOW := ["asph", "grass", "top2", "sand", "groove", "curb", "paint", "cameraman", "misc", "hotellogo", "adv_add", "flag", "distanz"]
## Glass that lights up at night.
const WINDOWS := ["hotel.glasses", "newbridge.glasses"]
## Leaves drawn cut out instead of blended: soft blended edges show a pale rim against a dark sky (night, rain),
## and blended leaves can be drawn in the wrong order behind each other.
const CUT_OUT := ["merged_materials", "trees1_2022", "trees2_2022", "treesline", "bushesb"]
## Other see-through parts whose holes have hard edges: drawn cut out too, which is far cheaper than blending
## (blended parts are sorted and drawn one by one after everything else). Silverstone's trees, stands and fences,
## Suzuka's numbered ones that have almost no half-clear pixels, and Spa's gates, beams and fences.
const HARD_EDGES := ["trees", "structures", "fences", "282_70", "282_82", "282_83", "282_85", "282_96", "282_97",
		"fence2_at", "transp-alpha_test", "metal_beam"]
const LEAF_FROST := 0.55              ## how white trees turn in the snow
const LEAF_ROUGHNESS := 0.95
const LEAF_SPECULAR := 0.1            ## leaves that shine catch the sky at a low angle and turn pale blue far away
## Outdoor metal is dull. Smoother or more metallic than this, the sun flashes on it in white blobs. Not for glass.
const SMOOTHEST := 0.6
const MOST_METALLIC := 0.3

const LINE_STEP := 4.9          ## metres between two points of the racing line, about
const GRID_SLOTS := 11          ## nine opponents and two players
const GRID_FIRST := 20.0        ## metres from the start line to the first car
const GRID_STEP := 8.0          ## metres between one grid position and the next

static var _noise: ImageTexture    ## made once and kept, so a restart does not wait for it again
static var _scenes := {}           ## same for the models, by path

var clocks: Array[LapClock] = []   ## one per player's car

var _line: PackedVector3Array
var _room: PackedVector2Array          # metres to the white line, left and right of every point
var _middle: PackedVector3Array
var _gate_pos := PackedVector3Array()
var _gate_dir := PackedVector3Array()
var _split_gates := PackedInt32Array()  # the gates where sectors 2 and 3 start
var _min_y := 0.0
var _solid_count := 0
var _parts := {}                       # material name -> its meshes
var _ground: Array[ShaderMaterial] = []
var _wet := {}                         # material -> its dry roughness
var _windows: Array[BaseMaterial3D] = []
var _leaves: Array[BaseMaterial3D] = []
var _fence: StaticBody3D


func _ready() -> void:
	var data: GDScript = load(spec.line_path)
	_line = data.line()
	_room = data.room()
	_middle = _road_middle()
	_load_model()
	_build_gates()
	var grid := StartGrid.new()
	grid.circuit = self
	add_child(grid)


## Awaiting this lets the physics server register the new collision before the car is placed.
func ground_ready() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	if fence_enabled and _fence == null and _solid_count > 0:
		_build_fence()
		await get_tree().physics_frame


func _load_model() -> void:
	if not _scenes.has(spec.model_path):
		_scenes = {spec.model_path: load(spec.model_path) as PackedScene}     # the other circuit is let go
	var scene: PackedScene = _scenes[spec.model_path]
	if scene == null:
		push_error("Circuit: could not load " + spec.model_path)
		return
	var root := scene.instantiate()
	add_child(root)
	for node in root.find_children("*", "MeshInstance3D", true, false):
		# tools/split_track.gd cut the large meshes into tiles, which are the children of an empty one
		var whole := node as MeshInstance3D
		var tiles: Array[MeshInstance3D] = [whole]
		if whole.mesh == null:
			tiles.assign(whole.get_children())
		elif whole.get_parent() is MeshInstance3D:
			continue
		if tiles.is_empty():
			continue
		var mat := tiles[0].get_active_material(0)
		var mname := surface(mat.resource_name) if mat else ""
		if mat:
			_parts.get_or_add(mat.resource_name.to_lower(), []).append_array(tiles)
		_dress(tiles, mat as BaseMaterial3D, mname)
		if not whole.has_meta(&"solid"):
			continue
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = whole.get_meta(&"solid")
		# Solid from both sides: a car that gets behind a thin barrier, or under the ground, cannot slip through it
		if cs.shape is ConcavePolygonShape3D:
			(cs.shape as ConcavePolygonShape3D).backface_collision = true
		body.add_child(cs)
		for key in FEEL:
			if mname.begins_with(key):
				body.set_meta(&"feel", FEEL[key])       # car.gd asks the ground under each wheel
				break
		whole.add_child(body)
		_solid_count += 1
	if _solid_count == 0:
		push_error("%s has no collision: the import step (tools/split_track.gd) failed. Import it again." \
				% spec.model_path)


## The unseen fence (see fence_enabled). For every point of the racing line and each side it looks for the first real
## barrier; with none it goes out to fence_furthest, but never past halfway to another part of the circuit, so two
## parts of the track side by side get their fence between them. Where the road of another part is that close (the
## inside of a hairpin) there is none: driving onto the circuit is no escape. A short gap in a barrier is closed in a
## straight line from one end to the other. Bridges: only parts at about the same height count, and the fence is
## low enough for the road above.
func _build_fence() -> void:
	var mat := PhysicsMaterial.new()
	mat.friction = 0.25          # a car slides along it instead of being caught and flipped
	mat.bounce = 0.0
	_fence = StaticBody3D.new()
	_fence.name = "Fence"
	_fence.physics_material_override = mat
	var plan := _plan_fence()
	for k in range(0, plan.size(), 11):
		_fence_piece(Vector3(plan[k], plan[k + 1], plan[k + 2]), plan[k + 3], Vector3(plan[k + 4], plan[k + 5], plan[k + 6]),
				plan[k + 7], Vector3(plan[k + 8], plan[k + 9], plan[k + 10]))
	add_child(_fence)       # only now: a body in the world rebuilds itself for every shape added to it


## The fence's pieces, 11 numbers each: from (x, y, z), its ground, to (x, y, z), its ground, outward (x, y, z).
func _plan_fence() -> PackedFloat32Array:
	var n := _line.size()
	var space := get_world_3d().direct_space_state
	var cell := 60.0
	var grid := {}
	for j in n:
		grid.get_or_add(Vector2i(floori(_line[j].x / cell), floori(_line[j].z / cell)), PackedInt32Array()).append(j)
	var plan := PackedFloat32Array()
	for side: float in [-1.0, 1.0]:
		var dist := PackedFloat32Array()
		dist.resize(n)
		var walled := PackedByteArray()
		walled.resize(n)
		var outs := PackedVector3Array()
		outs.resize(n)
		for i in n:
			var p := _line[i]
			var out := _tangent(i).cross(Vector3.UP).normalized() * side
			outs[i] = out
			var road := _room[i].y if side > 0.0 else _room[i].x
			# Halfway to the nearest other part of the circuit, along this direction
			var reach := fence_furthest
			var c := Vector2i(floori(p.x / cell), floori(p.z / cell))
			for gx in range(c.x - 2, c.x + 3):
				for gz in range(c.y - 2, c.y + 3):
					var near: PackedInt32Array = grid.get(Vector2i(gx, gz), PackedInt32Array())
					for j in near:
						var apart := absi(i - j)
						if mini(apart, n - apart) < 8:
							continue
						var q := _line[j]
						if absf(q.y - p.y) > 4.5:
							continue
						var dx := q.x - p.x
						var dz := q.z - p.z
						var toward := dx * out.x + dz * out.z
						if toward > 0.01:
							reach = minf(reach, (dx * dx + dz * dz) / (2.0 * toward))
			var wall := _first_barrier(space, p, out, road, reach + 1.0)
			if wall < INF:
				dist[i] = wall + 0.3
				walled[i] = 1
			elif reach >= road + 1.5:
				dist[i] = reach
			else:
				dist[i] = -1.0           # the inside of a hairpin: no fence here
		# Close short gaps in a barrier: a point that sees through one, between two that see the barrier
		for i in n:
			if walled[i] == 1 or dist[i] < 0.0:
				continue
			for gap in range(1, 6):
				var a := posmod(i - gap, n)
				var found := false
				for gap2 in range(1, 7 - gap):
					var b := posmod(i + gap2, n)
					if walled[a] == 1 and walled[b] == 1:
						var t := float(gap) / float(gap + gap2)
						dist[i] = minf(dist[i], lerpf(dist[a], dist[b], t))
						found = true
						break
				if found:
					break
		var spots := PackedVector3Array()
		spots.resize(n)
		for i in n:
			if dist[i] < 0.0:
				continue
			var spot := _line[i] + outs[i] * dist[i]
			spot.y = _ground_near(space, spot, _line[i].y)
			spots[i] = spot
		for i in n:
			var j := (i + 1) % n
			if dist[i] < 0.0 or dist[j] < 0.0:
				continue
			var out := (outs[i] + outs[j]).normalized()
			plan.append_array([spots[i].x, spots[i].y, spots[i].z, spots[i].y, spots[j].x, spots[j].y, spots[j].z, spots[j].y,
					out.x, out.y, out.z])
	return plan


## Metres along `out` from the racing line point `p` to the first real barrier past the white line (`road` metres
## away), INF if there is none before `furthest`.
func _first_barrier(space: PhysicsDirectSpaceState3D, p: Vector3, out: Vector3, road: float, furthest: float) -> float:
	var gone := 0.0
	var at := p
	for attempt in 6:
		var y := _ground_near(space, at, at.y) + 0.7
		var start := Vector3(at.x, y, at.z)
		var q := PhysicsRayQueryParameters3D.create(start, start + out * (furthest - gone))
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return INF
		var d := Vector2(hit.position.x - p.x, hit.position.z - p.z).length()
		var body := hit.collider as StaticBody3D
		if body and absf((hit.normal as Vector3).y) <= 0.6 and not body.has_meta(&"feel") and d > road - 0.3:
			return d
		gone = d + 0.5           # rising ground, something on the road, or not part of the circuit: go on past it
		if gone >= furthest:
			return INF
		at = p + out * gone
		at.y = hit.position.y
	return INF


## The height of the ground just below `pos` (not a bridge high above it), or `fallback`.
func _ground_near(space: PhysicsDirectSpaceState3D, pos: Vector3, fallback: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(pos.x, fallback + 4.0, pos.z), Vector3(pos.x, fallback - 30.0, pos.z))
	var hit := space.intersect_ray(q)
	return hit.position.y if not hit.is_empty() else fallback


## Metres of free air above the ground at `at`, less a little: a bridge over it keeps the fence below its deck.
func _headroom(at: Vector3, ground: float) -> float:
	var space := get_world_3d().direct_space_state
	var from := Vector3(at.x, ground + 0.5, at.z)
	# A bridge's road is seen from below, from its back: back faces count. A barrier's own top, close above the
	# ground, is no bridge: the ray goes on past it.
	for attempt in 4:
		var q := PhysicsRayQueryParameters3D.create(from, Vector3(at.x, ground + fence_height, at.z))
		q.hit_back_faces = true
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return fence_height
		if hit.position.y - ground >= 3.0:
			return maxf(2.5, hit.position.y - ground - 1.5)
		from = hit.position + Vector3.UP * 0.05
	return fence_height


## One stretch of the fence, from a to b on the ground, standing on the outside of the line between them.
func _fence_piece(a: Vector3, ga: float, b: Vector3, gb: float, out: Vector3) -> void:
	var flat := Vector3(b.x - a.x, 0.0, b.z - a.z)
	var length := flat.length()
	if length < 0.05:
		return
	var along_dir := flat / length
	var across := along_dir.cross(Vector3.UP)
	var low := minf(ga, gb) - 2.0
	var high := maxf(ga, gb) + minf(fence_height, minf(_headroom(a, ga), _headroom(b, gb)))
	var box := BoxShape3D.new()
	box.size = Vector3(length + fence_thickness, high - low, fence_thickness)    # longer: no gap at the joints
	var cs := CollisionShape3D.new()
	cs.shape = box
	var mid := (a + b) * 0.5 + out * fence_thickness * 0.5     # all of it outside the line, none on the road side
	cs.transform = Transform3D(Basis(along_dir, Vector3.UP, -across), Vector3(mid.x, (low + high) * 0.5, mid.z))
	_fence.add_child(cs)


## Gives the ground its own shader and sharpens every other texture seen at a low angle.
func _dress(tiles: Array[MeshInstance3D], mat: BaseMaterial3D, mname: String) -> void:
	if mat == null:
		return
	if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and mat.albedo_texture == null and mat.albedo_color.a < 0.01:
		for mi in tiles:              # wholly clear (Silverstone's tyre walls): only there to be driven into
			mi.visible = false
		return
	for key in NO_SHADOW:
		if mname.begins_with(key):
			for mi in tiles:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	for key in GROUND:
		if not mname.begins_with(key):
			continue
		var look: Dictionary = GROUND[key]
		if look.is_empty():
			return
		var sm := ShaderMaterial.new()
		sm.shader = load("res://shaders/surface.gdshader")
		sm.set_shader_parameter("albedo_tex", mat.albedo_texture)
		sm.set_shader_parameter("uv_scale", Vector2(mat.uv1_scale.x, mat.uv1_scale.y))
		sm.set_shader_parameter("uv_offset", Vector2(mat.uv1_offset.x, mat.uv1_offset.y))
		sm.set_shader_parameter("noise_tex", _noise_texture())
		for p in look:
			sm.set_shader_parameter(p, look[p])
		for mi in tiles:
			mi.set_surface_override_material(0, sm)
		sm.set_shader_parameter("snow_hold", SNOW_HOLD.get(key, 1.0))
		_ground.append(sm)
		return
	for key in CUT_OUT:
		if mname.begins_with(key):
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			mat.alpha_scissor_threshold = 0.5
			mat.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
			mat.roughness = LEAF_ROUGHNESS       # the model asks for no shine, which Godot does not read
			mat.metallic_specular = LEAF_SPECULAR
			_leaves.append(mat)
			return
	for key in HARD_EDGES:
		if mname.begins_with(key) and mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			mat.alpha_scissor_threshold = 0.5
			mat.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
			break
	if not mname.contains("glass") and mname != "top2_refl.001":
		mat.roughness = maxf(mat.roughness, SMOOTHEST)
		mat.metallic = minf(mat.metallic, MOST_METALLIC)
	for key in WET:
		if mname.begins_with(key) and not _wet.has(mat):
			_wet[mat] = mat.roughness
	for key in WINDOWS:
		if mname.begins_with(key) and not _windows.has(mat):
			_windows.append(mat)


## All meshes whose material name starts with this.
func parts(material_name: String) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for key: String in _parts:
		if key == material_name or key.begins_with(material_name + "."):
			out.append_array(_parts[key])
	return out


func set_wetness(w: float) -> void:
	for sm in _ground:
		sm.set_shader_parameter("wetness", w)
	for mat in _wet:
		mat.roughness = lerpf(_wet[mat], 0.22, w)


## Covers the ground, and frosts the trees.
func set_snow(amount: float) -> void:
	for sm in _ground:
		sm.set_shader_parameter("snow", amount)
	for mat in _leaves:
		mat.detail_enabled = amount > 0.0
		if amount > 0.0:
			mat.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MIX
			mat.detail_albedo = _plain(Color(0.86, 0.89, 0.94))
			mat.detail_mask = _plain(Color.WHITE * (LEAF_FROST * amount))


static func _plain(c: Color) -> ImageTexture:
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color(c, 1.0))
	return ImageTexture.create_from_image(img)


func set_window_glow(energy: float) -> void:
	for mat in _windows:
		mat.emission_enabled = energy > 0.0
		mat.emission = Color(1.0, 0.8, 0.55)
		mat.emission_texture = mat.albedo_texture      # keeps the curtains and frames visible
		mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		mat.emission_energy_multiplier = energy


static func _noise_texture() -> ImageTexture:
	if _noise == null:
		var n := FastNoiseLite.new()
		n.seed = 11
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.02
		n.fractal_octaves = 5
		n.fractal_gain = 0.65
		var img := n.get_seamless_image(512, 512)
		img = _with_slopes(img)
		img.generate_mipmaps()
		_noise = ImageTexture.create_from_image(img)
	return _noise


## Adds the rise of the noise along x (green) and z (blue) over 6 pixels, so surface.gdshader need not work it out.
static func _with_slopes(img: Image) -> Image:
	var n := img.get_width()
	var from := img.get_data()
	var to := PackedByteArray()
	to.resize(n * n * 3)
	for y in n:
		var row := y * n
		var below := ((y + 6) % n) * n
		for x in n:
			var h := from[row + x]
			var at := (row + x) * 3
			to[at] = h
			to[at + 1] = clampi(128 + (from[row + (x + 6) % n] - h) * 2, 0, 255)
			to[at + 2] = clampi(128 + (from[below + x] - h) * 2, 0, 255)
	return Image.create_from_data(n, n, false, Image.FORMAT_RGB8, to)


func _build_gates() -> void:
	var n := _line.size()
	var step := maxi(2, roundi(gate_spacing / 5.0))
	_min_y = 1e9
	for p in _line:
		_min_y = minf(_min_y, p.y)
	var i := 0
	while i < n - step / 2:
		_gate_pos.append(_line[i])
		_gate_dir.append(_tangent(i))
		i += step
	_split_gates = PackedInt32Array([roundi(_gate_pos.size() / 3.0), roundi(_gate_pos.size() * 2.0 / 3.0)])


func _road_middle() -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in _line.size():
		out.append(_line[i] + _tangent(i).cross(Vector3.UP).normalized() * (_room[i].y - _room[i].x) * 0.5)
	return out


## Which way the road goes at a point of the racing line.
func direction(i: int) -> Vector3:
	return _tangent(i)


func _tangent(i: int) -> Vector3:
	var n := _line.size()
	var t := _line[(i + 1) % n] - _line[(i - 1 + n) % n]
	t.y = 0.0
	return t.normalized()


## A place in the middle of the road, `metres` after the start line (negative = before it), facing along the track.
func along(metres: float) -> Transform3D:
	var n := _middle.size()
	var i := 0
	var left := absf(metres)
	var dir := 1 if metres >= 0.0 else -1
	while left > _middle[posmod(i, n)].distance_to(_middle[posmod(i + dir, n)]):
		left -= _middle[posmod(i, n)].distance_to(_middle[posmod(i + dir, n)])
		i += dir
	var from := _middle[posmod(i, n)]
	var to := _middle[posmod(i + dir, n)]
	# Heading over ~40 m: where the road widens (a pit lane beside the grid) its middle wavers from point to point
	var way := _middle[posmod(i + 4, n)] - _middle[posmod(i - 4, n)]
	return Transform3D(Basis.looking_at(Vector3(way.x, 0.0, way.z).normalized(), Vector3.UP), from.move_toward(to, left))


## Where the car of grid position `slot` stands (0 = pole, on the left), two by two behind the line.
func grid_slot(slot: int) -> Transform3D:
	var at := along(-GRID_FIRST - slot * GRID_STEP)
	# Both columns stay on hard road: at the Nürburgring the grass starts 2.5 m right of the middle, and a bus put
	# there could not pull away. Where the road is wide, they stand 3.6 m each side of the middle as always.
	var left := _hard_reach(at, -1.0)
	var right := _hard_reach(at, 1.0)
	if left + right < 4.0:
		return at.translated_local(Vector3(-3.6 if slot % 2 == 0 else 3.6, 0.0, 0.0))
	var centre := (right - left) * 0.5
	var half := minf(3.6, (left + right) * 0.5 - 1.4)
	return at.translated_local(Vector3(centre + (-half if slot % 2 == 0 else half), 0.0, 0.0))


## Metres of hard road (a surface with a hard FEEL) from `at` sideways, 6 at most.
func _hard_reach(at: Transform3D, side: float) -> float:
	var space := get_world_3d().direct_space_state
	var d := 0.0
	while d < 6.0:
		var p := at.origin + at.basis.x * side * (d + 0.5)
		var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 3.0, p + Vector3.DOWN * 6.0)
		var hit := space.intersect_ray(q)
		while not hit.is_empty() and not hit.collider is StaticBody3D:      # a car already on the grid
			q.exclude = q.exclude + [hit.rid]
			hit = space.intersect_ray(q)
		if hit.is_empty() or not (hit.collider as Object).get_meta(&"feel", {}).get("hard", false):
			return d
		d += 0.5
	return 6.0


func ground_y(pos: Vector3, fallback: float) -> float:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * spec.ray_height, pos + Vector3.DOWN * 40.0)
	var hit := space.intersect_ray(q)
	return hit.position.y if not hit.is_empty() else fallback


## Puts the car on the line at point `index`, facing along the track.
func place_car(c: Car, index: int) -> void:
	index = posmod(index, _line.size())
	_stand(c, Transform3D(Basis.looking_at(_tangent(index), Vector3.UP), _line[index]))


func _stand(c: Car, at: Transform3D) -> void:
	at.origin.y = ground_y(at.origin, at.origin.y) + 0.9
	c.linear_velocity = Vector3.ZERO
	c.angular_velocity = Vector3.ZERO
	c.global_transform = at
	c.was_moved()
	c.reset_physics_interpolation()     # a jump, not a movement
	for k in clocks:
		if k.car == c:
			k.moved()                   # a jump is no crossing of a gate


## A lap clock for car `c`, starting from grid place `slot`. It is a child of the circuit and goes with it.
func add_clock(c: Car, slot := 0) -> LapClock:
	var k := LapClock.new()
	k.car = c
	k.circuit = self
	k.start_slot = slot
	clocks.append(k)
	add_child(k)
	return k


## A spot on the ground `ahead` metres further along the lap than `pos`, and `side` metres off the line.
func beside_road(pos: Vector3, ahead: float, side: float) -> Vector3:
	var i := nearest_index(pos)
	var left := ahead
	while left > 0.0:
		var next := (i + 1) % _line.size()
		left -= maxf(_line[i].distance_to(_line[next]), 0.1)
		i = next
	var p := _line[i] + _tangent(i).cross(Vector3.UP).normalized() * side
	p.y = ground_y(p, _line[i].y)
	return p


## Where a barrier is first met, looking sideways just above the ground, at most `furthest` metres away. INF = none.
func wall_beside(from: Vector3, dir: Vector3, furthest: float) -> Vector3:
	var space := get_world_3d().direct_space_state
	var at := from
	for attempt in 4:
		var y := ground_y(at, at.y) + 0.7
		var start := Vector3(at.x, y, at.z)
		var left := furthest - Vector2(at.x - from.x, at.z - from.z).length()
		if left <= 1.0:
			break
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(start, start + dir * left))
		if hit.is_empty():
			break
		if absf((hit.normal as Vector3).y) <= 0.6:
			return hit.position
		at = hit.position + dir      # ran into rising ground, not a wall: go on from there
	return Vector3.INF


## How sharp the line turns at a point: 1 / radius, positive to the right.
func bend(i: int) -> float:
	var n := _line.size()
	var a := _line[posmod(i - 2, n)]
	var b := _line[posmod(i, n)]
	var c := _line[posmod(i + 2, n)]
	var p := Vector2(b.x - a.x, b.z - a.z)
	var q := Vector2(c.x - b.x, c.z - b.z)
	return p.angle_to(q) / ((p.length() + q.length()) * 0.5)


func nearest_index(pos: Vector3) -> int:
	var best := 0
	var best_d := 1e18
	for i in _line.size():
		var q := _line[i]
		var d := (q.x - pos.x) * (q.x - pos.x) + (q.z - pos.z) * (q.z - pos.z)
		if d < best_d:
			best_d = d
			best = i
	return best


## Anything below this has fallen off the world.
func lowest() -> float:
	return _min_y - fall_limit


## The same as nearest_index, for a car that was at `index` a moment ago. Looks only nearby, as parts of the
## circuit run close to each other.
func follow(index: int, pos: Vector3) -> int:
	var n := _line.size()
	var best := INF
	var found := index
	for k in range(-4, 13):
		var i := posmod(index + k, n)
		var d := _line[i].distance_squared_to(pos)
		if d < best:
			best = d
			found = i
	return found if best < 60.0 * 60.0 else nearest_index(pos)


## Metres to the white line, x = left and y = right of a point of the racing line.
func room(index: int) -> Vector2:
	return _room[index]


func line_points() -> PackedVector3Array:
	return _line


static func format_time(t: float) -> String:
	if t < 0.0:
		return "--:--.---"
	var m := int(t / 60.0)
	return "%d:%06.3f" % [m, t - m * 60.0]


func gate_count() -> int:
	return _gate_pos.size()


## The gates where sectors 2 and 3 start.
func split_gates() -> PackedInt32Array:
	return _split_gates


## Returns where between the two positions the gate was crossed (0..1), or -1.
func crossing(i: int, a: Vector3, b: Vector3) -> float:
	var d := _gate_dir[i]
	var ra := a - _gate_pos[i]
	var rb := b - _gate_pos[i]
	var da := ra.dot(d)
	var db := rb.dot(d)
	if da >= 0.0 or db < 0.0:
		return -1.0
	var t := da / (da - db)
	var hit := ra.lerp(rb, t)
	if absf(hit.dot(Vector3.UP.cross(d))) > gate_half_width or absf(hit.y) > 25.0:
		return -1.0
	return t
