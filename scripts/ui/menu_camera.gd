class_name MenuCamera
extends Camera3D
## The camera behind the menus. On the track it shows the parked car in still shots from extreme angles (from the
## ground, close to a headlight, straight from above, along the flank, under the wing, from far ahead through a long
## lens), each drifting very slowly for a while before it cuts to another, in no order. In the studio of the car
## selection it looks through a long lens: the whole car on the right of the screen, turning slowly, and once nobody
## touches anything (`idle`) close-ups of its details. Set `target` and call show_shot().

@export var target: Car
@export var shot_seconds := 8.0        ## how long one shot on the track lasts
@export var detail_seconds := 6.5      ## one close-up in the studio
@export var studio_turn := 4.0         ## degrees per second around the car in the studio

## Kept for callers that ask for a view by name; every track view uses the same shots.
const SHOTS := ["main", "garage", "results", "weather", "conditions"]
const TRACK_SHOTS := ["worm", "headlight", "overhead", "flank", "wing", "far", "rear_low"]
const DETAILS := ["wheel", "grille", "light", "wing_close", "rear_low", "bonnet", "profile", "rear_wheel"]

var idle := false:                     ## the car selection has been left alone: close-ups instead of the whole car
	set(value):
		if value != idle:
			idle = value
			_next(true)

var _view := ""
var _shot := {}                        # from, to (camera, car space), look_from, look_to, fov, roll, up
var _age := 0.0
var _last := ""
var _turn := 0.0
var _lens: CameraAttributesPractical
var _lo := Vector3.ZERO                # the car's box, in its own space
var _hi := Vector3.ZERO
var _ground := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS     # the game is paused while the menu is open
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	near = 0.03
	_lens = CameraAttributesPractical.new()
	attributes = _lens


func show_shot(view: String, jump := false) -> void:
	var studio_now := view == "garage"
	var changed := (_view == "garage") != studio_now or _shot.is_empty()
	_view = view
	if studio_now and not changed:
		idle = false
	make_current()
	if changed or jump:
		_next(true)


## The car changed: the same kind of shot, measured again.
func refit() -> void:
	if not _shot.is_empty():
		_next(true)


func _studio() -> bool:
	return _view == "garage"


## Measures the car: its box and where its wheels stand, in its own space.
func _measure() -> void:
	var xf := target.global_transform.affine_inverse()
	_lo = Vector3(INF, INF, INF)
	_hi = -_lo
	for vi in target.find_children("*", "VisualInstance3D", true, false):
		var v := vi as VisualInstance3D
		if not v.is_visible_in_tree():
			continue
		var bb: AABB = (xf * v.global_transform) * v.get_aabb()
		if bb.size.length() > 30.0:
			continue
		_lo = _lo.min(bb.position)
		_hi = _hi.max(bb.end)
	if _lo.x == INF:
		_lo = Vector3(-1, 0, -2.3)
		_hi = Vector3(1, 1.3, 2.3)
	# The bottom of the tyres; the body box can reach lower (a splitter, a shadow plane)
	var tyres := INF
	for w in target.wheels():
		for vi in (w as Node).find_children("*", "VisualInstance3D", true, false):
			var bb: AABB = (xf * (vi as VisualInstance3D).global_transform) * (vi as VisualInstance3D).get_aabb()
			tyres = minf(tyres, bb.position.y)
	_ground = tyres if tyres < INF else _lo.y


func _wheel(front: bool) -> Vector3:
	for w in target.wheels():
		if (w.position.z < 0.0) == front and w.position.x > 0.0:
			return w.position
	return Vector3(_hi.x * 0.8, _ground + 0.33, _lo.z * 0.6 if front else _hi.z * 0.6)


## Picks the next shot: another one than the last, in no order.
func _next(cut: bool) -> void:
	if target == null:
		return
	_measure()
	var names: Array = (DETAILS if idle else ["studio"]) if _studio() else TRACK_SHOTS
	var name: String = names[0]
	if names.size() > 1:
		name = names.filter(func(n: String) -> bool: return n != _last).pick_random()
	_last = name
	_shot = _make(name)
	_age = 0.0
	if cut:
		_process(0.0)


