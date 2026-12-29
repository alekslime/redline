class_name CarDamage
extends Node3D
## What crashes do to a car: the bodywork dents and crumples where it was hit, and with GameSettings.damage on Full
## it also loses power, pulls to one side and smokes. It stays until the race restarts (repair()).
##
## Every outside part bends the same way at the same spot, or the parts behind a panel would poke through it. So the
## car's parts (all but the cabin and the wheels) are read back from the graphics card once per kind of car, on
## another thread, with a grid of where their points lie. A hit gives the parts near it meshes of this car's own
## (made on another thread too) and moves only the points near the hit, a little every frame, within a time budget
## shared by all cars: the metal folds over a few frames instead of the game stopping for it. The light is bent with
## the surface, so a dent shows in the reflections and not only in the outline.

@export var dent_from := 1.8          ## m/s lost at once before the bodywork gives
@export var dent_per := 0.026         ## metres of dent for every m/s above that
@export var dent_most := 0.42         ## deepest single dent, metres
@export var crush_most := 0.6         ## deepest any point can go, all dents together
@export var reach := 0.55             ## radius of a dent at dent_from, metres; harder hits dent a wider area
@export var reach_per := 0.04        ## extra radius for every m/s above dent_from
@export var reach_most := 1.4
@export var power_lost := 0.35        ## share of the power gone with the engine wrecked
@export var pull_most := 0.035        ## radians the steering pulls with the front wheels knocked out of line
@export var smoke_from := 0.35        ## engine damage at which it starts to smoke

const CELL := 0.3                     # grid cell, metres
const BUDGET_USEC := 2500             # time per frame all cars together may spend bending metal
const BATCH := 1200                   # points bent before they are sent to the card, which takes time of its own
const FEW := 160                      # points per part kept to find where a hit landed
## Cars with the engine behind the driver: the smoke comes out at the back
const ENGINE_BEHIND := ["ferrari_f40", "ferrari_f40_patrol", "ferrari_enzo", "porsche_911", "lamborghini_aventador",
	"bugatti_veyron", "renault_twingo", "smart_fortwo", "scania_bus", "maserati_gt3"]

# Per kind of car and part, made once and shared while a car of that kind is about (see _users)
static var _shapes := {}              # key -> {arrays, lods, materials, car_pos, grid, few}, or {} if it can't bend
static var _users := {}               # key -> how many cars use it; the shape is let go at 0
static var _lock := Mutex.new()
static var _tasks: Array[int] = []    # work on other threads; see busy()
static var _frame := -1
static var _spent := 0                # microseconds used of this frame's budget

var engine := 0.0                     ## 0..1, from hits at the ends of the car: less power, smoke
var pull := 0.0                       ## radians added to the steering, from hits on the front wheels
var dents := 0                        ## how many hits left a mark

var _car: Car
var _parts: Array[Dictionary] = []    # {mi, xf, key, own (this car's mesh once made), gen}
var _box := AABB()                    # of all parts, in the car's space
var _few := PackedVector3Array()      # points of all parts, to find where a hit landed
var _last := 0                        # msec of the last dent: scraping along a wall is not a hundred dents
var _jobs: Array[Dictionary] = []     # dents still being bent: {part, at, push, depth, radius, cells, next}
var _waiting: Array[Vector3] = []     # hits that came before the parts were read
var _made := {}                       # part -> [gen, own] made on another thread, to be put in (under _lock)
var _using := false                   # whether it counts in _users
var _asked := false                   # whether its shapes were asked for
var _smoke: CPUParticles3D


## `parts`: MeshInstance3D -> where it sits on the car.
func setup(car: Car, parts: Dictionary) -> void:
	_car = car
	set_process(false)
	for mi: MeshInstance3D in parts:
		if not mi.mesh is ArrayMesh or _on_wheel(mi):
			continue
		var xf: Transform3D = parts[mi]
		var key := "%s|%d" % [car.spec.resource_path, mi.mesh.get_instance_id()]
		_parts.append({"mi": mi, "xf": xf, "key": key, "own": null, "gen": 0, "making": false})
		var box := xf * mi.mesh.get_aabb()
		_box = box if _box.size == Vector3.ZERO else _box.merge(box)
	_use()
	# An opponent's are read at its first crash: most never have one, and nine kinds of car are a lot to read
	if not car.light:
		_read()


