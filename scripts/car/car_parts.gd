class_name CarParts
extends RefCounted
## Takes a car's model apart: finds its parts by material name, cuts materials used at both ends in two, and gives
## every wheel its own pieces, hung under the physics wheels. Only used while a car is built (car_body.gd).

const BODY := 4                                ## "corner" of parts that are not on a wheel

static var _cut := {}          # name -> finished mesh, so ten cars of one kind share their wheels
# What the slow loops over every triangle found, per kind of car, so they run once and not for every car built:
static var _ends := {}         # spec + node path -> {"_Front": mesh, "_Rear": mesh}
static var _hung := {}         # spec -> {"tyres": the four tyre boxes, "pieces": node path -> a mesh or null per corner}
static var _joined := {}       # spec + " joined" -> the body's meshes for an opponent, one per material (see joined())
static var _lock := Mutex.new()            # prepare() fills these on another thread
static var _models: Array[PackedScene] = []    # the last ones prepared stay loaded, so a race does not load them again
static var _sounds: Array = []                  # [engine, its recordings] of the last ones, for the same reason
const KEEP_MODELS := 4                          ## more and their textures fill the memory of a laptop's graphics card
const KEEP_KINDS := 6                           ## kinds of car whose pieces are kept (they hold the textures too)
static var _kinds: Array[CarSpec] = []          # the kinds in the caches, the last used at the end
const WARM_MOST := 12                           ## the warm-up prepares at most this many cars
static var _warming := false
static var _task := -1                          # the warm-up on WorkerThreadPool
static var _stopping := false                   # the game is closing: the warm-up ends after the car it is on
static var _quiet_from := 0                     # msec: prepare() waits until then (see hold())
static var _asked: Array[int] = []              # prepare_now() tasks
static var _preparing := {}                     # car file -> its prepare_now() task, while it runs
static var _turns: Array = []                   # work for in_turn() (under _lock)
static var _turning := false                    # whether a thread is at it
static var _garage_until := 0                   # msec: work in the background waits until then (see in_garage())
static var _after_garage: Array = []            # [weak reference to who asked, work to start]


## Asks prepare() on its thread to wait `seconds`: reading a model's meshes back can hold up a frame, which is
## only noticed while somebody uses the menus. game.gd calls it on every key, button and click.
static func hold(seconds := 1.5) -> void:
	_quiet_from = Time.get_ticks_msec() + int(seconds * 1000.0)


static func _wait_for_quiet() -> void:
	while (Time.get_ticks_msec() < _quiet_from or Time.get_ticks_msec() < _garage_until) and not _stopping:
		OS.delay_msec(50)


## The car selection is open: reading meshes back on other threads holds up the frames of the main thread, so the
## warm-up waits, the dents and wheel smears start later (after_garage()) and only the car chosen is prepared.
## game.gd calls it every frame while the garage is open.
static func in_garage() -> void:
	_garage_until = Time.get_ticks_msec() + 500
	# Work for cars passed by goes at once: it holds their meshes, and so their textures
	_after_garage = _after_garage.filter(func(w: Array) -> bool: return (w[0] as WeakRef).get_ref() != null)


## Starts `work` now, or once the car selection is closed if it is open; not at all if `who` is gone by then
## (a car looked at in the garage and passed by).
static func after_garage(who: Object, work: Callable) -> void:
	if Time.get_ticks_msec() < _garage_until:
		_after_garage.append([weakref(who), work])
	else:
		work.call()


## Work that reads meshes, one piece after the other on one thread with high priority. Reading a mesh waits for the
## main thread's next frame, and Godot loads files in the few low-priority threads: with such work waiting in each of
## those, a load() on the main thread waited for them and they for it, and the game froze for good.
static func in_turn(work: Callable, soon := false) -> void:
	_lock.lock()
	if soon:
		_turns.push_front(work)
	else:
		_turns.append(work)
	var start := not _turning
	_turning = true
	_lock.unlock()
	if start:
		_asked.append(WorkerThreadPool.add_task(_take_turns, true, "read meshes"))


