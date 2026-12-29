extends SceneTree
## Lists every kind of material the cars use in cars/material_kinds.json, for scripts/effects/shader_warmup.gd.
## Run it after adding a car or changing how one looks:
##   godot --headless --path . -s res://tools/list_materials.gd
## Two materials are of one kind when they differ only in colours, numbers and pictures: then they share a shader.

const OUT := "res://cars/material_kinds.json"
const NOT_IN_SHADER := ["render_priority", "resource_local_to_scene"]

var _kinds := {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	GameSettings.setup_inputs()
	for path in GameSettings.CARS:
		if not ResourceLoader.exists(path):
			continue
		var spec := load(path) as CarSpec
		var known := _kinds.size()
		var designs := {"": true}
		for n in GameSettings.colours(spec).size():
			designs[GameSettings.design(spec, n)] = true
		for d: String in designs:
			for light in [false, true]:
				var car := Car.new()
				car.light = light
				car.spec = spec
				car.design = d
				root.add_child(car)
				car.set_headlights(true)
				_look_at(car)
				car.free()
		print("%-44s %d new" % [spec.label, _kinds.size() - known])
		await process_frame
	var lines := _kinds.keys()
	FileAccess.open(OUT, FileAccess.WRITE).store_string("[\n" + ",\n".join(lines) + "\n]\n")
	print(lines.size(), " kinds of material in ", OUT)
	quit()


func _look_at(car: Node) -> void:
	for node in car.find_children("*", "GeometryInstance3D", true, false):
		var g := node as GeometryInstance3D
		_add(g.material_override)
		_add(g.material_overlay)
		var mi := g as MeshInstance3D
		if mi and mi.mesh:
			for s in mi.mesh.get_surface_count():
				_add(mi.get_active_material(s))
				_add(mi.mesh.surface_get_material(s))
		elif g is CPUParticles3D and (g as CPUParticles3D).mesh:
			_add((g as CPUParticles3D).mesh.surface_get_material(0))


func _add(m: Material) -> void:
	if m == null:
		return
	var kind := {}
	if m is ShaderMaterial:
		var s := (m as ShaderMaterial).shader
		if s and not s.resource_path.contains("::"):
			kind.shader = s.resource_path
	elif m is StandardMaterial3D:
		var plain := StandardMaterial3D.new()
		for p in m.get_property_list():
			if p.usage & PROPERTY_USAGE_STORAGE and p.type in [TYPE_BOOL, TYPE_INT] and not p.name in NOT_IN_SHADER and not p.name.begins_with("metadata") \
					and m.get(p.name) != plain.get(p.name):
				kind[p.name] = m.get(p.name)
	if not kind.is_empty() or m is StandardMaterial3D:
		_kinds[JSON.stringify(kind)] = true
	_add(m.next_pass)