func _enter_tree() -> void:
	_use()


## Counts this car among those that need the shapes. Opponents are taken out of the race and put back in.
func _use() -> void:
	if _using or not _shows() or _parts.is_empty():
		return
	_using = true
	_lock.lock()
	for p in _parts:
		_users[p.key] = _users.get(p.key, 0) + 1
	_lock.unlock()


## Reads the meshes back on another thread, so a crash does not hold up a frame.
func _read() -> void:
	if _asked or not _using:
		return
	_asked = true
	var todo := _parts.map(func(p: Dictionary) -> Array: return [p.key, p.mi.mesh, p.xf])
	# Deeper in than any dent reaches: those points never move
	var half := (_box.size * 0.5 - Vector3.ONE * (crush_most + 0.2)).max(Vector3.ZERO)
	var inner := AABB(_box.get_center() - half, half * 2.0)
	CarParts.after_garage(self, CarDamage._start_shaping.bind(todo, inner, _car.light))


static func _start_shaping(todo: Array, inner: AABB, soon: bool) -> void:
	CarParts.in_turn(func() -> void:
		for t: Array in todo:
			_shape(t[0], t[1], t[2], inner), soon)


## Dents are only made where they can be seen: not with damage off, nor in the tools that run without a window.
static func _shows() -> bool:
	return GameSettings.damage != GameSettings.Damage.OFF and DisplayServer.get_name() != "headless"


func _exit_tree() -> void:
	if not _using:
		return
	_using = false
	_asked = false
	_lock.lock()
	for p in _parts:
		var n: int = _users.get(p.key, 0) - 1
		if n <= 0:
			_users.erase(p.key)
			_shapes.erase(p.key)
		else:
			_users[p.key] = n
	_lock.unlock()


## Whether work is still going on on other threads. Never wait for that by blocking: reading a mesh there needs the
## main thread to keep running frames (see CarParts.stop()). game.gd lets frames run until this is false before it quits.
static func busy() -> bool:
	for t in _tasks.duplicate():
		if WorkerThreadPool.is_task_completed(t):
			WorkerThreadPool.wait_for_task_completion(t)
			_tasks.erase(t)
	return not _tasks.is_empty()


func _on_wheel(n: Node) -> bool:
	while n and n != _car:
		if n is VehicleWheel3D:
			return true
		n = n.get_parent()
	return false


## Engine power left, 0..1.
func power() -> float:
	return 1.0 - power_lost * engine if GameSettings.damage == GameSettings.Damage.FULL else 1.0


func steer_pull() -> float:
	return pull if GameSettings.damage == GameSettings.Damage.FULL else 0.0


## Whether the car is still being bent (for the tests).
func bending() -> bool:
	return not _jobs.is_empty() or not _waiting.is_empty()


## A hit: `jolt` is the change of speed in the car's own space (it points away from what was hit).
func take(jolt: Vector3) -> void:
	if GameSettings.damage == GameSettings.Damage.OFF or _parts.is_empty():
		return
	var strength := jolt.length()
	if strength < dent_from or jolt.y > strength * 0.7:       # landing on its wheels is what springs are for
		return
	var now := Time.get_ticks_msec()
	if now - _last < 120:
		return
	_last = now
	var push := jolt / strength                    # the panels go the way the car was pushed
	var over := strength - dent_from
	# What it does to the machinery: the ends hold the engine and radiator, the front corners the steering
	var share := clampf(over / 25.0, 0.0, 1.0)
	if absf(push.z) > 0.5:
		engine = minf(engine + share * 0.45, 1.0)
	if push.z > 0.2 and absf(push.x) > 0.4:
		pull = clampf(pull + signf(push.x) * share * pull_most, -pull_most, pull_most)
	if GameSettings.damage == GameSettings.Damage.FULL and engine >= smoke_from:
		_smoking()
	if _shows():
		_use()
		_read()
		_waiting.append(jolt)
		set_process(true)