static func _take_turns() -> void:
	while true:
		_lock.lock()
		var work: Variant = null if _turns.is_empty() or _stopping else _turns.pop_front()
		if work == null:
			_turning = false
		_lock.unlock()
		if work == null:
			return
		(work as Callable).call()


## game.gd calls it every frame.
static func pump() -> void:
	if _after_garage.is_empty() or Time.get_ticks_msec() < _garage_until:
		return
	var todo := _after_garage.duplicate()
	_after_garage.clear()
	for w: Array in todo:
		if (w[0] as WeakRef).get_ref() != null:
			(w[1] as Callable).call()


static func _cached(cache: Dictionary, key: String) -> Variant:
	_lock.lock()
	var v: Variant = cache.get(key)
	_lock.unlock()
	return v


static func _keep(cache: Dictionary, key: String, v: Variant) -> void:
	_lock.lock()
	cache[key] = v
	_lock.unlock()


## Does the slow part of building a car of this kind (loading its model, the first copy of it, cutting its wheels
## and lamps apart) without a car, so it can run on another thread while the menu is open. Building one afterwards
## only puts the pieces together. A model stays loaded once it was prepared. `patient`: wait while somebody uses
## the menus (the warm-up); the car selection, which wants its car now, is not.
## `light`: for an opponent, whose body is joined into few meshes.
static func prepare(spec: CarSpec, patient := true, light := false) -> void:
	if patient:
		_wait_for_quiet()
	var scene := _load_on_thread(spec.model_path) as PackedScene
	if scene == null:                  # the game closing under it
		return
	_lock.lock()
	_models.erase(scene)
	_models.append(scene)
	if _models.size() > KEEP_MODELS:
		_models.pop_front()
	_lock.unlock()
	# The same chain of nodes as in a car: car, CarBody, model turned by model_yaw_degrees
	var root := Node3D.new()
	var body := Node3D.new()
	root.add_child(body)
	var m := scene.instantiate() as Node3D
	m.rotation_degrees.y = spec.model_yaw_degrees
	body.add_child(m)
	for node in m.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var mat := mi.get_active_material(0)
		if mat == null or not mat.resource_name in spec.split_ends:
			continue
		var key := "%s %s" % [spec.resource_path, m.get_path_to(mi)]
		if _cached(_ends, key) == null:
			if patient:
				_wait_for_quiet()
			_keep(_ends, key, _halves(root, mi, mat))
	if patient:
		_wait_for_quiet()
	_wheels_known(spec, root, m)
	if light:
		if patient:
			_wait_for_quiet()
		joined(spec)
	else:
		_load_sounds(spec.sound_set)
	root.free()


## The recordings of the engine: about 55 files, which held up the game for a tenth of a second at every car chosen.
static func _load_sounds(engine: String) -> void:
	_lock.lock()
	var known := _sounds.any(func(s: Array) -> bool: return s[0] == engine)
	_lock.unlock()
	if known or not EngineClips.ENGINES.has(engine):
		return
	var clips: Array = EngineClips.ENGINES[engine].loops + EngineClips.ENGINES[engine].shifts
	var paths := clips.map(func(c: Array) -> String: return "res://audio/%s.wav" % c[0])
	for path: String in paths:
		ResourceLoader.load_threaded_request(path)
	var loaded := paths.map(_load_on_thread)
	_lock.lock()
	_sounds.append([engine, loaded])
	if _sounds.size() > KEEP_MODELS:
		_sounds.pop_front()
	_lock.unlock()


