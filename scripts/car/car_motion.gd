class_name CarMotion
extends Node3D
## What makes a car look alive: the body leans and dives on its springs, brake discs heat up and glow, and the
## spokes smear into a disc at speed. Only looks; the driving does not feel any of it. car.gd makes one per car.

@export_group("Body (degrees per g of push)")
@export var roll := Vector2(0.9, 2.6)           ## leaning out of a corner: race cars, road cars
@export var dive := Vector2(0.6, 1.7)           ## nose down under braking, up under power: race cars, road cars
@export var lean_most := 3.2                    ## degrees; more and the wheels cut into the arches
@export var spring := 85.0                      ## how fast the body answers (1/s²)
@export var damping := 11.0                     ## how soon it settles (1/s); lower = it rocks after a corner
@export var pivot_height := 0.35                ## metres above the road it turns about

@export_group("Brake discs")
@export var heat_rate := 0.00085                ## heat for the energy the brakes take: per m/s² of slowing down, per m/s, per second
@export var cool_still := 0.05                  ## share of the heat lost per second, standing
@export var cool_moving := 0.003               ## the same, added per m/s of wind
@export var rear_share := 0.6                   ## the rear brakes do less
@export var road_car_heat := 0.2               ## road cars have bigger discs for their speed
@export var glow_from := 0.5                    ## heat at which the first dark red shows
@export var glow_strength := 1.0
@export var cold_color := Color(0.5, 0.015, 0.0)
@export var hot_color := Color(1.0, 0.26, 0.04)

@export_group("Wheel blur")
@export var blur_from := 7.0                    ## m/s at which the spokes begin to smear
@export var blur_full := 24.0
@export_range(0.0, 1.0) var blur_gaps := 0.55   ## how much the smear covers where there is only a gap between the spokes
@export_range(0.0, 1.0) var blur_solid := 0.96  ## and where there is metal all the way round

const G := 9.8
const RINGS := 26                   ## the rim is measured in this many rings
const SECTORS := 72                 ## and this many pieces of a ring
@export_range(0.0, 1.0) var blur_shade := 0.5     ## darker than a still rim, as the spokes throw shade on each other

const DEEP := 0.045                 ## metres behind the face of the rim that still count as spoke

static var _smears := {}            # model and axle -> mesh, measured once
static var _smear_lock := Mutex.new()     # measuring runs on other threads
static var _measuring := {}         # key -> its task on WorkerThreadPool

var lean := Transform3D.IDENTITY    ## of the body against the car; cameras on the body follow it
var heat := Vector2.ZERO            ## front and rear discs, 0 cold to 1 orange

var _car: Car
var _model: Node3D
var _rest: Transform3D
var _angle := Vector2.ZERO          # roll and pitch now, radians
var _turning := Vector2.ZERO        # and how fast they change
var _last := Vector3.ZERO
var _push := Vector3.ZERO
var _glow: Array[ShaderMaterial] = [null, null, null, null]
var _smear_mat: StandardMaterial3D
var _smear: Array[MeshInstance3D] = []
var _shown := Vector3(-1.0, -1.0, -1.0)     # heat front and rear, and blur, as last sent to the materials
var _spokes: Array[MeshInstance3D] = []     # the sharp rims, gone while the smear is there
var _awaited: Array = []                    # [wheel number, key] of smears still being measured


## Call once the wheels hang under their hubs, before the layers of the car's parts are set.
func setup(car: Car, model: Node3D) -> void:
	_car = car
	_model = model
	_rest = model.transform
	_last = car.linear_velocity
	var all := car.wheels()
	for i in 4:
		_heat_disc(i, all[i])
		_add_smear(i, all[i])


# ------------------------------------------------------------------ brake discs

