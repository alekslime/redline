@tool
extends EditorScenePostImport
## Runs when Godot imports a circuit model (silverstone.glb, suzuka.glb). The model has one mesh per material, each as long as the whole
## circuit, so the graphics card had to draw all of it all the time. This cuts every mesh into square tiles;
## whatever is out of view is then skipped. Not a single triangle is moved, so the picture stays the same.
## The collision shape is made from the uncut mesh and kept as the meta value "solid" (see circuit.gd).

const TILE := 150.0             ## metres
const SMALL := 400              ## triangles; a mesh below this is not worth cutting

const Track := preload("res://scripts/track/track_surfaces.gd")     # needs nothing else; circuit.gd may not load here


func _post_import(scene: Node) -> Object:
	var solid := 0
	for node in scene.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null or mi.mesh.get_surface_count() != 1:
			continue
		if _is_solid(mi):
			mi.set_meta(&"solid", mi.mesh.create_trimesh_shape())
			solid += 1
		_cut(mi, scene)
	if solid == 0:
		push_error("split_track: nothing in %s is solid; cars would fall through. Check track_surfaces.gd." % scene.name)
	return scene


func _is_solid(mi: MeshInstance3D) -> bool:
	var mat := mi.get_active_material(0)
	var mname := Track.surface(mat.resource_name) if mat else ""
	for n in Track.NOT_SOLID:
		if mname.begins_with(n):
			return false
	for s in Track.SOLID:
		if mname.begins_with(s):
			return true
	return false


## Replaces the mesh of `mi` by tiles, added as its children.
func _cut(mi: MeshInstance3D, scene: Node) -> void:
	var mesh := mi.mesh as ArrayMesh
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if index.size() / 3 < SMALL or mesh.get_aabb().get_longest_axis_size() < TILE:
		return
	var tiles := {}                  # place of the tile -> its corners
	for t in range(0, index.size(), 3):
		var middle := mi.transform * ((points[index[t]] + points[index[t + 1]] + points[index[t + 2]]) / 3.0)
		var key := Vector2i(floori(middle.x / TILE), floori(middle.z / TILE))
		if not tiles.has(key):
			tiles[key] = []
		(tiles[key] as Array).append_array([index[t], index[t + 1], index[t + 2]])
	for key: Vector2i in tiles:
		var tile := MeshInstance3D.new()
		tile.name = "tile_%d_%d" % [key.x, key.y]
		tile.mesh = _make(mesh, arrays, PackedInt32Array(tiles[key]))
		mi.add_child(tile)
		tile.owner = scene
	mi.mesh = null


## A mesh of only these corners of the original.
func _make(from: ArrayMesh, arrays: Array, corners: PackedInt32Array) -> ArrayMesh:
	var new_number := {}             # old vertex number -> new one
	var used := PackedInt32Array()
	var index := PackedInt32Array()
	for c in corners:
		if not new_number.has(c):
			new_number[c] = used.size()
			used.append(c)
		index.append(new_number[c])
	var count := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	for kind in Mesh.ARRAY_INDEX:
		if arrays[kind] == null or arrays[kind].is_empty():
			continue
		var source: Variant = arrays[kind]
		var per: int = source.size() / count      # tangents are four numbers per vertex
		var part: Variant = source.slice(0, 0)
		part.resize(used.size() * per)
		for i in used.size():
			for k in per:
				part[i * per + k] = source[used[i] * per + k]
		out[kind] = part
	out[Mesh.ARRAY_INDEX] = index
	var flags := from.surface_get_format(0) & ~((1 << Mesh.ARRAY_MAX) - 1)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out, [], {}, flags)
	mesh.surface_set_material(0, from.surface_get_material(0))
	mesh.shadow_mesh = _shadow(out, flags)
	return mesh


## Shadows only need the points, and neighbouring triangles can share them.
func _shadow(arrays: Array, flags: int) -> ArrayMesh:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var number := {}
	var unique := PackedVector3Array()
	var index := PackedInt32Array()
	for i: int in arrays[Mesh.ARRAY_INDEX]:
		var p := points[i]
		if not number.has(p):
			number[p] = unique.size()
			unique.append(p)
		index.append(number[p])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = unique
	out[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out, [], {}, flags)
	return mesh
