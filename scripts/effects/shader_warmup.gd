class_name ShaderWarmup
extends RefCounted
## Compiles the shaders of all cars at the start, behind the loading screen. Godot compiles one when it first meets a
## material of a new kind and stops the game for it, about half a second each; every car seen for the first time in
## the car selection had a few. They are kept on disk (user://shader_cache), so only the first start on a computer
## takes this time, and the first after a new version of Godot. The kinds are listed by tools/list_materials.gd.

const LIST := "res://cars/material_kinds.json"
const SLOW := 150                          ## milliseconds: a frame that took longer compiled, and did not read from disk
const AT_ONCE := 12                        ## as many in a frame while they come from disk

static var _kept: Array[Material] = []     # while one of a kind exists, its shader stays loaded


## `say` is called with the words for the loading screen, once there is something to wait for.
static func run(tree: SceneTree, say: Callable) -> void:
	if not _kept.is_empty() or DisplayServer.get_name() == "headless" or not ResourceLoader.exists(LIST):
		return
	var kinds: Array = (load(LIST) as JSON).data
	var slow := false
	var i := 0
	while i < kinds.size():
		# The first alone tells whether they are on disk
		for k in 1 if slow or i == 0 else AT_ONCE:
			if i < kinds.size():
				var m := _make(kinds[i])
				if m:
					m.get_rid()
					_kept.append(m)
				i += 1
		var before := Time.get_ticks_msec()
		await tree.process_frame           # Godot compiles the new ones at the end of the frame
		await tree.process_frame
		slow = slow or Time.get_ticks_msec() - before > SLOW
		if slow:
			say.call("PREPARING THE GRAPHICS   %d / %d   ·   ONLY THE FIRST TIME" % [i, kinds.size()])
	say.call("")


static func _make(kind: Dictionary) -> Material:
	if kind.has("shader"):
		if not ResourceLoader.exists(kind.shader):
			return null
		var s := ShaderMaterial.new()
		s.shader = load(kind.shader)
		return s
	var m := StandardMaterial3D.new()
	for p: String in kind:
		m.set(p, kind[p])
	return m