## Keeps the pieces of the last KEEP_KINDS kinds of car and lets the others go: the cars built from them keep
## theirs, and another car of a kind let go is taken apart again.
static func _used(spec: CarSpec) -> void:
	_lock.lock()
	_kinds.erase(spec)
	_kinds.append(spec)
	while _kinds.size() > KEEP_KINDS:
		var old: CarSpec = _kinds.pop_front()
		_hung.erase(old.resource_path)
		for cache: Dictionary in [_ends, _cut, _joined]:
			for key: String in cache.keys():
				if key.begins_with(old.resource_path + " ") or key.begins_with(old.model_path + " "):
					cache.erase(key)
	_lock.unlock()


## A load() on a thread of WorkerThreadPool is never let go by Godot (4.8), nor is a load_threaded_get() that has to
## wait there: the model and all its textures stayed in the graphics card's memory for good, which filled it car by
## car. Waited for in a loop and only then taken, it goes when unused. The loading itself runs in the pool's
## low-priority threads, so the tasks that wait here are added with high priority (prepare_now, warm_up): waiting
## in those few threads, they left none to load in.
static func _load_on_thread(path: String) -> Resource:
	if ResourceLoader.load_threaded_request(path) != OK:
		return null
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		OS.delay_msec(5)
	return ResourceLoader.load_threaded_get(path)


## Whether a car of this kind was prepared and its model is loaded: building one is quick then.
static func prepared(spec: CarSpec) -> bool:
	return _cached(_hung, spec.resource_path) != null and ResourceLoader.has_cached(spec.model_path)


## Prepares this car on another thread at once, for the car selection: is_done(task) says when. Asked again while
## it is still being prepared (the car selection prepares the cars beside the one looked at), it is the same task.
static func prepare_now(spec: CarSpec, light := false) -> int:
	var called := spec.resource_path + (" light" if light else "")
	var running: int = _preparing.get(called, -1)
	if running >= 0 and not is_done(running):
		return running
	var task := WorkerThreadPool.add_task(func() -> void:
		if not _stopping:
			prepare(spec, false, light), true, "prepare a car")
	_asked.append(task)
	_preparing[called] = task
	return task


static func is_done(task: int) -> bool:
	return not task in _asked or WorkerThreadPool.is_task_completed(task)


## Prepares the cars of the next race (`first`: the player's car and its opponents; only the player's car when they
## are more than WARM_MOST), one after the other on another thread. Once per run of the game. Preparing every car
## kept all their textures in memory, which made the whole game slow on a laptop; the car selection prepares the car
## looked at itself (prepare_now()).
static func warm_up(first: Array[int] = []) -> void:
	if _warming:
		return
	_warming = true
	var yours := GameSettings.car
	var order: Array[int] = [yours]
	if first.size() <= WARM_MOST:
		for i in first:
			if not i in order:
				order.append(i)
	var specs: Array[CarSpec] = []
	for i in order:
		if GameSettings.installed(i):
			var spec: CarSpec = load(GameSettings.CARS[i])
			specs.append(spec)
			for paint: Array in spec.own_paints:         # versions with a model of their own
				if paint.size() > 2 and (paint[2] as String).ends_with(".tres"):
					specs.append(load(paint[2]))
	_task = WorkerThreadPool.add_task(func() -> void:
		for spec in specs:
			if _stopping:
				return
			prepare(spec, true, spec != specs[0] or GameSettings.opponents == 0), true, "prepare cars")


## Asks the warm-up to end after the car it is on. Don't wait for it by blocking: reading a mesh on that thread
## needs the main thread to keep running frames, so both would wait for ever. Let frames run until busy() is false
## (game.gd does, before it quits); Godot crashes or hangs when it shuts down under a running warm-up.
static func stop() -> void:
	_stopping = true


static func busy() -> bool:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	for t in _asked.duplicate():
		if WorkerThreadPool.is_task_completed(t):
			WorkerThreadPool.wait_for_task_completion(t)
			_asked.erase(t)
	return _task >= 0 or not _asked.is_empty()


## Whether a material name from the car's file means this material.
static func matches(part: String, text: String) -> bool:
	return text == part.trim_suffix("$") if part.ends_with("$") else part in text


