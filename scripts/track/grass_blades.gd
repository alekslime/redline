class_name GrassBlades
extends Node3D
## Real blades of grass beside the road. The ground itself stays a picture; the blades stand on it, in its colour,
## and only near the camera, where a flat picture gives itself away. Set `circuit` (trackside.gd does).

@export var circuit: Circuit

@export_group("Where")
@export var beside_road := 11.0              ## metres from the white line that get blades
@export var tufts := 4.5                     ## per square metre, right at the road
@export var tufts_far := 2.2                 ## and at the far edge
@export var sight: Array[float] = [0.0, 28.0, 42.0, 60.0]     ## metres they are seen, at low (none), medium, high, ultra

@export_group("Blades")
@export var blades := 26                      ## in one tuft
@export var tuft_width := 0.6               ## metres
@export var height := Vector2(0.06, 0.15)
@export var blade_width := 0.014

const CELL := 4.0
const NOTHING: PackedInt32Array = []
const A_FRAME := 25              ## blocks added in one frame: all 900 at once stopped the picture for a moment
const BLOCK := 16.0             ## metres; tufts this close together are drawn as one

var _blocks: Array[MultiMeshInstance3D] = []
var _materials := {}            # the ground's material -> the blades' one
var _found := {}                # block and material -> places, filled by the worker
var _ready_blocks := {}         # block and material -> [middle, numbers for its MultiMesh]
var _keys := []                 # of _ready_blocks, those that still have to be added
var _tuft_mesh: ArrayMesh
var _work := -1
var _stop := false              # the circuit is being left: the worker gives up


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS      # the menu stops the game, but should show the grass
	# Looking through the ground takes a few seconds, so it is done beside the game
	var jobs := []
	for mname in ["grass", "282_56", "282_57", "282_60", "282_61", "282_62", "grass-ext-shad"]:
		for mi in circuit.parts(mname):
			var sm := mi.get_surface_override_material(0) as ShaderMaterial
			if sm:
				jobs.append([mi.mesh.surface_get_arrays(0), mi.global_transform, sm])
	_work = WorkerThreadPool.add_task(_search.bind(jobs))


func _process(_delta: float) -> void:
	if _work >= 0 and WorkerThreadPool.is_task_completed(_work):
		WorkerThreadPool.wait_for_task_completion(_work)
		_work = -1
		_keys = _ready_blocks.keys()
		var rng := RandomNumberGenerator.new()
		rng.seed = 22
		_tuft_mesh = _tuft(rng)
	if _tuft_mesh:
		_build()
		if _keys.is_empty():
			_ready_blocks.clear()
			set_quality(GameSettings.quality)
			set_process(false)


func _exit_tree() -> void:
	_stop = true
	if _work >= 0:
		WorkerThreadPool.wait_for_task_completion(_work)


func set_quality(level: int) -> void:
	visible = sight[level] > 0.0
	for b in _blocks:
		b.visibility_range_end = sight[level] + BLOCK * 0.5
	for m: ShaderMaterial in _materials.values():
		m.set_shader_parameter("sight", sight[level])


func set_snow(amount: float) -> void:
	for m: ShaderMaterial in _materials.values():
		m.set_shader_parameter("snow", amount)


func set_wetness(w: float) -> void:
	for m: ShaderMaterial in _materials.values():
		m.set_shader_parameter("wetness", w)


