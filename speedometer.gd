class_name Speedometer
extends Control
## Speed, gear and revs for the bottom-right of the screen, as flat panels like the lap times:
## a straight rev bar on top that fills to the right and turns red before the redline,
## below it the gear on a red tab, the speed as the big number, and two leaning bars for the pedals.
## Add it to a CanvasLayer and set `car` (test_track.gd does this).
## Drawing numbers are pixels of the 1672x941 design, scaled to fit the game window.

@export var car: Car
@export var scale_factor := 648.0 / 941.0  ## overall size
@export var max_rpm := 9000.0              ## shortest rev bar (a multiple of 1000); longer for a car that revs higher
@export var use_mph := false

@export_group("Rev bar")
@export var warn_before_redline := 1000.0  ## the bar turns red this far before the redline
@export var shift_light_rpm_before_redline := 500.0     ## the gear tab flashes from here
@export var bar_height := 10.0

@export_group("Colours")
@export var redline_color := UiStyle.RED_LIT
@export var panel_alpha := 0.68            ## same as the lap panel

@export_group("Motion")
@export var rpm_follow := 18.0             ## how fast the bar follows the engine; higher = twitchier
@export var speed_follow := 14.0
@export var gear_pop := 0.15               ## the gear grows by this much when it changes, then settles

const W := 340.0
const PANEL_Y := 18.0                       ## below the rev bar
const PANEL_H := 100.0
const TAB_W := 88.0
const PEDAL_H := 70.0

var _rpm := 1000.0
var _top := 9000.0                          ## end of the bar for this car
var _speed := 0.0
var _throttle := 0.0
var _brake := 0.0
var _gear := ""
var _pop := 0.0                             ## 1 just after a gear change, falls to 0
var _medium: Font
var _bold: Font


func _ready() -> void:
	set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	offset_left = (-W - 40.0) * scale_factor
	offset_right = -40.0 * scale_factor
	offset_top = (-PANEL_Y - PANEL_H - 60.0) * scale_factor
	offset_bottom = -60.0 * scale_factor
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_medium = UiStyle.font(500, true)
	_bold = UiStyle.font(700, true)


func _process(delta: float) -> void:
	if car == null:
		return
	_rpm = lerpf(_rpm, car.rpm, 1.0 - exp(-rpm_follow * delta))
	_speed = lerpf(_speed, car.speed_kmh() * (0.621371 if use_mph else 1.0), 1.0 - exp(-speed_follow * delta))
	_throttle = lerpf(_throttle, car.throttle_in, 1.0 - exp(-20.0 * delta))
	_brake = lerpf(_brake, car.brake_in, 1.0 - exp(-20.0 * delta))
	if car.gear_label() != _gear:
		_pop = 1.0 if _gear != "" else 0.0
		_gear = car.gear_label()
	_pop = move_toward(_pop, 0.0, delta / 0.16)
	queue_redraw()


