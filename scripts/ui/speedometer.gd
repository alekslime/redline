class_name Speedometer
extends Control
## Speed, gear and revs for the bottom-right of the screen, with no panel behind them: a rev bar of leaning segments
## on top that turns red before the redline, below it the gear in a yellow box and the speed as the big number.
## Add it to a CanvasLayer and set `car` (game.gd does this).
## Drawing numbers are pixels of the 1672x941 design, scaled to fit the game window.

@export var car: Car
@export var scale_factor := 648.0 / 941.0  ## overall size
@export var max_rpm := 9000.0              ## shortest rev bar (a multiple of 1000); longer for a car that revs higher
@export var use_mph := false

@export_group("Rev bar")
@export var warn_before_redline := 1000.0  ## the bar turns red this far before the redline
@export var shift_light_rpm_before_redline := 500.0     ## the gear tab flashes from here
@export var bar_height := 13.0

@export_group("Colours")
@export var redline_color := UiStyle.RED_LIT

@export_group("Motion")
@export var rpm_follow := 18.0             ## how fast the bar follows the engine; higher = twitchier
@export var speed_follow := 14.0
@export var gear_pop := 0.15               ## the gear grows by this much when it changes, then settles

const W := 300.0
const H := 112.0
const SEGMENTS := 30

var _rpm := 1000.0
var _top := 9000.0                          ## end of the bar for this car
var _speed := 0.0
var _gear := ""
var _tow := 0.0                             ## the slipstream shown, 0 to 1
var _pop := 0.0                             ## 1 just after a gear change, falls to 0
var _medium: Font
var _bold: Font


func _ready() -> void:
	set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	offset_left = (-W - 46.0) * scale_factor
	offset_right = -46.0 * scale_factor
	offset_top = (-H - 46.0) * scale_factor
	offset_bottom = -46.0 * scale_factor
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_medium = UiStyle.font(500)
	_bold = UiStyle.font(500)


func _process(delta: float) -> void:
	if car == null:
		return
	_rpm = lerpf(_rpm, car.rpm, 1.0 - exp(-rpm_follow * delta))
	_speed = lerpf(_speed, car.speed_kmh() * (0.621371 if use_mph else 1.0), 1.0 - exp(-speed_follow * delta))
	_tow = lerpf(_tow, smoothstep(0.12, 0.6, car.tow), 1.0 - exp(-8.0 * delta))
	if car.gear_label() != _gear:
		_pop = 1.0 if _gear != "" else 0.0
		_gear = car.gear_label()
	_pop = move_toward(_pop, 0.0, delta / 0.16)
	queue_redraw()


func _draw() -> void:
	if car == null:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * scale_factor)
	var red := car.redline_rpm
	_top = maxf(max_rpm, ceilf(red / 1000.0 + 0.5) * 1000.0)
	_draw_rev_bar(red)
	_draw_numbers(red)
	_draw_tow()


## One leaning segment for every step of revs: white up to the revs, red close to the redline, dim beyond.
## At the limiter the whole bar blinks.
func _draw_rev_bar(red: float) -> void:
	var gap := 3.0
	var each := (W - bar_height * UiStyle.SLANT - gap * (SEGMENTS - 1)) / SEGMENTS
	var warn := red - warn_before_redline
	var limiter := _rpm >= red - 60.0 and Time.get_ticks_msec() % 100 < 50
	for i in SEGMENTS:
		var rpm := (i + 0.5) / SEGMENTS * _top
		var lit := _rpm >= rpm and not limiter
		var colour := UiStyle.dim(0.22)
		if rpm >= red:
			colour = Color(redline_color, 0.85 if lit else 0.4)
		elif lit:
			colour = redline_color if rpm >= warn else UiStyle.WHITE
		var r := Rect2(i * (each + gap), 0.0, each, bar_height)
		var shade := UiStyle.slanted(Rect2(r.position + Vector2(0, 1.5), r.size))
		UiStyle.shape(self, shade, Color(UiStyle.SHADOW, 0.35))
		UiStyle.shape(self, UiStyle.slanted(r), colour)


## Behind another car: SLIPSTREAM over the rev bar, with a line that grows the deeper you are in it.
func _draw_tow() -> void:
	if _tow < 0.03:
		return
	var label := UiStyle.label_font()
	var seen := clampf(_tow * 3.0, 0.0, 1.0)
	UiStyle.text(self, label, Vector2(4.0, -12.0), "SLIPSTREAM", 12, Color(UiStyle.YELLOW, seen))
	var from := UiStyle.text_width(label, "SLIPSTREAM", 12) + 14.0
	var line := Rect2(from, -18.0, W - from, 3.0)
	draw_rect(line, UiStyle.dim(0.22 * seen))
	draw_rect(Rect2(line.position, Vector2(line.size.x * _tow, line.size.y)), Color(UiStyle.YELLOW, seen))


## The gear in its yellow box (it flashes red when it is time to shift up), the speed, and its unit.
func _draw_numbers(red: float) -> void:
	var fs := 100
	var cell := UiStyle.text_width(_bold, "0", fs) * 0.98
	var right := W - 62.0
	var text := str(roundi(_speed))
	for i in text.length():         # digits in cells of the same width, so the number does not wobble
		var x := right - (text.length() - i) * cell
		UiStyle.text(self, _bold, Vector2(x + (cell - UiStyle.text_width(_bold, text[i], fs)) * 0.5, H), text[i], fs)
	var shift_now := _rpm >= red - shift_light_rpm_before_redline and Time.get_ticks_msec() % 140 < 70
	var grow := 1.0 + gear_pop * _pop
	var box_size := Vector2(36.0, 44.0) * grow
	var box := Rect2(Vector2(right - maxi(text.length(), 2) * cell - 50.0, H - 50.0) - (box_size - Vector2(36.0, 44.0)) * 0.5, box_size)
	draw_rect(Rect2(box.position + Vector2(0, 1.5), box.size), Color(UiStyle.SHADOW, 0.4))
	draw_rect(box, redline_color if shift_now else UiStyle.YELLOW)
	var gfs := roundi(32 * grow)
	draw_string(_medium, Vector2(box.position.x, box.end.y - (box.size.y - _medium.get_ascent(gfs) * 0.72) * 0.5),
			_gear, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, gfs, UiStyle.WHITE if shift_now else UiStyle.INK)
	var label := UiStyle.label_font()
	UiStyle.text(self, label, Vector2(W - 50.0, H - 14.0), "MPH" if use_mph else "KM/H", 12, UiStyle.dim(0.75))
	UiStyle.text(self, label, Vector2(W - 50.0, H - 34.0), "MANUAL" if car.manual else "AUTO", 10, UiStyle.dim(0.45))