## Back as new, for a restarted race.
func repair() -> void:
	engine = 0.0
	pull = 0.0
	dents = 0
	_waiting.clear()
	_jobs.clear()
	for p in _parts:
		p.gen += 1                     # a mesh still being made for it is thrown away
		p.making = false
		if p.own != null:
			_put_mesh(p.mi, p.own.source)
			p.own = null
	if _smoke:
		_smoke.emitting = false


func _process(_delta: float) -> void:
	if not _waiting.is_empty() and _all_read():
		for jolt in _waiting:
			_plan(jolt)
		_waiting.clear()
	_put_in_made()
	if Engine.get_process_frames() != _frame:
		_frame = Engine.get_process_frames()
		_spent = 0
	var start := Time.get_ticks_usec()
	var i := 0
	while i < _jobs.size():
		if _spent + Time.get_ticks_usec() - start > BUDGET_USEC:
			break
		var job := _jobs[i]
		var p := _parts[job.part]
		if p.own == null:
			if not p.making:
				_make_own(job.part)
			i += 1
			continue
		_bend(job, p, start)
		if job.next >= (job.cells as Array).size():
			_jobs.remove_at(i)
		else:
			i += 1
	_spent += Time.get_ticks_usec() - start
	if _jobs.is_empty() and _waiting.is_empty() and _made.is_empty():
		set_process(false)


func _all_read() -> bool:
	_lock.lock()
	var all := _parts.all(func(p: Dictionary) -> bool: return _shapes.has(p.key))
	_lock.unlock()
	if all and _few.is_empty():
		for p in _parts:
			var shape: Dictionary = _shapes[p.key]
			if not shape.is_empty():
				_few.append_array(shape.few)
	return all


## Where the hit landed, how deep and wide, and which parts are near it.
func _plan(jolt: Vector3) -> void:
	var strength := jolt.length()
	var push := jolt / strength
	var over := strength - dent_from
	var depth := minf(over * dent_per, dent_most)
	var radius := minf(reach + over * reach_per, reach_most)
	var at := _surface(-push)
	if at == Vector3.INF:
		return
	var cells := _cells(at, radius)
	for i in _parts.size():
		var shape: Dictionary = _shapes.get(_parts[i].key, {})
		if shape.is_empty():
			continue
		var near: Array[Vector3i] = []
		for cell in cells:
			for grid: Dictionary in shape.grid:
				if grid.has(cell):
					near.append(cell)
					break
		if not near.is_empty():
			_jobs.append({"part": i, "at": at, "push": push, "depth": depth, "radius": radius, "cells": near, "next": 0, "sub": 0, "off": 0})
	dents += 1


## The point of the bodywork that was hit: furthest out toward `dir`, and near the line from the middle that way.
func _surface(dir: Vector3) -> Vector3:
	var c := _box.get_center()
	var best := -INF
	var at := Vector3.INF
	for v in _few:
		var d := v - c
		var out := d.dot(dir)
		var score := out - (d - dir * out).length() * 0.6
		if score > best:
			best = score
			at = v
	return at


func _cells(at: Vector3, radius: float) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	var a := Vector3i(((at - Vector3.ONE * radius) / CELL).floor())
	var b := Vector3i(((at + Vector3.ONE * radius) / CELL).floor())
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			for z in range(a.z, b.z + 1):
				out.append(Vector3i(x, y, z))
	return out


