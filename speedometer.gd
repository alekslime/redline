class_name Speedometer
extends Control
## Rev counter for the bottom-right of the screen, in the style of a modern race car's display:
## a band of segments that fill with rpm and turn red before the redline, the speed as the big number,
## the gear on a red tab, and two thin bars for the pedals.
## Add it to a CanvasLayer and set `car` (test_track.gd does this).
## Drawing numbers are pixels of the 1672x941 design, scaled to fit the game window.

@export var car: Car
@export var scale_factor := 648.0 / 941.0  ## overall size of the gauge
@export var max_rpm := 9000.0              ## shortest scale (a multiple of 1000); longer for a car that revs higher
@export var use_mph := false

@export_group("Rev band")
@export var rpm_per_segment := 250.0       ## one block of the band
@export var segment_gap := 0.9             ## degrees between the blocks
@export var warn_before_redline := 1000.0  ## the blocks turn red this far before the redline
@export var shift_light_rpm_before_redline := 500.0     ## the gear tab flashes from here
@export var tip_glow := 0.16               ## soft light around the lit end of the band; 0 = none

@export_group("Colours")
@export var redline_color := UiStyle.RED_LIT
@export var face_alpha_middle := 0.78      ## the face is darker in the middle, where the numbers are
@export var face_alpha_edge := 0.5

@export_group("Motion")
@export var rpm_follow := 18.0             ## how fast the band follows the engine; higher = twitchier
@export var speed_follow := 14.0
@export var gear_pop := 0.18               ## the tab grows by this much when the gear changes, then settles

const BOX := Vector2(325.0, 270.0)
const CENTER := Vector2(165.0, 158.0)
const RADIUS := 154.0                       ## edge of the face
const BAND := 145.0                         ## middle of the rev band
const BAND_W := 13.0
const START := 137.0                        ## angle of 0 rpm, degrees
const SPAN := 211.0                         ## angle from 0 to the end of the scale

var _rpm := 1000.0
var _top := 9000.0                          ## end of the scale for this car
var _speed := 0.0
var _throttle := 0.0
var _brake := 0.0
var _gear := ""
var _pop := 0.0                             ## 1 just after a gear change, falls to 0
var _medium: Font
var _bold: Font


func _ready() -> void:
	set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	var margin := Vector2(27.0, 51.0) * scale_factor
	offset_left = -BOX.x * scale_factor - margin.x
	offset_top = -BOX.y * scale_factor - margin.y
	offset_right = -margin.x
	offset_bottom = -margin.y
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


func _angle(rpm: float) -> float:
	return deg_to_rad(START + SPAN * rpm / _top)


func _at(rpm: float, radius: float) -> Vector2:
	return CENTER + Vector2.from_angle(_angle(rpm)) * radius


func _text(font: Font, at: Vector2, text: String, fs: int, color := Color.WHITE) -> void:
	var sz := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var y := (font.get_ascent(fs) - font.get_descent(fs)) * 0.5
	draw_string(font, at + Vector2(-sz.x * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)


## Digits in cells of the same width, so the number does not wobble while it counts.
## Unused places show as faint zeros, like on a real display.
func _digits(at: Vector2, value: int, places: int, fs: int) -> void:
	var cell := _bold.get_string_size("0", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var text := str(value).pad_zeros(places)
	var used := str(value).length()
	for i in text.length():
		var x := (i - (text.length() - 1) * 0.5) * cell
		_text(_bold, at + Vector2(x, 0.0), text[i], fs, UiStyle.dim(0.95 if i >= text.length() - used else 0.08))


func _draw() -> void:
	if car == null:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * scale_factor)
	var red := car.redline_rpm
	_top = maxf(max_rpm, ceilf(red / 1000.0 + 0.5) * 1000.0)
	_draw_face()
	_draw_band(red)
	_draw_scale(red)
	_draw_middle(red)


## A dark disc cut flat at the bottom, darker towards the middle so the numbers stand out.
func _draw_face() -> void:
	var rim := PackedVector2Array()
	for i in 73:
		rim.append(CENTER + Vector2.from_angle(deg_to_rad(START + i * (403.0 - START) / 72.0)) * RADIUS)   # 403 = same height as START
	var points := PackedVector2Array([CENTER])
	var colors := PackedColorArray([UiStyle.slab(face_alpha_middle)])
	var fan := PackedInt32Array()
	for i in rim.size():
		points.append(rim[i])
		colors.append(UiStyle.slab(face_alpha_edge))
		if i > 0:
			fan.append_array([0, i, i + 1])
	fan.append_array([0, rim.size(), 1])      # the flat bottom
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), fan, points, colors)
	rim.append(rim[0])
	draw_polyline(rim, UiStyle.dim(0.12), 1.2, true)


