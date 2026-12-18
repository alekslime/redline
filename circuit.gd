class_name Circuit
extends Node3D
## A circuit (`spec`, see track_spec.gd): loads the model, makes the road, kerbs, grass, sand and walls solid,
## spawns the car on the start line and times laps.
## Lap gates follow the track's racing line. T puts the car back on the track.

signal lap_completed(lap_number: int, lap_time: float, is_best: bool)
signal sector_completed(sector: int, time: float, best: float)     ## best = before this one; -1 = none yet

@export var spec: TrackSpec = preload("res://tracks/silverstone.tres")
@export var gate_spacing := 400.0         ## metres between timing gates (the lap counts only if all are passed)
@export var gate_half_width := 45.0       ## how far either side of the line a gate counts
@export var fall_limit := 8.0            ## metres below the lowest road point before the car is put back

## Material names of other models that mean the same as a Silverstone one, so the tables below serve every circuit.
## Suzuka's materials are only numbered; what each is was found from its picture and where it lies.
const ALIASES := {
	"282_69": "asphalt", "282_64": "asphalt", "road_patch": "asphalt",
	"282_63": "asph_pitlane", "282_65": "asph_pitlane", "282_66": "asph_pitlane", "282_67": "asph_pitlane", "282_68": "asph_pitlane",
	"282_56": "grass", "282_57": "grass", "282_58": "grass", "282_60": "grass", "282_61": "grass", "282_62": "grass",
	"282_9": "grass", "282_59": "sand", "282_10": "curb_new", "282_7": "curb",     # 282_9: the green inside the chicane
	"282_1": "walls2", "282_2": "walls2", "282_5": "walls2", "282_27": "walls2", "282_52": "walls2", "282_53": "walls2",
	"282_38": "walls2", "282_90": "walls2",     # the bridge's side walls on the road below, the pit wall
	"282_8": "barriers1", "282_6": "tyreswall",
}

## The name the tables below know a material by.
static func surface(material_name: String) -> String:
	var n := material_name.to_lower()
	return ALIASES.get(n, n)


# Surfaces that get collision, matched against the start of the material name (by tools/split_track.gd, so
# import the models again after a change).
const SOLID := ["asphalt", "asph_pitlane", "curb", "grass", "sand", "top2", "barriers1", "tyreswall", "walls2", "jersey"]
const NOT_SOLID := ["top2_refl"]

## How each ground material is drawn by surface.gdshader (matched like SOLID, first hit wins).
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
## How each solid surface feels to a tyre (matched like SOLID, first hit wins; walls have no entry).
## dry / wet: share of the car's own grip. roll / plough: what it costs to roll through it, in m/s² of braking for
## the whole car; `kind` picks the dust and tracks; `roll` is always there, `plough` is added for every m/s of speed.
const FEEL := {
	"asph": {dry = 1.0, wet = 0.74, roll = 0.0, plough = 0.0, hard = true},
	"curb": {dry = 1.0, wet = 0.62, roll = 0.0, plough = 0.0, hard = true},
	"grass": {kind = "grass", dry = 0.5, wet = 0.36, roll = 0.8, plough = 0.05, hard = false},
	"top2": {kind = "grass", dry = 0.5, wet = 0.36, roll = 0.8, plough = 0.05, hard = false},
	"sand-bordini": {dry = 1.0, wet = 0.62, roll = 0.0, plough = 0.0, hard = true},       # the concrete edge of the road
	"sand": {kind = "sand", dry = 0.45, wet = 0.42, roll = 1.5, plough = 0.16, hard = false},
}
## Painted or rubbered surfaces that keep their own material but turn shiny when wet.
const WET := ["groove", "curb", "walls", "jersey", "barriers"]
## Flat on the ground or too small to matter: casting a shadow would only cost time.
const NO_SHADOW := ["asph", "grass", "top2", "sand", "groove", "curb", "cameraman", "misc", "hotellogo", "adv_add", "flag", "distanz"]
## Glass that lights up at night.
const WINDOWS := ["hotel.glasses", "newbridge.glasses"]
## Leaves drawn cut out instead of blended: soft blended edges show a pale rim against a dark sky (night, rain),
## and blended leaves can be drawn in the wrong order behind each other.
const CUT_OUT := ["merged_materials"]
const LEAF_ROUGHNESS := 0.95
const LEAF_SPECULAR := 0.1            ## leaves that shine catch the sky at a low angle and turn pale blue far away
## Outdoor metal is dull. Smoother or more metallic than this, the sun flashes on it in white blobs. Not for glass.
const SMOOTHEST := 0.6
const MOST_METALLIC := 0.3

