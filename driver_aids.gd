class_name DriverAids
extends Control
## TC / ABS / ESP indicator boxes. Set `car` (test_track.gd does).
## Dim = off, white = on, amber = stepping in right now. Keys 1, 2, 3 switch them.
## Drawing numbers are pixels of the 1672x941 design, scaled like the other HUD parts.

@export var car: Car
@export var scale_factor := 648.0 / 941.0

const BOX := Vector2(64.0, 34.0)
const GAP := 8.0

var _font: Font


func _ready() -> void:
	set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	var m := Vector2(40.0, 60.0 + 230.0 + 14.0) * scale_factor    # sits just above the minimap
	offset_left = m.x
	offset_right = m.x + (BOX.x * 3.0 + GAP * 2.0) * scale_factor
	offset_bottom = -m.y
	offset_top = -m.y - BOX.y * scale_factor
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var f := FontVariation.new()
	f.base_font = load("res://fonts/Saira-Italic.ttf")
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 700}
	_font = f


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if car == null:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * scale_factor)
	var items := [["TC", car.tc_on, car.tc_active], ["ABS", car.abs_on, car.abs_active], ["ESP", car.esp_on, car.esp_active]]
	for i in 3:
		var x := i * (BOX.x + GAP)
		var on: bool = items[i][1]
		var act: bool = items[i][2]
		var fill := Color(0.1, 0.12, 0.16, 0.7)
		var text := Color(1, 1, 1, 0.9)
		if not on:
			text = Color(1, 1, 1, 0.3)
		if act:
			fill = Color(1.0, 0.72, 0.1, 0.95)
			text = Color(0.05, 0.05, 0.05)
		draw_rect(Rect2(x, 0, BOX.x, BOX.y), fill)
		var size := _font.get_string_size(items[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 22)
		draw_string(_font, Vector2(x + (BOX.x - size.x) * 0.5, 24), items[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, text)
		if not on:
			draw_line(Vector2(x + 8, BOX.y - 6), Vector2(x + BOX.x - 8, 6), Color(1, 0.3, 0.3, 0.7), 2.0)
