class_name Speedometer
extends Control
## Tachometer for the bottom-right of the screen: the band lights up with rpm, big gear and speed.
## Add it to a CanvasLayer and set `car` (test_track.gd does this).
## Drawing numbers are pixels of the 1672x941 design, scaled to fit the game window.

@export var car: Car
@export var scale_factor := 648.0 / 941.0  ## overall size of the gauge
@export var max_rpm := 9000.0              ## end of the scale (must be a multiple of 1000); longer for a car that revs higher
@export var use_mph := false
@export var redline_color := UiStyle.RED_LIT
@export var shift_light_rpm_before_redline := 500.0

const BOX := Vector2(325.0, 270.0)
const CENTER := Vector2(165.0, 158.0)
const START := 137.0                        ## angle of 0 rpm, degrees
const SPAN := 211.0                         ## angle from 0 to max_rpm

var _rpm := 1000.0
var _top := 9000.0                          ## end of the scale for this car
var _speed := 0.0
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
	_rpm = lerpf(_rpm, car.rpm, 1.0 - exp(-18.0 * delta))
	_speed = lerpf(_speed, car.speed_kmh() * (0.621371 if use_mph else 1.0), 1.0 - exp(-14.0 * delta))
	queue_redraw()


func _angle(rpm: float) -> float:
	return deg_to_rad(START + SPAN * rpm / _top)


func _at(rpm: float, radius: float) -> Vector2:
	return CENTER + Vector2.from_angle(_angle(rpm)) * radius


func _band(from: float, to: float, color: Color) -> void:
	if to > from:
		draw_arc(CENTER, 147.0, _angle(from), _angle(to), 64, color, 15.0, true)


func _text(font: Font, at: Vector2, text: String, fs: int, color := Color.WHITE) -> void:
	var sz := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var y := (font.get_ascent(fs) - font.get_descent(fs)) * 0.5
	draw_string(font, at + Vector2(-sz.x * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)


func _draw() -> void:
	if car == null:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * scale_factor)
	var red := car.redline_rpm
	_top = maxf(max_rpm, ceilf(red / 1000.0 + 0.5) * 1000.0)

	# Face: a dark disc, cut flat at the bottom
	var face := PackedVector2Array()
	for i in 73:
		var a := deg_to_rad(START + i * (403.0 - START) / 72.0)    # 403 = same height as START
		face.append(CENTER + Vector2.from_angle(a) * 154.0)
	draw_colored_polygon(face, UiStyle.slab(0.68))

	# Outer band: dim track, lit up to the current rpm, red from the redline
	_band(0.0, _top, Color(1, 1, 1, 0.16))
	_band(red, _top, Color(redline_color, 0.45))
	_band(0.0, minf(_rpm, red), Color(0.93, 0.93, 0.94))
	_band(red, minf(_rpm, _top), redline_color.lightened(0.15))
	draw_arc(CENTER, 139.0, _angle(0.0), _angle(_top), 96, Color(1, 1, 1, 0.45), 1.5, true)

	for i in int(_top / 200.0):
		draw_line(_at(i * 200.0, 140.0), _at(i * 200.0, 154.0), Color(0.0, 0.0, 0.0, 0.22), 1.0, true)

	# Ticks and numbers
	for i in int(_top / 1000.0) + 1:
		var rpm_val := i * 1000.0
		draw_line(_at(rpm_val, 133.0), _at(rpm_val, 154.0), Color(1, 1, 1, 0.75), 2.0, true)
		_text(_medium, _at(rpm_val, 117.0), str(i), 22, Color(1, 1, 1, 0.9))

	# Gear flashes red when it is time to shift
	var shift_now := _rpm >= red - shift_light_rpm_before_redline and Time.get_ticks_msec() % 140 < 70
	_text(_bold, CENTER + Vector2(0, -20), car.gear_label(), 82, redline_color if shift_now else Color.WHITE)
	_text(_bold, CENTER + Vector2(3, 55), str(roundi(_speed)), 62)
	_text(_medium, CENTER + Vector2(1, 93), "mph" if use_mph else "km/h", 20, Color(1, 1, 1, 0.8))
	_text(_medium, CENTER + Vector2(92, 60), "MANUAL" if car.manual else "AUTO", 15, Color(1, 1, 1, 0.7))