const LINE_STEP := 4.9          ## metres between two points of the racing line, about
const GRID_SLOTS := 10
const GRID_FIRST := 20.0        ## metres from the start line to the first car
const GRID_STEP := 8.0          ## metres between one grid position and the next

static var _noise: ImageTexture    ## made once and kept, so a restart does not wait for it again
static var _scenes := {}           ## same for the models, by path

var car: Car
var start_slot := 0            ## grid position of the player, 0 = pole
var lap := 1
var laps := 0                  ## length of the race; 0 = practice without end
var lap_time := 0.0            ## seconds on the current lap
var last_time := -1.0          ## -1 = none yet
var best_time := -1.0
var running := false
var lap_counts := true         ## false = this lap can't become the best one
## Each lap falls into three sectors of about the same length. Times of this lap (-1 = not yet, or a gate missed)
## and the best of each (only from laps that count; ghost_car.gd keeps them per car and weather on disk).
var sectors: Array[float] = [-1.0, -1.0, -1.0]
var best_sectors: Array[float] = [-1.0, -1.0, -1.0]

var _line: PackedVector3Array
var _room: PackedVector2Array          # metres to the white line, left and right of every point
var _middle: PackedVector3Array
var _gate_pos := PackedVector3Array()
var _gate_dir := PackedVector3Array()
var _next_gate := 0
var _split := 0.0                      # lap time where the last sector ended
var _split_gates := PackedInt32Array()  # the gates where sectors 2 and 3 start
var _prev_pos := Vector3.ZERO
var _min_y := 0.0
var _solid_count := 0
var _ground: Array[ShaderMaterial] = []
var _wet := {}                         # material -> its dry roughness
var _windows: Array[BaseMaterial3D] = []


func _ready() -> void:
	var data: GDScript = load(spec.line_path)
	_line = data.line()
	_room = data.room()
	_middle = _road_middle()
	_ensure_input()
	_load_model()
	_build_gates()
	var grid := StartGrid.new()
	grid.circuit = self
	add_child(grid)


## Awaiting this lets the physics server register the new collision before the car is placed.
func ground_ready() -> void:
	await get_tree().physics_frame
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
		_dress(tiles, mat as BaseMaterial3D, mname)
		if not whole.has_meta(&"solid"):
			continue
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = whole.get_meta(&"solid")
		body.add_child(cs)
		for key in FEEL:
			if mname.begins_with(key):
				body.set_meta(&"feel", FEEL[key])       # car.gd asks the ground under each wheel
				break
		whole.add_child(body)
		_solid_count += 1


