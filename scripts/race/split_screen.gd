class_name SplitScreen
extends CanvasLayer
## Two players on one screen: the top (or left) half films player one, the bottom (or right) half player two, as
## GameSettings.split_layout says. Each half is a
## SubViewport of the same world with that player's camera and HUD moved into it. While it is open the main
## view draws no 3D (the halves cover it), so the graphics card draws two half-height pictures instead of one.
## game.gd opens it when a split-screen race starts and closes it on the main menu.

@export_group("Layout")
@export_range(0.5, 1.0) var hud_scale := 0.78     ## HUD size in a half, against the full screen; a little smaller, as half the height is left
@export_range(0.4, 1.0) var hud_scale_side := 0.6 ## the same side by side, where half the width is left
@export var gap := 2.0                            ## pixels of black between the halves
@export var gap_color := Color(0.0, 0.0, 0.0)

## What the halves take over from the main view, so the video settings look the same in both.
const COPIED := ["msaa_3d", "screen_space_aa", "use_taa", "use_debanding", "scaling_3d_mode", "scaling_3d_scale",
		"fsr_sharpness", "mesh_lod_threshold", "anisotropic_filtering_level", "use_occlusion_culling"]

var views: Array[SubViewport] = []
var _pictures: Array[TextureRect] = []
var _line: ColorRect
var _moved: Array[Node] = []            # what was moved into the halves
var _homes: Array[Node] = []            # and where it came from


func _ready() -> void:
	layer = -1                          # below the HUD of the main view and the menus
	visible = false
	_line = ColorRect.new()
	_line.color = gap_color
	_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_line)
	for i in 2:
		var v := SubViewport.new()
		v.world_3d = get_viewport().world_3d
		v.audio_listener_enable_3d = true     # sounds near either car are heard
		v.render_target_update_mode = SubViewport.UPDATE_DISABLED
		v.size_2d_override_stretch = true
		add_child(v)
		views.append(v)
		var pic := TextureRect.new()
		pic.texture = v.get_texture()
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_SCALE
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(pic)
		_pictures.append(pic)
	get_tree().root.size_changed.connect(_fit)


func is_open() -> bool:
	return visible


## Moves each player's camera and HUD into their half. `parts[i]` are the nodes of player i.
func open(parts: Array) -> void:
	if visible:
		close()
	for i in 2:
		for n: Node in parts[i]:
			_homes.append(n.get_parent())
			_moved.append(n)
			n.reparent(views[i], false)
			if n is Camera3D:
				(n as Camera3D).make_current()
		views[i].render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sync()
	_fit()
	visible = true
	var root := get_tree().root
	root.disable_3d = true
	root.audio_listener_enable_3d = false     # the menu camera stands somewhere else


## Puts everything back where it was; the main view draws the world again.
func close() -> void:
	if not visible:
		return
	for i in _moved.size():
		_moved[i].reparent(_homes[i], false)
	_moved.clear()
	_homes.clear()
	for v in views:
		v.render_target_update_mode = SubViewport.UPDATE_DISABLED
		v.size_2d_override = Vector2i.ZERO
	for n in _moved:
		if n is Camera3D and "fov_scale" in n:
			n.set("fov_scale", 1.0)
	visible = false
	var root := get_tree().root
	root.disable_3d = false
	root.audio_listener_enable_3d = true


## Takes over the video settings of the main view. Call after one changes.
func sync() -> void:
	var root := get_tree().root
	for v in views:
		for p in COPIED:
			v.set(p, root.get(p))


## After the layout changed in the settings.
func refit() -> void:
	if visible:
		_fit()


func _fit() -> void:
	var root := get_tree().root
	var px := Vector2(root.size)                       # real pixels
	var units := root.get_visible_rect().size          # what the HUD and menus are laid out in
	var side := GameSettings.split_layout == 1
	var half_px := Vector2i(int((px.x - gap) * 0.5), int(px.y)) if side else Vector2i(int(px.x), int((px.y - gap) * 0.5))
	var half_units := Vector2((units.x - gap * units.x / px.x) * 0.5, units.y) if side \
			else Vector2(units.x, (units.y - gap * units.y / px.y) * 0.5)
	for i in 2:
		views[i].size = half_px
		views[i].size_2d_override = Vector2i((half_units / (hud_scale_side if side else hud_scale)).round())
		_pictures[i].position = Vector2(i * (units.x - half_units.x), 0.0) if side else Vector2(0.0, i * (units.y - half_units.y))
		_pictures[i].size = half_units
	if side:
		_line.position = Vector2(half_units.x, 0.0)
		_line.size = Vector2(units.x - 2.0 * half_units.x, units.y)
	else:
		_line.position = Vector2(0.0, half_units.y)
		_line.size = Vector2(units.x, units.y - 2.0 * half_units.y)
	# A wide, flat half with the full screen's view upwards shows a small car in a lot of sky and road on the sides;
	# a tall, narrow one the other way round. Meet in the middle: as much picture as the full screen, other shape.
	var scale := sqrt((units.x / units.y) / (half_units.x / half_units.y))
	for n in _moved:
		if n is Camera3D and "fov_scale" in n:
			n.set("fov_scale", scale)