## A shot in the car's own space. from / to: where the camera starts and ends its drift; look: where it looks.
func _make(name: String) -> Dictionary:
	var g := _ground
	var roof := minf(_hi.y, g + 1.6)
	var front := _lo.z
	var back := _hi.z
	var side := _hi.x
	var fw := _wheel(true)
	var rw := _wheel(false)
	var length := back - front
	var s := {"roll": 0.0, "up": false, "blur": 0.0, "near_blur": false}
	match name:
		# On the track: wide and close, or far and long
		"worm":
			s.merge({"from": Vector3(side * 0.7, g + 0.07, front - 3.0), "to": Vector3(side * 0.85, g + 0.07, front - 2.6),
					"look": Vector3(0.0, g + 0.45, front + 0.8), "fov": 92.0, "roll": 8.0}, true)
		"headlight":
			s.merge({"from": Vector3(side * 0.75 + 0.55, g + 0.72, front - 1.05), "to": Vector3(side * 0.75 + 0.4, g + 0.7, front - 0.95),
					"look": Vector3(side * 0.6, g + 0.62, front + 0.35), "fov": 30.0, "blur": 2.2}, true)
		"overhead":
			s.merge({"from": Vector3(0.0, roof + 15.0, 0.0), "to": Vector3(0.0, roof + 13.5, -0.6), "look": Vector3(0.0, g, -0.6),
					"fov": 38.0, "up": true}, true)
		"flank":
			s.merge({"from": Vector3(side + 0.45, g + 0.15, back + 0.7), "to": Vector3(side + 0.45, g + 0.15, back + 0.3),
					"look": Vector3(side * 0.5, g + 0.5, front - 25.0), "fov": 80.0, "roll": -10.0}, true)
		"wing":
			# Low behind the tail, far enough back that the whole car is in the picture and not only its underside
			s.merge({"from": Vector3(0.9, g + 0.42, back + 2.5), "to": Vector3(0.5, g + 0.42, back + 2.3),
					"look": Vector3(0.0, g + 0.75, back - 1.2), "fov": 58.0, "roll": 4.0}, true)
		"far":
			s.merge({"from": Vector3(3.2, g + 0.55, front - 32.0), "to": Vector3(2.2, g + 0.55, front - 32.0),
					"look": Vector3(0.0, g + 0.55, 0.0), "fov": 9.0}, true)
		"rear_low":
			if _studio():
				s.merge({"from": Vector3(-2.6, g + 0.45, back + 5.2), "to": Vector3(-2.2, g + 0.45, back + 5.2),
						"look": Vector3(0.0, g + 0.55, 0.3), "fov": 21.0}, true)
			else:
				s.merge({"from": Vector3(-1.6, g + 0.3, back + 3.2), "to": Vector3(-1.3, g + 0.3, back + 3.0),
						"look": Vector3(0.0, g + 0.6, 0.0), "fov": 50.0, "roll": -6.0}, true)
		# In the studio: the whole car through a long lens, on the right of the screen
		"studio":
			var d := length * 1.55 + 1.8
			s.merge({"from": Vector3(-0.62, 0.0, -0.78).normalized() * d + Vector3(0, g + 0.9 + length * 0.08, 0),
					"look": Vector3(0.0, g + 0.5, 0.0), "fov": 26.0, "turn": true}, true)
			s.to = s.from
		# Close-ups of the details, through a long lens
		"wheel":
			s.merge({"from": Vector3(side + 3.4, fw.y, fw.z - 0.35), "to": Vector3(side + 3.4, fw.y, fw.z + 0.35),
					"look": Vector3(fw.x, fw.y, fw.z), "fov": 15.0}, true)
			s.look_end = s.look + Vector3(0, 0, 0.35)
			s.look = s.look - Vector3(0, 0, 0.35)
		"rear_wheel":
			s.merge({"from": Vector3(side + 2.4, g + 0.55, rw.z + 2.6), "to": Vector3(side + 2.2, g + 0.5, rw.z + 2.3),
					"look": rw + Vector3(0.0, 0.05, 0.2), "fov": 19.0, "blur": 3.2}, true)
		"grille":
			s.merge({"from": Vector3(1.0, g + 0.62, front - 3.2), "to": Vector3(0.7, g + 0.6, front - 3.0),
					"look": Vector3(-0.1, g + 0.5, front + 0.2), "fov": 17.0, "blur": 3.2}, true)
		"light":
			s.merge({"from": Vector3(side + 0.9, g + 0.8, front - 2.0), "to": Vector3(side + 0.75, g + 0.76, front - 1.85),
					"look": Vector3(side * 0.6, g + 0.64, front + 0.35), "fov": 15.0, "blur": 2.2}, true)
		"wing_close":
			s.merge({"from": Vector3(0.9, roof + 0.05, back + 3.2), "to": Vector3(0.6, roof, back + 3.0),
					"look": Vector3(0.2, roof - 0.3, back - 0.3), "fov": 20.0, "blur": 3.4}, true)
		"bonnet":
			s.merge({"from": Vector3(-2.6, roof + 2.6, front - 0.8), "to": Vector3(-2.4, roof + 2.4, front - 0.5),
					"look": Vector3(0.1, g + 0.9, front + 1.4), "fov": 22.0}, true)
		"profile":
			s.merge({"from": Vector3(side + 8.0, g + 0.6, length * 0.12), "to": Vector3(side + 8.0, g + 0.6, -length * 0.12),
					"look": Vector3(0.0, g + 0.55, 0.0), "fov": 21.0}, true)
	if not s.has("look_end"):
		s.look_end = s.look
	return s


func _process(delta: float) -> void:
	if target == null or not current or _shot.is_empty():
		return
	_age += delta
	var length := detail_seconds if _studio() else shot_seconds
	if _age >= length and not _shot.get("turn", false):
		_next(true)
		return
	var t := smoothstep(0.0, 1.0, _age / length)
	var xf := target.global_transform
	if _shot.get("turn", false):
		_turn += delta * studio_turn
		xf.basis = xf.basis * Basis(Vector3.UP, deg_to_rad(_turn))
	var from: Vector3 = (_shot.from as Vector3).lerp(_shot.to, t)
	var look: Vector3 = (_shot.look as Vector3).lerp(_shot.look_end, t)
	global_position = xf * from
	var up := -xf.basis.z if _shot.up else xf.basis.y
	look_at(xf * look, up)
	rotate_object_local(Vector3(0, 0, 1), deg_to_rad(_shot.roll))
	fov = _shot.fov
	h_offset = -(_hi.z - _lo.z) * 0.3 if _shot.get("turn", false) else 0.0      # the car on the right of the screen, beside the menu
	v_offset = 0.0
	var focus := (xf * look).distance_to(global_position)
	_lens.dof_blur_far_enabled = _shot.blur > 0.0
	_lens.dof_blur_far_distance = focus * 1.15
	_lens.dof_blur_far_transition = maxf(focus * 0.6, 1.0) * (_shot.blur if _shot.blur > 0.0 else 1.0)
	_lens.dof_blur_amount = 0.07