static func any_in(parts: Array[String], text: String) -> bool:
	for p in parts:
		if matches(p, text):
			return true
	return false


## Where `node` is in the car: `car` is the car, or the stand-in root prepare() builds.
static func to_car(node: Node3D, car: Node) -> Transform3D:
	var xf := node.transform
	var p := node.get_parent() as Node3D
	while p != car:
		xf = p.transform * xf
		p = p.get_parent() as Node3D
	return xf


## Materials used at both ends of the car become two, named "..._Front" and "..._Rear".
## The halves are made once for each kind of car and shared: what one car changes on its lamps goes into
## override materials (car_body.gd), never into these.
static func split_at_both_ends(car: Car, model: Node3D) -> void:
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var mat := mi.get_active_material(0)
		if mat == null or not mat.resource_name in car.spec.split_ends:
			continue
		var key := "%s %s" % [car.spec.resource_path, model.get_path_to(mi)]
		var halves: Variant = _cached(_ends, key)
		if halves == null:
			halves = _halves(car, mi, mat)
			_keep(_ends, key, halves)
		for end: String in halves:
			var half := MeshInstance3D.new()
			half.mesh = halves[end]
			half.transform = mi.transform
			mi.add_sibling(half)
		mi.get_parent().remove_child(mi)
		mi.queue_free()


static func _halves(car: Node, mi: MeshInstance3D, mat: Material) -> Dictionary:
	var xf := to_car(mi, car)
	var arrays := mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var halves := {"_Front": PackedInt32Array(), "_Rear": PackedInt32Array()}
	for i in range(0, indices.size(), 3):
		var end := "_Front" if (xf * verts[indices[i]]).z < 0.0 else "_Rear"
		for k in 3:
			halves[end].append(indices[i + k])
	var out := {}
	for end: String in halves:
		if halves[end].is_empty():
			continue
		var named := mat.duplicate()
		named.resource_name = mat.resource_name + end
		out[end] = _sub_mesh(arrays, halves[end], named)
	return out


## A new mesh from some of the triangles of another. With a name it is made once, with simpler versions for further away.
static func _sub_mesh(arrays: Array, indices: PackedInt32Array, mat: Material, called := "") -> ArrayMesh:
	var made: Variant = _cached(_cut, called) if called != "" else null
	if made != null:
		return made
	arrays[Mesh.ARRAY_INDEX] = indices
	for k in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
		arrays[k] = null    # unused extra channels (the Maserati's rim, the Demon), which the new mesh would refuse
	var tmp := ArrayMesh.new()
	tmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var st := SurfaceTool.new()
	st.create_from(tmp, 0)
	st.deindex()     # deindex + index drops the vertices of the other triangles
	st.index()
	if called == "":
		var mesh := st.commit()
		mesh.surface_set_material(0, mat)
		return mesh
	var detailed := ImporterMesh.new()
	detailed.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays(), [], {}, mat, mat.resource_name)
	detailed.generate_lods(60.0, 0.0, [])
	var mesh := detailed.get_mesh()
	_keep(_cut, called, mesh)
	return mesh


## The box around each of the four tyres, in car space.
static func _tyre_boxes(spec: CarSpec, car: Node, model: Node3D) -> Array[AABB]:
	var boxes: Array = [null, null, null, null]
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var mat := mi.get_active_material(0)
		if mat == null or not matches(spec.tyre_material, mat.resource_name):
			continue
		var xf := to_car(mi, car)
		for v: Vector3 in mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var c := xf * v
			var i := (1 if c.x > 0.0 else 0) + (2 if c.z > 0.0 else 0)
			boxes[i] = AABB(c, Vector3.ZERO) if boxes[i] == null else boxes[i].expand(c)
	var out: Array[AABB] = []
	out.assign(boxes)
	return out