## Blocks lit up to the current rpm; the last ones red. At the limiter the whole band blinks.
func _draw_band(red: float) -> void:
	var warn := red - warn_before_redline
	var limiter := _rpm >= red - 60.0 and Time.get_ticks_msec() % 100 < 50
	var gap := deg_to_rad(segment_gap) * 0.5
	var n := int(ceilf(_top / rpm_per_segment))
	for i in n:
		var from := i * rpm_per_segment
		var to := minf(from + rpm_per_segment, _top)
		var a0 := _angle(from) + gap
		var a1 := _angle(to) - gap
		var hot := from >= warn
		var off := Color(redline_color, 0.28) if from >= red else UiStyle.dim(0.1)
		draw_arc(CENTER, BAND, a0, a1, 6, off, BAND_W, true)
		var lit := clampf((_rpm - from) / (to - from), 0.0, 1.0)
		if limiter:
			lit = 0.0
		if lit > 0.0:
			var c := redline_color.lightened(0.12) if hot else UiStyle.WHITE
			draw_arc(CENTER, BAND, a0, lerpf(a0, a1, lit), 6, c, BAND_W, true)
	# A soft light around the lit end, so the eye finds it without looking
	if tip_glow > 0.0 and not limiter and _rpm > 300.0:
		var c := redline_color if _rpm >= warn else UiStyle.WHITE
		for k in 3:
			var w := BAND_W + 8.0 + k * 7.0
			draw_arc(CENTER, BAND, _angle(maxf(_rpm - 700.0, 0.0)), _angle(minf(_rpm, _top)), 16, Color(c, tip_glow / (k + 2)), w, true)


## Numbers inside the band; those past the redline in red. A thin line keeps them apart from the band.
func _draw_scale(red: float) -> void:
	draw_arc(CENTER, BAND - BAND_W * 0.5 - 4.0, _angle(0.0), _angle(_top), 96, UiStyle.dim(0.22), 1.2, true)
	for i in int(_top / 1000.0) + 1:
		var rpm_val := i * 1000.0
		var past := rpm_val > red
		draw_line(_at(rpm_val, BAND - BAND_W * 0.5 - 4.0), _at(rpm_val, BAND - BAND_W * 0.5 - 12.0),
				Color(redline_color, 0.9) if past else UiStyle.dim(0.6), 2.0, true)
		_text(_medium, _at(rpm_val, 108.0), str(i), 20, Color(redline_color, 0.95) if past else UiStyle.dim(0.75))


## Gear on a red tab, the speed as the big number, the pedals as two thin bars below it.
func _draw_middle(red: float) -> void:
	var shift_now := _rpm >= red - shift_light_rpm_before_redline and Time.get_ticks_msec() % 140 < 70
	var tab := Vector2(62.0, 50.0) * (1.0 + gear_pop * _pop)
	var tab_at := CENTER + Vector2(0.0, -44.0)
	draw_colored_polygon(UiStyle.slanted(Rect2(tab_at - tab * 0.5, tab)), UiStyle.WHITE if shift_now else UiStyle.RED)
	_text(_bold, tab_at + Vector2(1.0, 0.0), _gear, roundi(42 * (1.0 + gear_pop * _pop)), UiStyle.RED if shift_now else UiStyle.WHITE)
	_text(_medium, tab_at + Vector2(70.0, 1.0), "MAN" if car.manual else "AUTO", 14, UiStyle.dim(0.55))

	_digits(CENTER + Vector2(0.0, 24.0), roundi(_speed), 3, 72)
	_text(_medium, CENTER + Vector2(0.0, 66.0), "MPH" if use_mph else "KM/H", 15, UiStyle.dim(0.6))

	# Brake fills to the left, throttle to the right, from a small gap in the middle
	var y := CENTER.y + 88.0
	var half := 58.0
	for side: float in [-1.0, 1.0]:
		var amount := _brake if side < 0.0 else _throttle
		var inner := CENTER.x + side * 4.0
		draw_line(Vector2(inner, y), Vector2(inner + side * half, y), UiStyle.dim(0.12), 4.0)
		if amount > 0.01:
			draw_line(Vector2(inner, y), Vector2(inner + side * half * amount, y), redline_color if side < 0.0 else UiStyle.WHITE, 4.0)