func _heat_disc(i: int, wheel: VehicleWheel3D) -> void:
	if _car.spec.disc_material == "":
		return
	for node in wheel.get_children():
		var piece := node as MeshInstance3D
		if piece == null or not CarParts.matches(_car.spec.disc_material, piece.mesh.surface_get_material(0).resource_name):
			continue
		var box := piece.transform * piece.get_aabb()
		var g := ShaderMaterial.new()
		g.shader = load("res://shaders/disc_glow.gdshader")
		g.set_shader_parameter("to_wheel", piece.transform)
		g.set_shader_parameter("outer", maxf(box.size.y, box.size.z) * 0.5)
		var m := piece.mesh.surface_get_material(0).duplicate() as Material
		m.next_pass = g
		piece.material_override = m
		_glow[i] = g


func _warm(delta: float, speed: float) -> void:
	# Braking feels like a push to the rear (+z); without the pedal it is only the wind
	var slowing := clampf(_push.dot(_car.global_basis.z), 0.0, 20.0) if _car.brake_in > 0.05 else 0.0
	var power := slowing * speed * heat_rate * (1.0 if _car.spec.race_class == "race" else road_car_heat)
	if _car.held or _car.in_reverse:
		power = 0.0
	var loss := cool_still + cool_moving * speed
	heat.x = clampf(heat.x + (power - heat.x * loss) * delta, 0.0, 1.0)
	heat.y = clampf(heat.y + (power * rear_share - heat.y * loss) * delta, 0.0, 1.0)
	if absf(heat.x - _shown.x) < 0.002 and absf(heat.y - _shown.y) < 0.002:
		return
	_shown.x = heat.x
	_shown.y = heat.y
	for i in 4:
		if _glow[i]:
			var h := clampf(inverse_lerp(glow_from, 1.0, heat.x if i < 2 else heat.y), 0.0, 1.0)
			var c := cold_color.lerp(hot_color, h) * (h * h * glow_strength)
			# At speed the disc is seen only through the gaps of the blurred spokes, not as a whole orange ring
			c *= 1.0 - 0.9 * clampf(_shown.z, 0.0, 1.0)
			_glow[i].set_shader_parameter("colour", Vector3(c.r, c.g, c.b))


# ------------------------------------------------------------------ wheel blur

## Measuring a rim takes up to a second and a half, so in the game it runs on another thread (the first car of a
## kind drives without the smear for that moment). Tools measure at once: they can quit at any time.
func _add_smear(i: int, wheel: VehicleWheel3D) -> void:
	var key := "%s %d %d" % [_car.spec.model_path, i, 0]
	_smear_lock.lock()
	var known := _smears.has(key)
	var mesh: ArrayMesh = _smears.get(key)
	var running := _measuring.has(key)
	_smear_lock.unlock()
	if known:
		_put_smear(wheel, mesh)
		return
	var rims := []
	for node in wheel.get_children():
		var p := node as MeshInstance3D
		if p and _is_rim(p):
			rims.append([p.transform, p.mesh, p.get_aabb()])
	var side := -1.0 if i % 2 == 0 else 1.0
	var radius := _car.wheel_radius
	var looks := Vector2(blur_gaps, blur_solid)
	if "-s" in OS.get_cmdline_args() or "--script" in OS.get_cmdline_args():
		_smears[key] = _measure(rims, side, radius, looks)
		_put_smear(wheel, _smears[key])
		return
	if not running:
		CarParts.after_garage(self, CarMotion._start_measuring.bind(key, rims, side, radius, looks))
	_awaited.append([i, key])


static func _start_measuring(key: String, rims: Array, side: float, radius: float, looks: Vector2) -> void:
	_smear_lock.lock()
	if not _measuring.has(key) and not _smears.has(key):
		_measuring[key] = WorkerThreadPool.add_task(func() -> void:
			var made := _measure(rims, side, radius, looks)
			_smear_lock.lock()
			_smears[key] = made
			_smear_lock.unlock(), false, "wheel smear")
	_smear_lock.unlock()


## Puts the smears in that were measured meanwhile.
func _take_smears() -> void:
	var wheels := _car.wheels()
	for w in _awaited.duplicate():
		_smear_lock.lock()
		var known := _smears.has(w[1])
		var mesh: ArrayMesh = _smears.get(w[1])
		_smear_lock.unlock()
		if known:
			_awaited.erase(w)
			_put_smear(wheels[w[0]], mesh)
			_shown.z = -1.0              # shown or hidden as the speed asks, from this step on