## The model has all four wheels merged into one mesh each (tyre, rim, disc).
## Split them by corner and move each piece under its physics wheel, so it rolls,
## steers and follows the suspension.
static func hang_wheels(car: Car, model: Node3D) -> void:
	var known := _wheels_known(car.spec, car, model)
	var parts: Array = []        # [source node, corner, mesh, transform]
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var path := str(model.get_path_to(mi))
		if not known.pieces.has(path):
			# Not seen by prepare(): a lamp half split_at_both_ends made whose name also reads as a wheel material
			var mat := mi.get_active_material(0)
			if mat == null or not any_in(car.spec.wheel_materials, mat.resource_name):
				continue
			var tyre_boxes: Array[AABB] = []
			tyre_boxes.assign(known.tyres)
			var made := _wheel_pieces(car.spec, mi, mat, to_car(mi, car), tyre_boxes)
			_lock.lock()
			known.pieces[path] = made
			_lock.unlock()
		var pieces: Array = known.pieces[path]
		for corner in pieces.size():
			if pieces[corner] == null:
				continue
			if corner == BODY:
				var rest := MeshInstance3D.new()
				rest.mesh = pieces[corner]
				rest.transform = mi.transform
				rest.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.add_sibling(rest)
			else:
				parts.append([mi, corner, pieces[corner], to_car(mi, car)])
	var tyres: Array[AABB] = []
	tyres.assign(known.tyres)
	_hang(car, model, parts, tyres)


## Which triangles of the wheel materials go to which corner, worked out once for each kind of car.
static func _wheels_known(spec: CarSpec, car: Node, model: Node3D) -> Dictionary:
	var known: Variant = _cached(_hung, spec.resource_path)
	_used(spec)
	if known != null:
		return known
	var tyres := _tyre_boxes(spec, car, model)
	var pieces := {}
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var mat := mi.get_active_material(0)
		if mat != null and any_in(spec.wheel_materials, mat.resource_name):
			pieces[str(model.get_path_to(mi))] = _wheel_pieces(spec, mi, mat, to_car(mi, car), tyres)
	known = {"tyres": tyres, "pieces": pieces}
	_keep(_hung, spec.resource_path, known)
	return known


## One mesh for each corner and one for the body (null where nothing of it is), or [] when none of it is a wheel.
static func _wheel_pieces(spec: CarSpec, mi: MeshInstance3D, mat: Material, xf: Transform3D, tyres: Array[AABB]) -> Array:
	var arrays := mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var split: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
	for i in range(0, indices.size(), 3):
		var c := xf * ((verts[indices[i]] + verts[indices[i + 1]] + verts[indices[i + 2]]) / 3.0)
		var corner := (1 if c.x > 0.0 else 0) + (2 if c.z > 0.0 else 0)
		# A badge or trim that only shares the rims' material stays on the body
		var off := c - tyres[corner].get_center()
		if Vector2(off.y, off.z).length() > tyres[corner].size.y * 0.55:
			corner = BODY
		for k in 3:
			split[corner].append(indices[i + k])
	if split[BODY].size() == indices.size():
		return []         # nothing of it belongs to a wheel
	var pieces: Array = [null, null, null, null, null]
	for corner in 5:
		if not split[corner].is_empty():
			pieces[corner] = _sub_mesh(arrays, split[corner], mat, "%s %s %d" % [spec.model_path, mi.name, corner])
	return pieces