## Moves the points of the next cells of one dent, until the frame's time is used up, and sends them to the card.
func _bend(job: Dictionary, p: Dictionary, start: int) -> void:
	var shape: Dictionary = _shapes.get(p.key, {})
	var own: Dictionary = p.own
	if shape.is_empty():
		job.next = (job.cells as Array).size()
		return
	var to_car: Basis = (p.xf as Transform3D).basis
	var to_mesh := to_car.inverse()
	var scale := to_car.get_scale().x
	var middle := _box.get_center()
	var at: Vector3 = job.at
	var push: Vector3 = job.push
	var depth: float = job.depth
	var r2: float = job.radius * job.radius
	var count: int = shape.grid.size()
	# Taken out while they change: a packed array still held by the list would be copied whole on the first write
	var all_pos: Array = own.pos
	var all_nor: Array = own.nor
	var moved: Array[PackedInt32Array] = []
	var pos_of: Array[PackedVector3Array] = []
	var nor_of: Array[PackedVector3Array] = []
	for s in count:
		pos_of.append(all_pos[s])
		nor_of.append(all_nor[s])
		all_pos[s] = PackedVector3Array()
		all_nor[s] = PackedVector3Array()
		moved.append(PackedInt32Array())
	var cells: Array[Vector3i] = job.cells
	var done := 0
	# Where it got to: cell job.next, its surface job.sub, point job.off of that (a dense cell takes several frames)
	while job.next < cells.size():
		var cell := cells[job.next]
		var s: int = job.sub
		var list: PackedInt32Array = (shape.grid[s] as Dictionary).get(cell, PackedInt32Array())
		var from: int = job.off
		var to := mini(list.size(), from + BATCH - done)
		if to >= list.size():
			job.off = 0
			job.sub = s + 1
			if job.sub >= count:
				job.sub = 0
				job.next += 1
		else:
			job.off = to
		if to > from:
			var car_pos: PackedVector3Array = shape.car_pos[s]
			var orig: PackedVector3Array = shape.arrays[s][Mesh.ARRAY_VERTEX]
			var pos := pos_of[s]
			var nor := nor_of[s]
			var mv := moved[s]
			pos_of[s] = PackedVector3Array()
			nor_of[s] = PackedVector3Array()
			moved[s] = PackedInt32Array()
			for j in range(from, to):
				var i := list[j]
				var v := car_pos[i]
				var d := v - at
				var d2 := d.length_squared()
				if d2 >= r2 or (v - middle).dot(push) > 0.0:      # the far side of the car stays as it was
					continue
				var k := 1.0 - d2 / r2
				# Metal folds in creases, not in a smooth bowl: some places go in much further than others
				var crease := sin(v.x * 23.0 + v.y * 17.0) * cos(v.z * 19.0 - v.y * 11.0) + 0.3 * sin(v.x * 41.0 - v.z * 37.0 + v.y * 29.0)
				var crumple := clampf(0.6 + 0.4 * crease, 0.1, 1.4)
				var now := pos[i] + to_mesh * (push * (depth * k * k * crumple))
				var total := now - orig[i]
				if total.length() * scale > crush_most:
					now = orig[i] + total.normalized() * crush_most / scale
				pos[i] = now
				# Bend the light: the sides of the dent face its middle
				var n := (to_car * nor[i]).normalized()
				var slope := depth * crumple * 4.0 * k / r2 * push.dot(n)
				n = (n + ((d - n * n.dot(d)) * slope).limit_length(0.9)).normalized()      # never so far it faces away
				nor[i] = (to_mesh * n).normalized()
				mv.append(i)
			pos_of[s] = pos
			nor_of[s] = nor
			moved[s] = mv
			done += to - from
		if done >= BATCH or _spent + Time.get_ticks_usec() - start > BUDGET_USEC / 2:
			break
	for s in count:
		all_pos[s] = pos_of[s]
		all_nor[s] = nor_of[s]
		if not moved[s].is_empty():
			_upload(own, shape, s, moved[s])


## Sends moved points to the graphics card in runs: positions, then the bent light (normal and tangent, 16 bit each).
func _upload(own: Dictionary, shape: Dictionary, s: int, moved: PackedInt32Array) -> void:
	moved.sort()
	var rid: RID = (own.mesh as ArrayMesh).get_rid()
	var pos: PackedVector3Array = own.pos[s]
	var nor: PackedVector3Array = own.nor[s]
	var tan: Variant = shape.arrays[s][Mesh.ARRAY_TANGENT]
	var stride: int = own.nt_stride[s]
	var nt_at: int = own.nt_at[s]
	var a := 0
	while a < moved.size():
		var b := a
		while b + 1 < moved.size() and moved[b + 1] - moved[b] <= 8:      # small gaps are sent along unchanged
			b += 1
		var lo := moved[a]
		var hi := moved[b]
		RenderingServer.mesh_surface_update_vertex_region(rid, s, lo * 12, pos.slice(lo, hi + 1).to_byte_array())
		var bytes := PackedByteArray()
		bytes.resize((hi - lo + 1) * stride)
		for i in range(lo, hi + 1):
			_put_oct(bytes, (i - lo) * stride, nor[i])
			if stride == 8:
				var t: PackedFloat32Array = tan
				_put_tangent(bytes, (i - lo) * stride + 4, Vector3(t[i * 4], t[i * 4 + 1], t[i * 4 + 2]), t[i * 4 + 3])
		RenderingServer.mesh_surface_update_vertex_region(rid, s, nt_at + lo * stride, bytes)
		a = b + 1


