## Reports where the racing line leaves the asphalt. Run: <godot> --headless --path . -s tools/check_line.gd
extends SceneTree
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	change_scene_to_file("res://node_3d.tscn")
	while current_scene == null or current_scene.get("menu") == null: await process_frame
	for i in 10: await physics_frame
	var c = current_scene.circuit; var line = c.line_points(); var sp = current_scene.get_world_3d().direct_space_state
	var runs := []; var from := -1; var bad := 0; var tight := 0; var widths := []
	for i in line.size():
		var s: Vector3 = c._tangent(i).cross(Vector3.UP); var room := [0.0, 0.0]; var off := false
		for k in 2:
			for d in range(0, 60):
				var p: Vector3 = line[i] + s * d * .5 * (k * 2 - 1); p.y = line[i].y + 3
				var h = sp.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 8))
				var n: String = h.collider.get_parent().get_active_material(0).resource_name.to_lower() if not h.is_empty() and h.collider.get_parent() is MeshInstance3D else ""
				var m = h.collider.get_parent().mesh.surface_get_material(0) if not h.is_empty() and h.collider.get_parent() is MeshInstance3D else null
				if m: n = m.resource_name.to_lower()
				if not n.begins_with("asph"): break
				room[k] = d * .5
				if d == 0: off = false
			if room[k] == 0.0: off = true
		widths.append(room[0] + room[1])
		if off: bad += 1
		if minf(room[0], room[1]) < 1.2: tight += 1
		if off and from < 0: from = i
		elif not off and from >= 0: runs.append([from, i - from]); from = -1
	widths.sort()
	print("M points ", line.size(), " off asphalt ", bad, " closer than 1.2 m to an edge ", tight, " runs ", runs)
	print("M road width 5/50/95% ", widths[widths.size() / 20], " ", widths[widths.size() / 2], " ", widths[widths.size() * 19 / 20])
	quit()