static func _hang(car: Car, model: Node3D, parts: Array, tyres: Array[AABB]) -> void:
	var all := car.wheels()
	var mid := Vector3.ZERO
	for box in tyres:
		mid += box.get_center() * 0.25
	var shift := Vector3(-mid.x, car.spec.body_lift, -mid.z)    # centre the body over the physics wheels
	model.position += shift
	for part in parts:
		var piece := MeshInstance3D.new()
		piece.mesh = part[2]
		var xf: Transform3D = part[3]
		var hub := tyres[part[1]].get_center()
		var wheel: VehicleWheel3D = all[part[1]]
		# centre each wheel on its axle so it rolls true; only the model's width is kept
		xf.origin += Vector3(shift.x - wheel.position.x, -hub.y, -hub.z)
		piece.transform = xf
		# of each wheel, the tyre alone gives the right shadow
		if not matches(car.spec.tyre_material, (part[2] as Mesh).surface_get_material(0).resource_name):
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		all[part[1]].add_child(piece)
	for part in parts:
		(part[0] as MeshInstance3D).visible = false


## The body of an opponent's car (all but the wheels and the lamps that swing up) with everything of one material in
## one mesh, in the model's own space. The models come in up to 500 pieces, and moving and drawing every piece of
## every opponent took more of the processor's time than all the rest of the game. Made once per kind of car.
static func joined(spec: CarSpec) -> Array[Mesh]:
	var out: Array[Mesh] = []
	var key := spec.resource_path + " joined"
	var known: Variant = _cached(_joined, key)
	if known != null:
		out.assign(known)
		return out
	var root := Node3D.new()
	var body := Node3D.new()
	root.add_child(body)
	var m := (load(spec.model_path) as PackedScene).instantiate() as Node3D
	m.rotation_degrees.y = spec.model_yaw_degrees
	body.add_child(m)
	var popup := m.find_child("Popup_Lamps", true, false)
	var wheels := _wheels_known(spec, root, m)
	var tyres: Array[AABB] = []
	tyres.assign(wheels.tyres)
	var groups := {}                  # material and kind of data -> {mat, arrays}
	for node in m.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if popup and (mi == popup or popup.is_ancestor_of(mi)):
			continue
		var in_car := to_car(mi, root)
		var xf := m.transform.affine_inverse() * in_car
		var path := str(m.get_path_to(mi))
		var mat := mi.get_active_material(0)
		var pieces: Array = [mi.mesh]
		if mat and mat.resource_name in spec.split_ends:
			var ends := "%s %s" % [spec.resource_path, path]
			var halves: Variant = _cached(_ends, ends)
			if halves == null:
				halves = _halves(root, mi, mat)
				_keep(_ends, ends, halves)
			pieces = []
			for half: ArrayMesh in (halves as Dictionary).values():
				var hmat := half.surface_get_material(0)
				var cut: Array = []
				if any_in(spec.wheel_materials, hmat.resource_name):
					var probe := MeshInstance3D.new()
					probe.name = mi.name + hmat.resource_name
					probe.mesh = half
					cut = _wheel_pieces(spec, probe, hmat, in_car, tyres)
					probe.free()
				pieces.append(half if cut.is_empty() else cut[BODY])
		elif wheels.pieces.has(path) and not (wheels.pieces[path] as Array).is_empty():
			pieces = [wheels.pieces[path][BODY]]
		for mesh: Mesh in pieces:
			if mesh:
				_collect(groups, mesh, xf, mat if mesh == mi.mesh else null)
	root.free()
	out = _meshes(groups)
	_keep(_joined, key, out)
	return out


static func _meshes(groups: Dictionary) -> Array[Mesh]:
	var out: Array[Mesh] = []
	for g: Dictionary in groups.values():
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, g.arrays, [], {}, g.mat, g.mat.resource_name if g.mat else "")
		im.generate_lods(60.0, 0.0, [])
		out.append(im.get_mesh())
	return out