## Runs in a worker thread: reads meshes, touches no nodes. First chooses the places along the road, then finds
## the ground under each, as most of the grass of a circuit is nowhere near it.
func _search(jobs: Array) -> void:
	var spots := PackedVector3Array()      # three for each tuft: its middle and both sides, so none hangs over the edge
	var places := _places(spots)
	var ground := PackedVector3Array()     # where the middles meet the grass
	ground.resize(spots.size() / 3)
	var met := PackedByteArray()           # which of the three did
	met.resize(ground.size())
	var kind := []
	kind.resize(ground.size())
	for job: Array in jobs:
		var xf: Transform3D = job[1]
		var v: PackedVector3Array = job[0][Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = job[0][Mesh.ARRAY_INDEX]
		for t in range(0, ix.size(), 3):
			if _stop:
				return
			var p0 := xf * v[ix[t]]
			var e1 := xf * v[ix[t + 1]] - p0
			var e2 := xf * v[ix[t + 2]] - p0
			var flat := e1.x * e2.z - e1.z * e2.x          # twice its area from above
			if absf(flat) < 0.01 or absf(flat) < e1.cross(e2).length() * 0.5:      # steeper than 60 degrees
				continue
			var low := Vector2i(floori((p0.x + minf(0.0, minf(e1.x, e2.x))) / CELL), floori((p0.z + minf(0.0, minf(e1.z, e2.z))) / CELL))
			var high := Vector2i(floori((p0.x + maxf(0.0, maxf(e1.x, e2.x))) / CELL), floori((p0.z + maxf(0.0, maxf(e1.z, e2.z))) / CELL))
			for x in range(low.x, high.x + 1):
				for z in range(low.y, high.y + 1):
					for id: int in places.get(Vector2i(x, z), NOTHING):
						var q := spots[id]
						var dx := q.x - p0.x
						var dz := q.z - p0.z
						var a := (dx * e2.z - dz * e2.x) / flat
						var b := (e1.x * dz - e1.z * dx) / flat
						if a < 0.0 or b < 0.0 or a + b > 1.0:
							continue
						var p := p0 + e1 * a + e2 * b
						if absf(p.y - q.y) > 4.0:          # under or over a bridge
							continue
						met[id / 3] |= 1 << (id % 3)
						if id % 3 == 0:
							ground[id / 3] = p
							kind[id / 3] = job[2]
	for i in ground.size():
		if met[i] == 7:
			var key := [kind[i], Vector2i(floori(ground[i].x / BLOCK), floori(ground[i].z / BLOCK))]
			if not _found.has(key):
				_found[key] = PackedVector3Array()
			_found[key].append(ground[i])
	_pack()


## Fills `spots` with places where tufts could stand: thick beside the road, thinner further away. y is the road's
## height. Returns their numbers by squares of CELL metres.
func _places(spots: PackedVector3Array) -> Dictionary:
	var line := circuit.line_points()
	var near := {}                  # square -> the closest point of the line
	var close := {}                 # and how close, squared
	for i in line.size():
		var r := circuit.room(i)
		var reach := ceili((maxf(r.x, r.y) + beside_road) / CELL) + 1
		var c := Vector2i(floori(line[i].x / CELL), floori(line[i].z / CELL))
		for x in range(c.x - reach, c.x + reach + 1):
			for z in range(c.y - reach, c.y + reach + 1):
				var key := Vector2i(x, z)
				var d := Vector2((x + 0.5) * CELL - line[i].x, (z + 0.5) * CELL - line[i].z).length_squared()
				if d < close.get(key, INF):
					close[key] = d
					near[key] = i
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var out := {}
	for key: Vector2i in near:
		if _stop:
			return out
		var i: int = near[key]
		var across := circuit.direction(i).cross(Vector3.UP)
		var r := circuit.room(i)
		for k in roundi(CELL * CELL * tufts):
			var p := Vector3((key.x + rng.randf()) * CELL, line[i].y, (key.y + rng.randf()) * CELL)
			var side := (p - line[i]).dot(across)
			var off := side - r.y if side > 0.0 else -side - r.x
			if off > 0.35 and off < beside_road and rng.randf() < lerpf(1.0, tufts_far / tufts, off / beside_road):
				for q: Vector3 in [p, p + across * tuft_width * 0.55, p - across * tuft_width * 0.55]:
					var cell := Vector2i(floori(q.x / CELL), floori(q.z / CELL))
					if not out.has(cell):
						out[cell] = PackedInt32Array()
					out[cell].append(spots.size())
					spots.append(q)
	return out


## The next few blocks.
func _build() -> void:
	for i in mini(A_FRAME, _keys.size()):
		var key: Array = _keys.pop_back()
		var block: Array = _ready_blocks[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _tuft_mesh
		mm.instance_count = block[1].size() / 12
		mm.buffer = block[1]
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.position = block[0]
		mmi.material_override = _material_for(key[0])
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		mmi.visibility_range_end = sight[GameSettings.quality] + BLOCK * 0.5
		add_child(mmi)
		_blocks.append(mmi)


## Turns the places of each block into what a MultiMesh wants: its middle and twelve numbers per tuft.
func _pack() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	for key: Array in _found:
		if _stop:
			return
		var places: PackedVector3Array = _found[key]
		var middle := Vector3.ZERO
		for p in places:
			middle += p / places.size()
		var data := PackedFloat32Array()
		data.resize(places.size() * 12)
		for i in places.size():
			var turn := rng.randf() * TAU
			var size := rng.randf_range(0.75, 1.25)
			var c := cos(turn) * size
			var s := sin(turn) * size
			var o := places[i] - middle
			var at := i * 12
			data[at] = c
			data[at + 2] = s
			data[at + 3] = o.x
			data[at + 5] = size
			data[at + 7] = o.y
			data[at + 8] = -s
			data[at + 10] = c
			data[at + 11] = o.z
		_ready_blocks[key] = [middle, data]
	_found.clear()


## The blades take every number of the ground below them, so they always have its colour.
func _material_for(ground: ShaderMaterial) -> ShaderMaterial:
	if not _materials.has(ground):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/grass_blades.gdshader")
		for p in ["albedo_tex", "uv_scale", "uv_offset", "metres", "tint", "saturation", "noise_tex", "patches", "wetness", "snow"]:
			var value: Variant = ground.get_shader_parameter(p)
			if value != null:
				m.set_shader_parameter(p, value)
		_materials[ground] = m
	_materials[ground].set_shader_parameter("sight", sight[GameSettings.quality])
	return _materials[ground]


## Some blades around the origin: narrow triangles, leaning outwards. UV.y is how far up the blade.
func _tuft(rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in blades:
		var turn := rng.randf() * TAU
		var foot := Vector3(rng.randf_range(-0.5, 0.5), 0.0, rng.randf_range(-0.5, 0.5)) * tuft_width
		var across := Vector3(cos(turn), 0.0, sin(turn)) * blade_width * 0.5
		var lean := Vector3(rng.randf_range(-0.5, 0.5), 0.0, rng.randf_range(-0.5, 0.5))
		var high := rng.randf_range(height.x, height.y)
		var tip := foot + (Vector3.UP + lean) * high
		for c: Array in [[foot - across, 0.0], [foot + across, 0.0], [tip, 1.0]]:
			st.set_uv(Vector2(float(i) / blades, c[1]))
			st.set_normal(across.normalized() * signf((c[0] - foot).dot(across)) if c[1] == 0.0 else Vector3.ZERO)     # which way it widens, see the shader
			st.add_vertex(c[0])
	return st.commit()