## Whether a rim is still being measured; game.gd lets frames run until this is false before it quits.
static func busy() -> bool:
	_smear_lock.lock()
	for key in _measuring.keys():
		if WorkerThreadPool.is_task_completed(_measuring[key]):
			WorkerThreadPool.wait_for_task_completion(_measuring[key])
			_measuring.erase(key)
	var left := not _measuring.is_empty()
	_smear_lock.unlock()
	return left


func _put_smear(wheel: VehicleWheel3D, mesh: ArrayMesh) -> void:
	if mesh == null:
		return
	if _smear_mat == null:
		_smear_mat = StandardMaterial3D.new()
		_smear_mat.vertex_color_use_as_albedo = true
		_smear_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_smear_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_smear_mat.albedo_color = Color(blur_shade, blur_shade, blur_shade, 0.0)
		_smear_mat.metallic = 0.75
		_smear_mat.metallic_specular = 0.25
		_smear_mat.roughness = 0.6
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.name = "Smear"                     # ghost_car.gd leaves it out
	m.material_override = _smear_mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visible = false
	for node in wheel.get_children():
		if node is MeshInstance3D and _is_rim(node):
			_spokes.append(node)
	wheel.add_child(m)
	_smear.append(m)


## Looks at the rim from outside, ring by ring: how much of the way round is metal, which colour, and how far out
## its face lies. From that it turns a thin shell that shows what the eye sees of a fast wheel. `rims`: [transform,
## mesh, box] of the rim's pieces under the wheel; `side` = which x is outside; `looks`: blur_gaps and blur_solid.
## Touches no node, so it can run on another thread.
static func _measure(rims: Array, side: float, radius: float, looks: Vector2) -> ArrayMesh:
	var depth := PackedFloat32Array()
	depth.resize(RINGS * SECTORS)
	depth.fill(-INF)
	var shade := PackedColorArray()
	shade.resize(RINGS * SECTORS)
	var most := 0.0
	for r: Array in rims:
		var b: AABB = (r[0] as Transform3D) * (r[2] as AABB)
		if b.size.y < radius * 1.9:
			most = maxf(most, maxf(b.size.y, b.size.z) * 0.5)
	if most < 0.1:
		return null
	for r: Array in rims:
		var xf: Transform3D = r[0]
		var mesh: Mesh = r[1]
		var mat := mesh.surface_get_material(0) as BaseMaterial3D
		var flat := mat.albedo_color if mat else Color.GRAY
		var img: Image = null
		if mat and mat.albedo_texture:
			img = mat.albedo_texture.get_image()
			if img and img.is_compressed():
				img = img.duplicate()
				if img.decompress() != OK:
					img = null
		var a := mesh.surface_get_arrays(0)
		var v: PackedVector3Array = xf * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for t in range(0, ix.size(), 3):
			var p0 := v[ix[t]]
			var p1 := v[ix[t + 1]]
			var p2 := v[ix[t + 2]]
			var c := flat
			if img and uv.size() == v.size():
				var at := (uv[ix[t]] + uv[ix[t + 1]] + uv[ix[t + 2]]) / 3.0
				c *= img.get_pixel(int(fposmod(at.x, 1.0) * (img.get_width() - 1)), int(fposmod(at.y, 1.0) * (img.get_height() - 1)))
			# Enough points on the triangle that none of the pieces it covers is skipped
			var n := clampi(ceili(maxf(p0.distance_to(p1), maxf(p1.distance_to(p2), p2.distance_to(p0))) / 0.008), 1, 24)
			for j in n + 1:
				for k in n + 1 - j:
					var q := p0 + (p1 - p0) * (float(j) / n) + (p2 - p0) * (float(k) / n)
					var ring := int(Vector2(q.y, q.z).length() / most * RINGS)
					if ring >= RINGS:
						continue
					var cell := ring * SECTORS + int((atan2(q.y, q.z) + PI) / TAU * SECTORS) % SECTORS
					if q.x * side > depth[cell]:
						depth[cell] = q.x * side
						shade[cell] = c
	var face := PackedFloat32Array()
	var tint := PackedColorArray()
	for ring in RINGS:
		var row := Array(depth.slice(ring * SECTORS, (ring + 1) * SECTORS)).filter(func(x: float) -> bool: return x > -1.0)
		if row.size() < SECTORS / 8:
			face.append(-INF)
			tint.append(Color(0.02, 0.02, 0.02, 0.0))
			continue
		row.sort()
		var front: float = row[int(row.size() * 0.9)]
		var sum := Color(0, 0, 0, 0)
		var count := 0
		for s in SECTORS:
			if depth[ring * SECTORS + s] > front - DEEP:
				sum += shade[ring * SECTORS + s]
				count += 1
		var cover := float(count) / SECTORS
		face.append(front)
		# Between the spokes the eye sees the dark inside of the wheel
		var c := sum / maxf(count, 1.0) * cover
		c.a = lerpf(looks.x, looks.y, cover)
		tint.append(c)
	for pass_over in 2:                   # rings without metal take the depth of their neighbour
		for ring in (range(RINGS) if pass_over == 0 else range(RINGS - 1, -1, -1)):
			var from: int = ring - 1 if pass_over == 0 else ring + 1
			if face[ring] < -1.0 and from >= 0 and from < RINGS:
				face[ring] = face[from]
	if face[0] < -1.0:
		return null
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const ROUND := 40
	for ring in RINGS:
		var r := (ring + 0.5) / RINGS * most * 0.985
		for s in ROUND + 1:
			var w := TAU * s / ROUND
			st.set_color(tint[ring])
			st.set_normal(Vector3(side, 0.0, 0.0))
			st.add_vertex(Vector3((face[ring] + 0.004) * side, cos(w) * r, sin(w) * r))
	for ring in RINGS - 1:
		for s in ROUND:
			var i0 := ring * (ROUND + 1) + s
			for i in [i0, i0 + 1, i0 + ROUND + 1, i0 + 1, i0 + ROUND + 2, i0 + ROUND + 1]:
				st.add_index(i)
	return st.commit()


