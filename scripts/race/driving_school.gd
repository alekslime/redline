class_name DrivingSchool
extends Control
## The driving school: a first lap alone in a tame car with every aid on and the racing line on the road, one small
## lesson after the other in a panel at the top. Each ends when it has been done, not after a time. game.gd makes it
## when the main menu asks for it, and removes it when it is over.

signal finished(lap_time: float)

const WIDTH := 430.0
const TOP := 74.0
const BETWEEN := 1.3               ## seconds WELL DONE stands there
const IN_BEND := 0.008             ## 1 / radius: a corner begins, and
const OUT_OF_BEND := 0.004         ## has ended

var car: Car
var circuit: Circuit
var clock: LapClock
var step := 0                      ## the lesson on show

var _pad := false                  # the last thing touched was a gamepad
var _time := 0.0                   # in this lesson
var _done := 0.0                   # seconds left of WELL DONE
var _way := 0.0                    # metres driven in this lesson
var _braked := false
var _corners := 0
var _bending := false
var _index := 0
var _off := 0.0                    # seconds off the road
var _lap := 0
var _lap_time := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	offset_left = -WIDTH * 0.5
	offset_right = WIDTH * 0.5
	offset_top = TOP
	offset_bottom = TOP + 86.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_index = circuit.nearest_index(car.global_position)
	clock.lap_completed.connect(_on_lap)


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		_pad = false
	elif event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.4):
		_pad = true


func _key(action: String, on_pad: String) -> String:
	return on_pad if _pad else GameSettings.key_label(action)


## [heading, what to do]
func _lesson() -> Array:
	match step:
		0: return ["DRIVE OFF", "Hold %s to go. The car shifts gears by itself." % _key("accelerate", "the right trigger")]
		1: return ["STEER", "Follow the line on the road. %s" % ("Steer with the left stick." if _pad else
				"Steer with %s and %s, in short taps." % [_key("steer_left", ""), _key("steer_right", "")])]
		2: return ["READ THE LINE", "Green: full speed. Yellow: let go. Red: brake with %s." % _key("brake", "the left trigger")]
		3: return ["SLOW IN, FAST OUT", "Brake while the car is still straight, then turn. Speed up again once you see the way out."]
		4: return ["IF YOU GO OFF", "%s puts you back on the road. You lose a little time and nothing else." % _key("reset_track", "T on the keyboard")]
	return ["ONE WHOLE LAP", "Now drive on until you cross the start line. No hurry."]


const LESSONS := 6


func _physics_process(delta: float) -> void:
	queue_redraw()
	_index = circuit.follow(_index, car.global_position)
	_off = _off + delta if car.road_share < 0.3 else 0.0
	if _done > 0.0:
		_done -= delta
		if _done <= 0.0:
			if step == LESSONS - 1:
				set_physics_process(false)
				finished.emit(_lap_time)
				return
			step += 1
			_time = 0.0
			_way = 0.0
			_braked = false
			_corners = 0
		return
	_time += delta
	_way += car.linear_velocity.length() * delta
	if car.brake_in > 0.2 and car.linear_velocity.length() > 8.0 and not car.in_reverse:
		_braked = true
	var bend := absf(circuit.bend(_index))
	if not _bending and bend > IN_BEND:
		_bending = true
	elif _bending and bend < OUT_OF_BEND:
		_bending = false
		_corners += 1
	if _learnt():
		_done = BETWEEN
		UiSounds.play("ui_confirm")


func _learnt() -> bool:
	match step:
		0: return car.speed_kmh() > 40.0
		1: return _way > 150.0 and _off <= 0.0
		2: return _braked and _corners >= 1 and _off <= 0.0
		3: return _braked and _corners >= 2 and _off <= 0.0
		4: return _time > 6.0
	return _lap > 0


## A lap that ends before the last lesson does not count for it.
func _on_lap(_number: int, time: float, _best: bool) -> void:
	if step == LESSONS - 1:
		_lap += 1
		_lap_time = time


func _draw() -> void:
	var lesson := _lesson()
	draw_rect(Rect2(Vector2.ZERO, size), UiStyle.slab(0.62))
	draw_rect(Rect2(0.0, 0.0, 3.0, size.y), UiStyle.YELLOW)
	var x := 18.0
	UiStyle.text(self, UiStyle.font(600, false, 1), Vector2(x, 28.0), "WELL DONE" if _done > 0.0 else lesson[0], 18,
			UiStyle.YELLOW if _done > 0.0 else UiStyle.WHITE)
	var hint: String = lesson[1]
	if _off > 3.0 and step != 4:
		hint = "Stuck? %s puts you back on the road." % _key("reset_track", "T on the keyboard")
	draw_multiline_string(UiStyle.font(400), Vector2(x, 48.0), hint, HORIZONTAL_ALIGNMENT_LEFT, WIDTH - 2.0 * x, 13, 2, UiStyle.dim(0.92))
	for i in LESSONS:                  # how far along it is
		draw_rect(Rect2(WIDTH - x - (LESSONS - i) * 16.0, 19.0, 12.0, 3.0),
				UiStyle.YELLOW if i < step or (i == step and _done > 0.0) else UiStyle.dim(0.8 if i == step else 0.25))