## Adds the triangles of `mesh` to the group with its material. `worn`: the material on the model, if not the mesh's own.
static func _collect(groups: Dictionary, mesh: Mesh, xf: Transform3D, worn: Material) -> void:
	const KEPT := [Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]
	for s in mesh.get_surface_count():
		if mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var from := mesh.surface_get_arrays(s)
		var mat := worn if worn and s == 0 else mesh.surface_get_material(s)
		var key := str(mat.get_instance_id() if mat else 0)
		for k: int in KEPT:
			key += "1" if from[k] != null else "0"
		if not groups.has(key):
			var empty := []
			empty.resize(Mesh.ARRAY_MAX)
			groups[key] = {"mat": mat, "arrays": empty}
		var to: Array = groups[key].arrays
		var pos: PackedVector3Array = xf * (from[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var first := 0 if to[Mesh.ARRAY_VERTEX] == null else (to[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var index: PackedInt32Array = from[Mesh.ARRAY_INDEX] if from[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(pos.size()))
		var mirrored := xf.basis.determinant() < 0.0        # a mirrored piece would be inside out
		if mirrored:
			for i in range(0, index.size(), 3):
				var swap := index[i]
				index[i] = index[i + 1]
				index[i + 1] = swap
		for i in index.size():
			index[i] += first
		if from[Mesh.ARRAY_NORMAL] != null:
			var turn := xf.basis.inverse().transposed()
			var nor: PackedVector3Array = from[Mesh.ARRAY_NORMAL]
			for i in nor.size():
				nor[i] = (turn * nor[i]).normalized()
			from[Mesh.ARRAY_NORMAL] = nor
		if from[Mesh.ARRAY_TANGENT] != null:
			var tan: PackedFloat32Array = from[Mesh.ARRAY_TANGENT]
			for i in range(0, tan.size(), 4):
				var t := (xf.basis * Vector3(tan[i], tan[i + 1], tan[i + 2])).normalized()
				tan[i] = t.x
				tan[i + 1] = t.y
				tan[i + 2] = t.z
				if mirrored:
					tan[i + 3] = -tan[i + 3]
			from[Mesh.ARRAY_TANGENT] = tan
		from[Mesh.ARRAY_VERTEX] = pos
		from[Mesh.ARRAY_INDEX] = index
		for k: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_INDEX] + KEPT:
			if from[k] == null:
				continue
			if to[k] == null:
				to[k] = from[k]
			else:
				var all: Variant = to[k]
				to[k] = null              # or adding to it would copy it
				all.append_array(from[k])
				to[k] = all


## Puts the joined meshes in the place of the model's pieces. The wheels hang under the car already.
static func join(car: Car, model: Node3D, popup: Node3D) -> void:
	var spec := car.spec
	for node in model.find_children("*", "MeshInstance3D", true, false):
		if popup == null or not (node == popup or popup.is_ancestor_of(node)):
			if node.get_child_count() == 0:
				node.get_parent().remove_child(node)
				node.free()
			else:
				(node as MeshInstance3D).mesh = null
	_prune(model, popup)
	for mesh in joined(spec):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		model.add_child(mi)
	var all := car.wheels()
	for i in 4:
		_join_wheel(spec, i, all[i])


## The same for a wheel, where the model has it in many pieces (the Enzo's and the Demon's in over a hundred).
static func _join_wheel(spec: CarSpec, i: int, wheel: VehicleWheel3D) -> void:
	var pieces := wheel.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D)
	if pieces.size() <= 8:
		return
	var key := "%s joined wheel %d" % [spec.resource_path, i]
	var meshes: Variant = _cached(_joined, key)
	if meshes == null:
		var groups := {}
		for p: MeshInstance3D in pieces:
			_collect(groups, p.mesh, p.transform, null)
		meshes = _meshes(groups)
		_keep(_joined, key, meshes)
	for p: MeshInstance3D in pieces:
		wheel.remove_child(p)
		p.free()
	for mesh: Mesh in meshes:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		var mat := mesh.surface_get_material(0)
		if mat == null or not matches(spec.tyre_material, mat.resource_name):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wheel.add_child(mi)


static func _prune(node: Node, keep: Node3D) -> void:
	for c in node.get_children():
		if c == keep:
			continue
		_prune(c, keep)
		if c.get_child_count() == 0:
			node.remove_child(c)
			c.free()
