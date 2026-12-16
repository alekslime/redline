class_name Speedometer
extends Control
## Round gauge for the bottom-right of the screen: rpm needle with a redline zone,
## big digital speed, current gear in the hub, AUTO/MANUAL, and a shift light.
## Add it to a CanvasLayer and set `car` (test_track.gd does this).

@export var car: Car
@export var gauge_size := 300.0
@export var margin := 24.0
@export var max_rpm := 8000.0              ## end of the scale (must be a multiple of 1000)
@export var use_mph := false
@export var accent := Color(1.0, 0.55, 0.1)
@export var redline_color := Color(0.95, 0.12, 0.12)
@export var shift_light_rpm_before_redline := 500.0

var _rpm := 1000.0
var _speed := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	offset_left = -gauge_size - margin
	offset_top = -gauge_size - margin
	offset_right = -margin
	offset_bottom = -margin
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if car == null:
		return
	_rpm = lerpf(_rpm, car.rpm, 1.0 - exp(-18.0 * delta))
	_speed = lerpf(_speed, car.speed_kmh() * (0.621371 if use_mph else 1.0), 1.0 - exp(-14.0 * delta))
	queue_redraw()


func _draw() -> void:
	if car == null:
		return
	var font := ThemeDB.fallback_font
	var s := gauge_size
	var c := Vector2(s, s) * 0.5
	var radius := s * 0.46
	var a0 := deg_to_rad(135.0)
	var span := deg_to_rad(270.0)

	# Face
	draw_circle(c, radius + 10.0, Color(0.0, 0.0, 0.0, 0.55))
	draw_arc(c, radius, 0.0, TAU, 96, Color(1, 1, 1, 0.18), 2.0, true)

	# Redline zone
	var red_from := car.redline_rpm - 800.0
	draw_arc(c, radius - 3.0, a0 + span * red_from / max_rpm, a0 + span * minf(car.redline_rpm, max_rpm) / max_rpm, 24, redline_color, 6.0, true)

	# Ticks and numbers
	var thousands := int(max_rpm / 1000.0)
	for i in thousands * 2 + 1:
		var rpm_val := i * 500.0
		var ang := a0 + span * rpm_val / max_rpm
		var dir := Vector2(cos(ang), sin(ang))
		var major := i % 2 == 0
		var col := redline_color if rpm_val >= red_from else Color(1, 1, 1, 0.9 if major else 0.5)
		draw_line(c + dir * (radius - 6.0), c + dir * (radius - (20.0 if major else 13.0)), col, 3.0 if major else 1.5, true)
		if major:
			var txt := str(i >> 1)
			var fs := int(s * 0.07)
			var sz := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
			var p := c + dir * (radius - 38.0)
			draw_string(font, p + Vector2(-sz.x * 0.5, sz.y * 0.3), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

	# Needle
	var rpm_t := clampf(_rpm / max_rpm, 0.0, 1.0)
	var na := a0 + span * rpm_t
	var ndir := Vector2(cos(na), sin(na))
	var hub := s * 0.115
	var needle_col := redline_color if _rpm >= red_from else accent
	draw_line(c + ndir * hub, c + ndir * (radius - 10.0), needle_col, 5.0, true)
	draw_line(c - ndir * 14.0, c + ndir * hub, needle_col, 5.0, true)

	# Hub with gear
	draw_circle(c, hub, Color(0.05, 0.05, 0.06, 0.95))
	draw_arc(c, hub, 0.0, TAU, 40, needle_col, 2.0, true)
	var gear_txt := car.gear_label()
	var gfs := int(s * 0.12)
	var gsz := font.get_string_size(gear_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, gfs)
	draw_string(font, c + Vector2(-gsz.x * 0.5, gsz.y * 0.3), gear_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, gfs, Color.WHITE)

	# Digital speed
	var spd_txt := str(roundi(_speed))
	var sfs := int(s * 0.2)
	var ssz := font.get_string_size(spd_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs)
	var spos := c + Vector2(0.0, radius * 0.5)
	draw_string(font, spos + Vector2(-ssz.x * 0.5, ssz.y * 0.3), spd_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs, Color.WHITE)
	var unit := "mph" if use_mph else "km/h"
	var ufs := int(s * 0.065)
	var usz := font.get_string_size(unit, HORIZONTAL_ALIGNMENT_LEFT, -1, ufs)
	draw_string(font, c + Vector2(-usz.x * 0.5, radius * 0.5 + ssz.y * 0.3 + usz.y + 4.0), unit, HORIZONTAL_ALIGNMENT_LEFT, -1, ufs, Color(1, 1, 1, 0.65))

	# AUTO / MANUAL
	var mode := "MANUAL" if car.manual else "AUTO"
	var mfs := int(s * 0.055)
	var msz := font.get_string_size(mode, HORIZONTAL_ALIGNMENT_LEFT, -1, mfs)
	draw_string(font, c + Vector2(-msz.x * 0.5, -radius * 0.28), mode, HORIZONTAL_ALIGNMENT_LEFT, -1, mfs, Color(1, 1, 1, 0.65))

	# Shift light: flashes near the redline
	if _rpm >= car.redline_rpm - shift_light_rpm_before_redline:
		var on := Time.get_ticks_msec() % 140 < 70
		if on:
			draw_circle(c + Vector2(0.0, -radius * 0.5), s * 0.035, redline_color)
	else:
		draw_circle(c + Vector2(0.0, -radius * 0.5), s * 0.035, Color(1, 1, 1, 0.1))
