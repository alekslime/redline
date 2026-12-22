class_name CarParts
extends RefCounted
## Takes a car's model apart: finds its parts by material name, cuts materials used at both ends in two, and gives
## every wheel its own pieces, hung under the physics wheels. Only used while a car is built (car_body.gd).

const BODY := 4                                ## "corner" of parts that are not on a wheel

static var _cut := {}          # name -> finished mesh, so ten cars of one kind share their wheels


## Whether a material name from the car's file means this material.
static func matches(part: String, text: String) -> bool:
	return text == part.trim_suffix("$") if part.ends_with("$") else part in text


static func any_in(parts: Array[String], text: String) -> bool:
	for p in parts:
		if matches(p, text):
			return true
	return false


static func to_car(node: Node3D, car: Car) -> Transform3D:
	var xf := node.transform
	var p := node.get_parent() as Node3D
	while p != car:
		xf = p.transform * xf
		p = p.get_parent() as Node3D
	return xf


## Materials used at both ends of the car become two, named "..._Front" and "..._Rear".
static func split_at_both_ends(car: Car, model: Node3D) -> void:
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var mat := mi.get_active_material(0)
		if mat == null or not mat.resource_name in car.spec.split_ends:
			continue
		var xf := to_car(mi, car)
		var arrays := mi.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var halves := {"_Front": PackedInt32Array(), "_Rear": PackedInt32Array()}
		for i in range(0, indices.size(), 3):
			var end := "_Front" if (xf * verts[indices[i]]).z < 0.0 else "_Rear"
			for k in 3:
				halves[end].append(indices[i + k])
		for end in halves:
			if halves[end].is_empty():
				continue
			var half := MeshInstance3D.new()
			var named := mat.duplicate()
			named.resource_name = mat.resource_name + end
			half.mesh = _sub_mesh(arrays, halves[end], named)
			half.transform = mi.transform
			mi.add_sibling(half)
		mi.get_parent().remove_child(mi)
		mi.queue_free()


## A new mesh from some of the triangles of another. With a name it is made once, with simpler versions for further away.
static func _sub_mesh(arrays: Array, indices: PackedInt32Array, mat: Material, called := "") -> ArrayMesh:
	if _cut.has(called):
		return _cut[called]
	arrays[Mesh.ARRAY_INDEX] = indices
	arrays[Mesh.ARRAY_CUSTOM0] = null    # unused extra UVs on the Maserati's rim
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
	_cut[called] = detailed.get_mesh()
	return _cut[called]


## The box around each of the four tyres, in car space.
static func _tyre_boxes(car: Car, model: Node3D) -> Array[AABB]:
	var boxes: Array = [null, null, null, null]
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var mat := mi.get_active_material(0)
		if mat == null or not matches(car.spec.tyre_material, mat.resource_name):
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
	var parts: Array = []        # [source node, corner, mesh, transform]
	var tyres := _tyre_boxes(car, model)
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var mat := mi.get_active_material(0)
		if mat == null:
			continue
		var n := mat.resource_name
		if not any_in(car.spec.wheel_materials, n):
			continue
		var xf := to_car(mi, car)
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
			continue          # nothing of it belongs to a wheel
		for corner in 5:
			if split[corner].is_empty():
				continue
			var mesh := _sub_mesh(arrays, split[corner], mat, "%s %s %d" % [car.spec.model_path, mi.name, corner])
			if corner == BODY:
				var rest := MeshInstance3D.new()
				rest.mesh = mesh
				rest.transform = mi.transform
				rest.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.add_sibling(rest)
			else:
				parts.append([mi, corner, mesh, xf])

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
