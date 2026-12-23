class_name Rumble
extends Node
## Gamepad vibration for one player's car: a jolt in crashes, a buzz on the kerbs, a low shake on grass, gravel and
## snow, and a flutter while the tyres slide or lock. Only on the gamepad that player drives with (GameSettings.pad_of),
## only while the player drives (not a computer driver, not paused), and not at all when it is off in the settings.
## Set `car` (game.gd does).

@export_range(0.0, 1.0) var crash_strength := 1.0     ## the strong motor in a hit at `crash_full` m/s
@export var crash_full := 12.0                        ## m/s lost at once that shakes as hard as it can
@export_range(0.0, 1.0) var kerb := 0.45              ## the weak motor on a kerb at speed
@export_range(0.0, 1.0) var rough := 0.3              ## both motors, lightly, off the road
@export_range(0.0, 1.0) var slide := 0.35             ## the weak motor while the tyres slide or lock

var car: Car

var _jolt := 0.0            # strong motor from the last crash, fading
var _was_on := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS          # so it can stop when the game pauses
	car.hit.connect(func(strength: float, _towards: Vector3) -> void:
		_jolt = maxf(_jolt, clampf(strength / crash_full, 0.0, 1.0) * crash_strength))


func _exit_tree() -> void:
	_stop()


func _process(delta: float) -> void:
	_jolt = move_toward(_jolt, 0.0, delta * 3.0)
	if not GameSettings.vibration or get_tree().paused or car.driver != null or not car.is_inside_tree():
		_stop()
		return
	var speed := car.linear_velocity.length()
	var weak := 0.0
	var strong := _jolt
	var on_kerb := 0
	var off_road := 0
	var sliding := 0.0
	for w: VehicleWheel3D in car.wheels():
		if not w.is_in_contact():
			continue
		if car.is_on_kerb(w):
			on_kerb += 1
		elif not car.is_on_road(w):
			off_road += 1
		sliding = maxf(sliding, 1.0 - w.get_skidinfo())
	var fast := clampf(speed / 25.0, 0.0, 1.0)
	if on_kerb > 0:
		weak = maxf(weak, kerb * fast * (0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.06)))
	if off_road > 0:
		weak = maxf(weak, rough * fast)
		strong = maxf(strong, rough * 0.6 * fast)
	if speed > 4.0 and sliding > 0.3:
		weak = maxf(weak, slide * clampf((sliding - 0.3) / 0.5, 0.0, 1.0))
	if weak < 0.02 and strong < 0.02:
		_stop()
		return
	for pad in _pads():
		Input.start_joy_vibration(pad, clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), 0.12)
	_was_on = true


func _stop() -> void:
	if not _was_on:
		return
	_was_on = false
	for pad in _pads():
		Input.stop_joy_vibration(pad)


func _pads() -> Array[int]:
	var mine: int = GameSettings.pad_of[car.player] if car.player < GameSettings.pad_of.size() else -2
	var out: Array[int] = []
	if mine == -1:
		out.assign(Input.get_connected_joypads())
	elif mine >= 0:
		out.append(mine)
	return out