func _text(font: Font, at: Vector2, text: String, fs: int, color := Color.WHITE) -> void:
	var sz := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var y := (font.get_ascent(fs) - font.get_descent(fs)) * 0.5
	draw_string(font, at + Vector2(-sz.x * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)


## Digits in cells of the same width, so the number does not wobble while it counts; `right` is where it ends.
## Unused places show as faint zeros, like on a real display.
func _digits(right: float, y: float, value: int, places: int, fs: int) -> void:
	var cell := _bold.get_string_size("0", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * 0.94
	var text := str(value).pad_zeros(places)
	var used := str(value).length()
	for i in text.length():
		var x := right - (text.length() - i - 0.5) * cell
		_text(_bold, Vector2(x, y), text[i], fs, UiStyle.dim(0.95 if i >= text.length() - used else 0.08))


## A shape leaning like the letters, between two heights; `x0` and `x1` are measured at the bottom of `full`.
## Pieces of one bar (the dim back and the lit part) stay lined up because they share `full`.
func _lean(x0: float, x1: float, top: float, bottom: float, full: Rect2, color: Color) -> void:
	var lean := func(x: float, y: float) -> Vector2: return Vector2(x + (full.end.y - y) * UiStyle.SLANT, y)
	draw_colored_polygon(PackedVector2Array([lean.call(x0, top), lean.call(x1, top), lean.call(x1, bottom), lean.call(x0, bottom)]), color)


func _draw() -> void:
	if car == null:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * scale_factor)
	var red := car.redline_rpm
	_top = maxf(max_rpm, ceilf(red / 1000.0 + 0.5) * 1000.0)
	_draw_rev_bar(red)
	_draw_panel(red)


## Dark back, dim red from the redline, lit up to the current rpm. At the limiter it blinks.
func _draw_rev_bar(red: float) -> void:
	var bar := Rect2(0.0, 0.0, W - bar_height * UiStyle.SLANT, bar_height)
	var x := func(rpm: float) -> float: return bar.size.x * clampf(rpm / _top, 0.0, 1.0)
	_lean(0.0, x.call(red), 0.0, bar.end.y, bar, UiStyle.slab(panel_alpha))
	_lean(x.call(red), bar.size.x, 0.0, bar.end.y, bar, Color(redline_color, 0.4))
	var warn := red - warn_before_redline
	var limiter := _rpm >= red - 60.0 and Time.get_ticks_msec() % 100 < 50
	if not limiter:
		_lean(0.0, x.call(minf(_rpm, warn)), 0.0, bar.end.y, bar, UiStyle.WHITE)
		if _rpm > warn:
			_lean(x.call(warn), x.call(_rpm), 0.0, bar.end.y, bar, redline_color.lightened(0.1))
	# A thin cut every 1000 rpm, the only scale it needs
	for i in range(1, int(_top / 1000.0)):
		var cx: float = x.call(i * 1000.0)
		_lean(cx - 1.0, cx + 1.0, 0.0, bar.end.y, bar, UiStyle.slab(0.55))


## Gear on the red tab, then the speed, then brake and throttle leaning like the letters.
func _draw_panel(red: float) -> void:
	var panel := Rect2(0.0, PANEL_Y, W, PANEL_H)
	draw_colored_polygon(UiStyle.slanted(panel), UiStyle.slab(panel_alpha))
	var shift_now := _rpm >= red - shift_light_rpm_before_redline and Time.get_ticks_msec() % 140 < 70
	draw_colored_polygon(UiStyle.slanted(Rect2(panel.position, Vector2(TAB_W, PANEL_H))), UiStyle.WHITE if shift_now else UiStyle.RED)
	var mid := Vector2(TAB_W * 0.5 + 2.0, PANEL_Y + 42.0)
	_text(_bold, mid, _gear, roundi(62 * (1.0 + gear_pop * _pop)), UiStyle.RED if shift_now else UiStyle.WHITE)
	_text(_medium, mid + Vector2(-6.0, 42.0), "MANUAL" if car.manual else "AUTO", 13, Color(UiStyle.RED if shift_now else UiStyle.WHITE, 0.75))

	_digits(W - 62.0, PANEL_Y + 44.0, roundi(_speed), 3, 76)
	_text(_medium, Vector2(W - 104.0, PANEL_Y + 86.0), "MPH" if use_mph else "KM/H", 14, UiStyle.dim(0.6))

	var bottom := PANEL_Y + (PANEL_H + PEDAL_H) * 0.5
	var full := Rect2(0.0, bottom - PEDAL_H, 0.0, PEDAL_H)
	for k in 2:
		var x0 := W - 46.0 + k * 10.0
		var amount := _brake if k == 0 else _throttle
		_lean(x0, x0 + 5.0, full.position.y, bottom, full, UiStyle.dim(0.12))
		if amount > 0.01:
			_lean(x0, x0 + 5.0, bottom - PEDAL_H * amount, bottom, full, redline_color if k == 0 else UiStyle.WHITE)
