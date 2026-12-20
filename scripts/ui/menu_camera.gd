class_name MenuCamera
extends Camera3D
## Camera behind the menus: drifts slowly around the parked car. Set `target` and call show_shot().

@export var target: Car
@export var blend_speed := 3.0         ## how fast it moves from one shot to the next
@export var turn_speed := 10.0         ## degrees per second around the car in the showroom
@export var background_blur := 0.05    ## softness of everything behind the car (0 = off)

## angle: degrees from the nose, swing: how far it drifts to each side (360 = keeps turning),
## side / up: moves the car away from the menu text
const SHOTS := {
	"main": {"angle": 30.0, "swing": 12.0, "dist": 6.9, "height": 1.0, "side": 1.25, "up": 0.15, "fov": 42.0},
	"garage": {"angle": -36.0, "swing": 360.0, "dist": 6.4, "height": 1.15, "side": 1.15, "up": -0.5, "fov": 42.0},
	"results": {"angle": 32.0, "swing": 14.0, "dist": 7.4, "height": 1.1, "side": 1.4, "up": 0.1, "fov": 42.0},
	"weather": {"angle": 158.0, "swing": 10.0, "dist": 8.5, "height": 3.0, "side": 0.0, "up": -1.6, "fov": 58.0},
	"conditions": {"angle": 152.0, "swing": 8.0, "dist": 7.5, "height": 1.7, "side": 0.0, "up": -0.75, "fov": 55.0},
}

var _now := {}
var _want: Dictionary = SHOTS["main"]
var _time := 0.0
var _turn := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS     # the game is paused while the menu is open
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	near = 0.05
	var lens := CameraAttributesPractical.new()
	lens.dof_blur_far_enabled = background_blur > 0.0
	lens.dof_blur_far_distance = 9.0
	lens.dof_blur_far_transition = 25.0
	lens.dof_blur_amount = background_blur
	attributes = lens


func show_shot(shot: String, jump := false) -> void:
	_want = SHOTS[shot]
	if jump or _now.is_empty():
		_now = _want.duplicate()
		_time = 0.0
		_turn = 0.0
	make_current()
	_process(0.0)


func _process(delta: float) -> void:
	if target == null or not current or _now.is_empty():
		return
	_time += delta
	if _want.swing >= 360.0:
		_turn += delta * turn_speed
	else:
		_turn = lerpf(wrapf(_turn, -180.0, 180.0), 0.0, 1.0 - exp(-blend_speed * delta))
	var k := 1.0 - exp(-blend_speed * delta)
	for key in _want:
		_now[key] = lerpf(_now[key], _want[key], k)
	var swing: float = 0.0 if _want.swing >= 360.0 else _now.swing
	var a := deg_to_rad(_now.angle + _turn + sin(_time * 0.16) * minf(swing, 20.0))
	var xf := target.global_transform
	var out := (xf.basis * Vector3(sin(a), 0.0, -cos(a)) * Vector3(1, 0, 1)).normalized()
	var tall := 0.0                      # a lorry is looked at higher up
	for ring in target.spec.body_rings:
		tall = maxf(tall, (ring.x - 2.0) * 0.5)
	var mid := xf.origin + Vector3.UP * (0.35 + tall)
	global_position = mid + out * (_now.dist + target.spec.garage_distance) + Vector3.UP * (_now.height - 0.35)
	look_at(mid)
	h_offset = -_now.side
	v_offset = _now.up
	fov = _now.fov