func _is_rim(p: MeshInstance3D) -> bool:
	var n := p.mesh.surface_get_material(0).resource_name
	return not CarParts.matches(_car.spec.tyre_material, n) and (_car.spec.disc_material == "" or not CarParts.matches(_car.spec.disc_material, n))


# ------------------------------------------------------------------ every step

func _physics_process(delta: float) -> void:
	if _car == null:
		return
	if not _awaited.is_empty():
		_take_smears()
	var b := _car.global_basis
	var v := _car.linear_velocity
	var speed := v.length()
	_warm(delta, speed)
	var fade := smoothstep(blur_from, blur_full, absf(v.dot(b.z)))
	if _smear_mat and fade != _shown.z:            # above 90 km/h it is always 1
		_shown.z = fade
		_smear_mat.albedo_color.a = fade
		for m in _smear:
			m.visible = fade > 0.01
		for m in _spokes:
			m.transparency = fade
			m.visible = fade < 0.99
	# What the body feels, smoothed, as single steps are rough. Being put somewhere else is no push.
	var felt := (v - _last) / maxf(delta, 0.001)
	_last = v
	if felt.length() > 60.0:
		felt = Vector3.ZERO
	_push = _push.lerp(felt, 1.0 - exp(-14.0 * delta))
	var road := 0 if _car.spec.race_class == "race" else 1
	var want := Vector2(_push.dot(b.x) * roll[road], -_push.dot(b.z) * dive[road]) / G
	var most := deg_to_rad(lean_most)
	want = Vector2(deg_to_rad(want.x), deg_to_rad(want.y)).clampf(-most, most)
	_turning += ((want - _angle) * spring - _turning * damping) * minf(delta, 0.03)
	_angle = (_angle + _turning * minf(delta, 0.03)).clampf(-most, most)
	var turn := Basis(Vector3.BACK, _angle.x) * Basis(Vector3.RIGHT, _angle.y)
	var pivot := Vector3(0.0, pivot_height, 0.0)
	lean = Transform3D(turn, pivot - turn * pivot)
	_model.transform = lean * _rest