## The mesh of one part, read back once per kind of car, with every point in the car's space and a grid of them.
static func _shape(key: String, mesh: Mesh, xf: Transform3D, inner: AABB) -> Dictionary:
	_lock.lock()
	var known: Variant = _shapes.get(key)
	var wanted := _users.has(key)
	_lock.unlock()
	if known != null or not wanted:
		return known if known != null else {}
	var shape := {"arrays": [], "lods": [], "materials": [], "car_pos": [], "grid": [], "few": PackedVector3Array()}
	var ok := true
	for s in mesh.get_surface_count():
		if mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			ok = false
			break
		var arrays := mesh.surface_get_arrays(s)
		# Only what a car part needs: extra channels read back in a form that can't be put in again
		for k in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
			arrays[k] = null
		var pos: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var tan: Variant = arrays[Mesh.ARRAY_TANGENT]
		if arrays[Mesh.ARRAY_NORMAL] == null or pos.is_empty() or (tan != null and (tan as PackedFloat32Array).size() != pos.size() * 4):
			ok = false
			break
		var car_pos := PackedVector3Array()
		car_pos.resize(pos.size())
		var grid := {}
		var every := maxi(1, pos.size() / FEW)
		var few: PackedVector3Array = shape.few
		for i in pos.size():
			var v := xf * pos[i]
			car_pos[i] = v
			if i % every == 0:
				few.append(v)
			if inner.has_point(v):
				continue
			# packed arrays are copies once taken out: add to the copy and put it back
			var cell := Vector3i((v / CELL).floor())
			var list: PackedInt32Array = grid.get(cell, PackedInt32Array())
			list.append(i)
			grid[cell] = list
		shape.few = few
		shape.arrays.append(arrays)
		shape.lods.append(_lods(mesh, s, pos.size()))
		shape.materials.append(mesh.surface_get_material(s))
		shape.car_pos.append(car_pos)
		shape.grid.append(grid)
	if not ok:
		shape = {}
	_lock.lock()
	if _users.has(key):            # nobody uses it any more: keep nothing
		_shapes[key] = shape
	_lock.unlock()
	return shape


## The simpler versions of a surface for far away, as the model had them.
static func _lods(mesh: Mesh, s: int, count: int) -> Dictionary:
	var out := {}
	var d: Dictionary = RenderingServer.mesh_get_surface(mesh.get_rid(), s)
	for lod: Dictionary in d.get("lods", []):
		var bytes: PackedByteArray = lod.index_data
		var idx := PackedInt32Array()
		if count > 65536:
			idx = bytes.to_int32_array()
		else:
			idx.resize(bytes.size() / 2)
			for i in idx.size():
				idx[i] = bytes.decode_u16(i * 2)
		out[lod.edge_length] = idx
	return out


## Makes this car's own copy of a part on another thread; _put_in_made() puts it on the car.
func _make_own(part: int) -> void:
	var p := _parts[part]
	p.making = true
	var gen: int = p.gen
	var shape: Dictionary = _shapes[p.key]
	var source: Mesh = p.mi.mesh
	var grow := crush_most
	_tasks.append(WorkerThreadPool.add_task(func() -> void:
		var own := _copy(shape, source, grow)
		_lock.lock()
		_made[part] = [gen, own]
		_lock.unlock(), false, "car damage"))