## Gives the ground its own shader and sharpens every other texture seen at a low angle.
func _dress(tiles: Array[MeshInstance3D], mat: BaseMaterial3D, mname: String) -> void:
	if mat == null:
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
		sm.shader = load("res://surface.gdshader")
		sm.set_shader_parameter("albedo_tex", mat.albedo_texture)
		sm.set_shader_parameter("uv_scale", Vector2(mat.uv1_scale.x, mat.uv1_scale.y))
		sm.set_shader_parameter("uv_offset", Vector2(mat.uv1_offset.x, mat.uv1_offset.y))
		sm.set_shader_parameter("noise_tex", _noise_texture())
		for p in look:
			sm.set_shader_parameter(p, look[p])
		for mi in tiles:
			mi.set_surface_override_material(0, sm)
		_ground.append(sm)
		return
	for key in CUT_OUT:
		if mname.begins_with(key):
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			mat.alpha_scissor_threshold = 0.5
			mat.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
			mat.roughness = LEAF_ROUGHNESS       # the model asks for no shine, which Godot does not read
			mat.metallic_specular = LEAF_SPECULAR
			return
	if not mname.contains("glass") and mname != "top2_refl.001":
		mat.roughness = maxf(mat.roughness, SMOOTHEST)
		mat.metallic = minf(mat.metallic, MOST_METALLIC)
	for key in WET:
		if mname.begins_with(key) and not _wet.has(mat):
			_wet[mat] = mat.roughness
	for key in WINDOWS:
		if mname.begins_with(key) and not _windows.has(mat):
			_windows.append(mat)


func set_wetness(w: float) -> void:
	for sm in _ground:
		sm.set_shader_parameter("wetness", w)
	for mat in _wet:
		mat.roughness = lerpf(_wet[mat], 0.22, w)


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
	return along(-GRID_FIRST - slot * GRID_STEP).translated_local(Vector3(-3.6 if slot % 2 == 0 else 3.6, 0.0, 0.0))


func _ensure_input() -> void:
	if InputMap.has_action("reset_track"):
		return
	InputMap.add_action("reset_track")
	var e := InputEventKey.new()
	e.physical_keycode = KEY_T
	InputMap.action_add_event("reset_track", e)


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
	_prev_pos = c.global_position


## Start of the race: on the grid, 20 m or more before the start line, so the first lap starts the clock as you cross it.
func spawn(c: Car) -> void:
	car = c
	_stand(c, grid_slot(start_slot))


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


## The race starts again: car on the grid, clock at zero. The best time stays.
func restart(c: Car) -> void:
	lap = 1
	lap_time = 0.0
	last_time = -1.0
	running = false
	lap_counts = true
	_next_gate = 0
	sectors = [-1.0, -1.0, -1.0]
	c.reset_state()
	spawn(c)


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


func _physics_process(delta: float) -> void:
	if car == null:
		return
	if (Input.is_action_just_pressed("reset_track") and not car.held) or car.global_position.y < _min_y - fall_limit:
		place_car(car, nearest_index(car.global_position))
	var pos := car.global_position
	var before := lap_time
	if running:
		lap_time += delta
	# A gate counts when it is the next one, or the one after (so one missed gate doesn't spoil the lap).
	var g := _gate_pos.size()
	var reach := 1 if not running else 2
	for k in reach:
		var target := (_next_gate + k) % g
		var t := _cross(target, _prev_pos, pos)
		if t < 0.0:
			continue
		if running and k == 1 and (_next_gate % g) in _split_gates:
			_split = -1.0                  # the gate between two sectors was missed: neither gets a time
		if target == 0:
			if running:
				_finish_lap(before + t * delta)
			running = true
			lap_time = (1.0 - t) * delta
			_next_gate = 1
			sectors = [-1.0, -1.0, -1.0]
			_split = 0.0
		else:
			if running and target in _split_gates:
				_end_sector(_split_gates.find(target), before + t * delta)
			_next_gate += k + 1
		break
	_prev_pos = pos


func _end_sector(s: int, split: float) -> void:
	var time := split - _split if _split >= 0.0 else -1.0
	_split = split
	if time < 0.0:
		return
	sectors[s] = time
	var best := best_sectors[s]
	if lap_counts and (best < 0.0 or time < best):
		best_sectors[s] = time
	sector_completed.emit(s, time, best)


func _finish_lap(time: float) -> void:
	_end_sector(2, time)
	last_time = time
	var is_best := lap_counts and (best_time < 0.0 or time < best_time)
	if is_best:
		best_time = time
	lap_counts = true
	lap_completed.emit(lap, time, is_best)
	lap += 1


## Returns where between the two positions the gate was crossed (0..1), or -1.
func _cross(i: int, a: Vector3, b: Vector3) -> float:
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
