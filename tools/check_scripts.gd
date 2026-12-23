extends SceneTree
## Loads every script in scripts/ and tools/ and prints the ones that do not compile. Exits with 1 if any.
##   godot --headless --path . -s tools/check_scripts.gd


func _initialize() -> void:
	var bad := 0
	var count := 0
	var folders := ["res://scripts", "res://tools"]
	while not folders.is_empty():
		var d: String = folders.pop_back()
		for sub in DirAccess.get_directories_at(d):
			folders.append(d.path_join(sub))
		for f in DirAccess.get_files_at(d):
			if not f.ends_with(".gd"):
				continue
			count += 1
			var s := load(d.path_join(f)) as GDScript
			if s == null or not s.can_instantiate():
				print("  does not compile: ", d.path_join(f))
				bad += 1
	print("SCRIPTS OK, %d" % count if bad == 0 else "SCRIPTS BROKEN: %d of %d" % [bad, count])
	quit(0 if bad == 0 else 1)