## A copy of a part's mesh, uncompressed so its points can be rewritten in place.
static func _copy(shape: Dictionary, source: Mesh, grow: float) -> Dictionary:
	var am := ArrayMesh.new()
	var own := {"source": source, "mesh": am, "pos": [], "nor": [], "nt_at": [], "nt_stride": []}
	for s in shape.arrays.size():
		var arrays: Array = shape.arrays[s]
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], shape.lods[s])
		am.surface_set_material(s, shape.materials[s])
		var n: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var f := am.surface_get_format(s)
		own.pos.append((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate())
		own.nor.append((arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate())
		own.nt_at.append(RenderingServer.mesh_surface_get_format_offset(f, n, Mesh.ARRAY_NORMAL))
		own.nt_stride.append(RenderingServer.mesh_surface_get_format_normal_tangent_stride(f, n))
	am.custom_aabb = source.get_aabb().grow(grow)
	return own


func _put_in_made() -> void:
	_lock.lock()
	var made := _made.duplicate()
	_made.clear()
	_lock.unlock()
	for part: int in made:
		var p := _parts[part]
		var entry: Array = made[part]
		if entry[0] != p.gen or not is_instance_valid(p.mi):
			continue
		p.own = entry[1]
		p.making = false
		_put_mesh(p.mi, p.own.mesh)


## Gives a part another mesh and keeps the materials put on it (paint, lamps).
func _put_mesh(mi: MeshInstance3D, mesh: Mesh) -> void:
	var keep := []
	for s in mi.get_surface_override_material_count():
		keep.append(mi.get_surface_override_material(s))
	mi.mesh = mesh
	for s in mini(keep.size(), mi.get_surface_override_material_count()):
		mi.set_surface_override_material(s, keep[s])


## A direction as the graphics card keeps it: folded onto an octahedron, two 16 bit numbers.
static func _oct(n: Vector3) -> Vector2:
	var o := Vector2(n.x, n.y) / maxf(absf(n.x) + absf(n.y) + absf(n.z), 0.000001)
	if n.z < 0.0:
		o = (Vector2.ONE - Vector2(absf(o.y), absf(o.x))) * Vector2(1.0 if o.x >= 0.0 else -1.0, 1.0 if o.y >= 0.0 else -1.0)
	return o


static func _put_oct(bytes: PackedByteArray, at: int, n: Vector3) -> void:
	var o := _oct(n)
	bytes.encode_u16(at, clampi(roundi((o.x * 0.5 + 0.5) * 65535.0), 0, 65535))
	bytes.encode_u16(at + 2, clampi(roundi((o.y * 0.5 + 0.5) * 65535.0), 0, 65535))


## A tangent is kept the same way, with which way its partner points folded into the second number.
static func _put_tangent(bytes: PackedByteArray, at: int, t: Vector3, side: float) -> void:
	var o := _oct(t)
	var y := (o.y * 0.5 + 0.5) * (1.0 if side >= 0.0 else -1.0)
	bytes.encode_u16(at, clampi(roundi((o.x * 0.5 + 0.5) * 65535.0), 0, 65535))
	bytes.encode_u16(at + 2, clampi(roundi((y * 0.5 + 0.5) * 65535.0), 0, 65535))


func _smoking() -> void:
	if _smoke == null:
		_smoke = Puff.emitter(24, 2.2, 0.45)
		_smoke.direction = Vector3.UP
		_smoke.spread = 25.0
		_smoke.initial_velocity_min = 0.6
		_smoke.initial_velocity_max = 1.6
		_smoke.scale_amount_min = 0.8
		_smoke.scale_amount_max = 2.2
		_smoke.local_coords = false
		add_child(_smoke)
		# Out of the engine bay
		var behind := _car.spec.resource_path.get_file().get_basename() in ENGINE_BEHIND
		var c := _box.get_center()
		_smoke.position = Vector3(c.x, lerpf(_box.position.y, _box.end.y, 0.5), _box.end.z - 0.6 if behind else _box.position.z + 0.6)
	var dark := clampf((engine - smoke_from) / (1.0 - smoke_from), 0.0, 1.0)
	_smoke.color = Color(0.55, 0.55, 0.55).lerp(Color(0.12, 0.12, 0.12), dark)
	_smoke.amount = int(lerpf(14.0, 40.0, dark))
	_smoke.emitting = true
